#!/usr/bin/env bash
# Games database backup with a restore proof. Run daily (GitHub Actions: .github/workflows/backup.yml).
#
# 1. Counts the key collections on the live database.
# 2. Asks PocketBase for a fresh backup and downloads it.
# 3. RESTORE PROOF: boots that backup in a throwaway PocketBase (pinned version, repo hooks) and checks
#    the restored counts sit between the counts taken just before and just after the backup.
# 4. Encrypts the backup with age to the recipient key (the private key is held by Daniel, never here).
# 5. Writes a manifest and deletes the server-side copy made by this run.
# Any failed step exits non-zero, so a broken backup is loud.
#
# Env: PB_URL, PB_BACKUP_EMAIL, PB_BACKUP_PASSWORD, AGE_RECIPIENT, PB_BIN (pocketbase 0.39.7), OUT_DIR.
set -euo pipefail

: "${PB_URL:?}" "${PB_BACKUP_EMAIL:?}" "${PB_BACKUP_PASSWORD:?}" "${AGE_RECIPIENT:?}" "${PB_BIN:?}" "${OUT_DIR:?}"
HERE="$(cd "$(dirname "$0")" && pwd)"
HOOKS_DIR="$HERE/../../apps/pb/pb_hooks"
COLLECTIONS=(users events consent_events crews)
STAMP="$(date -u +%Y%m%d_%H%M%S)"  # PocketBase backup names allow only lower-case letters, digits, _ and -
NAME="games_${STAMP}.zip"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"; [ -n "${RPID:-}" ] && kill "$RPID" 2>/dev/null || true' EXIT
mkdir -p "$OUT_DIR"

log() { echo "[backup] $*" >&2; }

auth() { # $1 base url, $2 email, $3 password -> token
  curl -fsS -X POST "$1/api/collections/_superusers/auth-with-password" \
    -H 'content-type: application/json' \
    -d "$(jq -n --arg i "$2" --arg p "$3" '{identity:$i,password:$p}')" | jq -r .token
}

counts() { # $1 base url, $2 token -> JSON object of totals
  local out="{}"
  for c in "${COLLECTIONS[@]}"; do
    local n
    n="$(curl -fsS "$1/api/collections/$c/records?perPage=1&skipTotal=false" -H "Authorization: $2" | jq .totalItems)"
    out="$(jq -c --arg c "$c" --argjson n "$n" '. + {($c): $n}' <<<"$out")"
  done
  echo "$out"
}

TOKEN="$(auth "$PB_URL" "$PB_BACKUP_EMAIL" "$PB_BACKUP_PASSWORD")"
BEFORE="$(counts "$PB_URL" "$TOKEN")"
log "live counts before: $BEFORE"

curl -fsS -X POST "$PB_URL/api/backups" -H "Authorization: $TOKEN" -H 'content-type: application/json' \
  -d "$(jq -n --arg n "$NAME" '{name:$n}')" >/dev/null
AFTER="$(counts "$PB_URL" "$TOKEN")"
FILE_TOKEN="$(curl -fsS -X POST "$PB_URL/api/files/token" -H "Authorization: $TOKEN" | jq -r .token)"
curl -fsS -o "$WORK/$NAME" "$PB_URL/api/backups/$NAME?token=$FILE_TOKEN"
log "downloaded $(wc -c <"$WORK/$NAME") bytes"

# ---- restore proof --------------------------------------------------------
RDIR="$WORK/restore/pb_data"
mkdir -p "$RDIR"
unzip -q "$WORK/$NAME" -d "$RDIR"
RU="restore-check@example.invalid"; RP="$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 24)x1"
"$PB_BIN" superuser upsert "$RU" "$RP" --dir="$RDIR" >/dev/null
PORT=$((20000 + RANDOM % 10000))
"$PB_BIN" serve --http="127.0.0.1:$PORT" --dir="$RDIR" --hooksDir="$HOOKS_DIR" --automigrate=false >/dev/null 2>&1 &
RPID=$!
for _ in $(seq 1 100); do curl -fsS "http://127.0.0.1:$PORT/api/health" >/dev/null 2>&1 && break; sleep 0.1; done
RTOKEN="$(auth "http://127.0.0.1:$PORT" "$RU" "$RP")"
RESTORED="$(counts "http://127.0.0.1:$PORT" "$RTOKEN")"
kill "$RPID"; wait "$RPID" 2>/dev/null || true; RPID=""
log "restored counts: $RESTORED (after backup: $AFTER)"

ok="$(jq -n --argjson b "$BEFORE" --argjson a "$AFTER" --argjson r "$RESTORED" \
  '[ $b | keys[] as $k | ($r[$k] >= $b[$k] and $r[$k] <= $a[$k]) ] | all')"
if [ "$ok" != "true" ]; then
  log "RESTORE PROOF FAILED: restored counts are outside the live range"
  exit 2
fi
log "restore proof passed"

# ---- encrypt, manifest, tidy ---------------------------------------------
age -r "$AGE_RECIPIENT" -o "$OUT_DIR/$NAME.age" "$WORK/$NAME"
SHA="$(sha256sum "$OUT_DIR/$NAME.age" | cut -d' ' -f1)"
jq -n --arg name "$NAME.age" --arg sha "$SHA" --arg at "$STAMP" --arg pb "$("$PB_BIN" --version | awk '{print $3}')" \
  --argjson before "$BEFORE" --argjson after "$AFTER" --argjson restored "$RESTORED" \
  '{backup:$name, sha256:$sha, created_utc:$at, pocketbase:$pb, counts:{before:$before, after:$after, restored:$restored}, restore_proof:"passed"}' \
  >"$OUT_DIR/$NAME.manifest.json"
curl -fsS -X DELETE "$PB_URL/api/backups/$NAME" -H "Authorization: $TOKEN" >/dev/null
log "wrote $OUT_DIR/$NAME.age and manifest; server copy deleted"
