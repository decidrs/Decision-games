# decision-games: doctrine

Tin Meteor's shared backend: accounts, research consent, append-only event store and backups.
Plan v0.5 (approved 6 Dec 2026): Decidrs develops each game; Tin Meteor publishes a standalone copy
taken at a tagged version, on Android and iOS. Tin Meteor does not design or build its own games.
Paused, not deleted: the Outlier (Daily Call) game build and packages/scoring-core (dc-1). apps/web is a
lab test harness for the spine only; do not grow it into a game. Not yet ruled (do not build): the
pseudonymous per-player feed key and emitting the Decidrs game.events/1 record.
Strateriq Ltd is the company and data controller. British English.

## Separation (Daniel's standing rule, 11 Nov 2026)
Completely separate from Decidrs, the Baseline and the Platform so any of them can be split out or sold:
own repo, own accounts, own consent ledger, own data store and backups. Never read, write or copy code
from decidrs/platform or any Decidrs/Platform database. Any later link to a Decidrs account is a
player-initiated export, never a shared table or login.

## Scientific laws
1. Events are truth; scores are derived and rebuild from events.
2. Anything that shapes meaning is versioned on the record (item, scoring, serving, consent wording).
3. One scoring implementation: packages/scoring-core, used by app, batch and validator.
4. No learned component in scoring. No special-category data. No free text in games 1 to 4.
5. Deviation protocol: flag and wait; never silently change the spec, formulas or items.
6. No Baseline content in any game (honesty firewall).

## Names
Names approved by Daniel on 5 Dec 2026. They still come from config, so a rename is one change. Domains and store listings are Daniel's to register.

## Hosting (pre-live)
MVP Lab pattern: Next.js + TypeScript app and a dedicated PocketBase (pinned 0.39.7), migrations in the
repo, deployed by Coolify to *.lab.dewolf.co. Lab gotchas GC-1 to GC-22 in Notion "MVP Lab
Infrastructure Baseline" are standing rules. No real player data until consent text, privacy notice and
this repo's own scheduled, restore-tested backup are in place.
Ruled 14 Nov 2026: the MVP Lab is for tests and demos only; anything strategic, including real player
data, goes on the OVH box, in the games' own database instance with its own backup.

## Spec
"The Daily Call: scoring spec v0.1 and week 1 plan" (Claude Doc), scoring version dc-1.
