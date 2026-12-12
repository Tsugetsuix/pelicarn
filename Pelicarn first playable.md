# Pelicarn first playable (proposal)

The smallest version of the game that lets someone go through one full rescue: discovery, care and release. It answers open question 3 and gives first answers to questions 1, 2 and 4. Status: approved by Romke on 2026-12-12.

## What's in it

- **The ship, partly.** Pelicarn hovers over one island. Only a slice is built: the top deck, the beak (used as the landing ramp and entrance), the archive room, and one care enclosure. No world-map travel yet.
- **One crewmate.** The archivist, who registers rescues and gives advice.
- **One island.** A small coastal island, about five minutes to cross on foot, with a beach, rock pools and grassy cliffs.
- **One local.** A fisher who lives on the island and tells a short story that hints at a clue.
- **One creature.** An Atlantic puffin with an injured wing. Real animal, so players' own knowledge helps and reference material is easy to find.
- **Day/night cycle.** Days pass; the puffin settles in its burrow at dusk.

## The rescue, step by step

1. **Discovery run.** Walk down the beak ramp onto the island. Follow signs to the creature: scattered feathers, tracks in the sand, distress calls that get louder as you get close. Pick it up in a carry basket and bring it aboard.
2. **Intake.** The archivist searches the archive: the species name and one known fact (favourite food: small fish such as sand eels).
3. **Habitat.** Back on the island, find up to three clues about what it needs: it shelters in a dark burrow on the grassy cliff top (a sheltered nook in the enclosure), it bathes in seawater to keep its feathers waterproof (a saltwater basin), and it heads to its burrow at dusk (keep the enclosure dim and quiet in the evening). The fisher's story points toward one of them.
4. **Care.** In the enclosure, set food, water, bedding and placement. The creature reacts visibly (posture, sounds, a small mood icon). Feed it each day. Its wing heals over a few in-game days.
5. **Ready for release.** The creature starts testing its wing and flapping. The archivist confirms it looks ready.
6. **Release.** Carry it back to where you found it and let it go. Short celebratory moment.
7. **Archive.** Every clue you applied in care and saw the creature respond to well becomes a lasting archive entry. On the next rescue of this species, the archivist already knows it.

## How failure works (from Romke's cozy answer)

- A missed clue does not block release. Recovery is slower and the creature seems less content.
- Leaving it without food for several days means it passes away. This is handled gently, does not cost progression, and the archive keeps what you learned.

## Not in the first playable

World map and voyage, more islands, more crew, ship upgrades, settlements and supplies, first-person toggle, co-op, save slots beyond one, menus beyond the basics.

## Rough build order (AI-assisted, in Godot)

1. Third-person character walking on a test island. **Done 2026-12-12**: `game/` project with test island, Pelicarn placeholder in the sky, first/third person toggle (V), day/night cycle (`GameClock`, 20 real minutes per day, T skips an hour).
2. Pick up and carry an object; enter the ship through the beak. **Done 2026-12-12**: E picks up and puts down; a placeholder injured puffin in a basket waits by the rock pools; Pelicarn now hovers by the beach with its beak lowered as a ramp into the head room and onto the deck; the HUD shows "Aboard Pelicarn".
3. Archivist dialogue and archive screen. **Done 2026-12-12**: Archivist Wren in the head room registers rescues and gives advice; Tab opens the archive (known / field note / unknown per need).
4. Clue objects on the island, and the fisher's story. **Done 2026-12-12**: sparkles mark clues at the burrows on the hill, by the far rocks, and on the hilltop at dusk (18:00 to 21:00 only); Old Maren the fisher hints at two of them.
5. Enclosure with care settings, creature reactions and a day counter. **Done 2026-12-12**: enclosure at the back of the deck with feeding bowl, burrow nook, basin (empty / fresh / sea) and evening lamp; mood and recovery shown above the puffin.
6. Recovery, release, archive update. **Done 2026-12-12**: care is scored at midnight (fed: +15%, +12% per other need met); at 100% the puffin flaps and can be released within 10 m of where it was found; needs that worked become archive entries; two days without food and it passes away; a new puffin appears at 07:00 when none is around; hammock on deck sleeps until 07:00.
7. First art pass: ship slice, island, creature, character.
