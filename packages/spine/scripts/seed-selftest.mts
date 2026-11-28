// Synthetic seed for the backup self-test: five players, consent changes, a few game events.
import { Spine } from "../src/index.ts";
const s = await Spine.connect(process.env.PB_URL!, "backup@example.invalid", "backup-selftest-pass-1");
await s.createCrew("SELFTEST-1", "Self-test crew");
for (let i = 0; i < 5; i++) {
  const p = await s.signUp({ email: `seed${i}@example.invalid`, password: "seed-password-123", declared18Plus: true, inviteCode: i % 2 ? "SELFTEST-1" : undefined, surface: "web" });
  await s.grantResearchConsent(p.playerId, "research-consent-DRAFT-0", "web");
  await s.appendEvent(p.playerId, { type: "game.call_locked", game: "outlier", scoringVersion: "dc-1", surface: "web" });
}
console.log("seeded");
