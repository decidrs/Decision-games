#!/usr/bin/env bash
# End-to-end test of backup.sh against a throwaway PocketBase seeded through the spine. Synthetic data only.
# Also proves the encrypted file decrypts with the matching private key. Env: PB_BIN.
set -euo pipefail
: "${PB_BIN:?}"
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$HERE/../.."
T="$(mktemp -d)"; trap 'kill ${PID:-} 2>/dev/null || true; rm -rf "$T"' EXIT
D="$T/pb_data"; PORT=$((30000 + RANDOM % 10000)); URL="http://127.0.0.1:$PORT"
C=(--dir="$D" --migrationsDir="$ROOT/apps/pb/pb_migrations" --hooksDir="$ROOT/apps/pb/pb_hooks")
"$PB_BIN" migrate up "${C[@]}" >/dev/null
"$PB_BIN" superuser upsert backup@example.invalid backup-selftest-pass-1 --dir="$D" >/dev/null
"$PB_BIN" serve --http="127.0.0.1:$PORT" "${C[@]}" >/dev/null 2>&1 & PID=$!
for _ in $(seq 1 100); do curl -fsS "$URL/api/health" >/dev/null 2>&1 && break; sleep 0.1; done
# seed: players, consent and events through the spine
(cd "$ROOT/packages/spine" && PB_URL="$URL" pnpm exec tsx scripts/seed-selftest.mts)
age-keygen -o "$T/key.txt" 2>/dev/null
REC="$(grep -o 'age1[0-9a-z]*' "$T/key.txt")"
PB_URL="$URL" PB_BACKUP_EMAIL=backup@example.invalid PB_BACKUP_PASSWORD=backup-selftest-pass-1 \
  AGE_RECIPIENT="$REC" OUT_DIR="$T/out" "$HERE/backup.sh"
M="$(ls "$T"/out/*.manifest.json)"; cat "$M"
jq -e '.restore_proof=="passed" and .counts.restored.users==5 and .counts.restored.events>=15' "$M" >/dev/null
age -d -i "$T/key.txt" -o "$T/dec.zip" "$T"/out/*.age && unzip -l "$T/dec.zip" | grep -q data.db
# the server copy was deleted
TOK="$(curl -fsS -X POST "$URL/api/collections/_superusers/auth-with-password" -H 'content-type: application/json' -d '{"identity":"backup@example.invalid","password":"backup-selftest-pass-1"}' | jq -r .token)"
[ "$(curl -fsS "$URL/api/backups" -H "Authorization: $TOK" | jq length)" = "0" ]
echo "[selftest] backup, restore proof, decrypt and tidy-up all passed"
