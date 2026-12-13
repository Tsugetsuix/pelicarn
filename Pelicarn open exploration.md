# Pelicarn open exploration (2026-12-13)

Why: Romke found the game felt like "a sloppy text/tutorial follower" with 1 or 2 creatures per island "placed conveniently like a playbook on rails". He wants islands to work as zones with their own pools of animals, more self-driven exploration, and the game to be complete once every animal has been discovered, not once each one has been delivered home. The Fable playtest (`playtests/round1_fable.md`, score 4/10) said the same: about 60 pieces of text and one real decision in the first 20 minutes.

## What changed

- **Islands are zones with wildlife.** All 13 islands have named zones (for example, Puffin Isle has the grassy slope, sea cliffs, rock pools and beach), and each zone has its own species. Healthy wild animals live there in groups: 4 of a common species, 3 uncommon, 2 rare (out on most days) and sometimes 1 legendary. They wander, forage, nest, bathe and sleep at their bedtime, flee from noise and come for treats. Some species visit more than one island from the same sea.
- **Hurt animals are found, not handed over.** A patient is one of the group, so you have to spot it (it limps, and its label only shows up close). The goal line only says "Something is hurt somewhere on Puffin Isle" and the marker shows nothing until a player has seen it. Which species gets hurt is random, weighted by rarity, rather than "new species first". The first puffin sits among its colony on the grassy slope, out of sight from where you start.
- **The field notebook.** Seeing an animal up close for a moment discovers its species ("New species discovered! 5 of 56"). Staying near one, ideally crouched, while it forages, nests, bathes or sleeps writes the matching field note, in the same way as finding a habitat sign. Binoculars double the range. Tab opens the notebook. The counter at the top right shows how many species you have discovered.
- **Completion = every species discovered** (plus every sea opened). Sea charts are also earned by discovery. Rescuing is the deeper layer: it earns supplies and reputation, and it is how needs get confirmed.
- **Release anywhere on the home island**, not at the exact spot where it was found.
- **Less hand-holding.** There are 10 tutorial steps instead of 13. The step texts describe the situation rather than give the answer. The crouching and treat tip only appears after an animal has run away from you. There is no marker to clue signs. The morning card no longer names the hurt species and its island until someone has seen it.

## For later (from the playtest, not done here)

- Care must matter (feeding plus sleeping heals with no setup, and food is pre-selected). This was passed to the hands-on care work.
- Island shapes: flat discs with things in rings. This was passed to the art work, with the zone positions in `IslandsDB.ZONES`.
- A drawn world map and steering the ship yourself; shorter dead time (the hammock skips 23 hours without asking).
- Outside playtests (Astra, Neon/Carbon): Romke runs these with `Pelicarn playtest brief.md`, and the reports go in `playtests/`.

## Where it lives

`scripts/world/wildlife.gd` (autoload `Wildlife`), `IslandsDB.ZONES` / `pool_of` / `zone_of` / `islands_of`, `Archive.discover` / `is_discovered` / `discovered_count`, `CreatureBrain` state `ROUTINE` and `showing_need()`, `Creature.wild_healthy` (group `wildlife`, not `creature`). Tests: `tests/smoke_wildlife.gd`; screenshots: `tests/screenshot_wildlife.gd`; co-op checks in `tests/net_test.gd`.
