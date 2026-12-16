# Pelicarn plan status

Working notes that continue "Pelicarn game plan.md". That file stays the main pitch; this one tracks what is decided, what is open, and the answers Romke gives as we go.

Last updated: 2026-12-16

## Decided so far

- **People and feel (2026-12-16).** Steps and reaching now follow the load and action. Wren comes over for arriving patients and can see healed ones off. Hand flight and autopilot share the launch and docking effects. The sky changes with day, sea and weather. The notebook has a local, read-only photo album. See “People and feel” in `CLAUDE.md` and the review video in `_codex/shots/people_feel.mp4`.

- **Something to do every day (2026-12-16).** From day two the crew can spend a few moments shovelling coal, working the bellows in flight, patching steam leaks or coaxing a patient home. These rotate with the old errands and loose fittings. Crew gossip follows the voyage, recovering animals take short walks, gulls lead pilots towards unvisited islands in open seas and Nell's workshop shows a drawing of every upgrade. Timings and rewards still need playtesting. See “Something to do every day” in `CLAUDE.md`.

- **Premise.** A flying wildlife care centre aboard a huge pelican-shaped airship. The player is the crew member who goes ashore, rescues injured creatures, studies their habitat, cares for them aboard, and releases them.
- **Core loop.** Rescue, register with the archive, investigate the habitat, care aboard, release.
- **Knowledge scales with rarity.** Familiar species come with archive info; rare and legendary ones start nearly blank and lean on locals' stories.
- **Crew as guide.** Crewmates consult the archive, and their advice grows with the player's discoveries.
- **Hands-on care.** The player gives care personally, combining habitat clues with observation aboard.
- **World.** A world map with towns, cities, sky islands and ocean islands. Settlements provide supplies.
- **World map layout.** Several separate seas, each with its own regions, islands and creatures, plus the sky above them (inspired by the sea-by-sea world of One Piece, with original names). See "World map" below and "Pelicarn creature catalogue.md" (56 creatures).
- **Voyage.** Players can simply watch the journey to feel the scale. Magic may explain how the ship holds its course.
- **Life aboard.** Walk the outside deck and interior, meet and work alongside the people and creatures aboard.
- **Engine.** Godot (preferred).
- **Platform.** Windows PC on Steam first. Solo developer working with AI.
- **Tone.** Cozy. Creatures can die from neglect, with little or no effect on progression.
- **Look.** Stylized 3D in the spirit of co-op "friendslop" games like RV There Yet?; references in `references/`.
- **Players.** Online co-op for at least 4 players at launch (one host plus up to 3 friends, sharing the host's save), and fully playable alone (decided 2026-12-12; was "single player first, co-op-ready"). The networking foundation is in: see the "Co-op" section of `CLAUDE.md`. Plan to sale: "Pelicarn road to sale.md".
- **Camera.** Third person by default, with a first-person toggle.
- **Art direction.** Bright, chunky stylized 3D with warm steampunk materials. The ship is an airship with a pelican head as its front, the beak big enough to hold a room.
- **Creatures.** Real animals for familiar species, invented creatures for rare and legendary ones.
- **Time.** Day/night cycle; species keep different bedtimes.
- **First playable.** Approved; see "Pelicarn first playable.md".
- **Progression.** Ship rooms and enclosures, crew, tools, reputation and regions all grow, unlocked in steps.
- **Goal.** Open-ended; completion means every creature found and every zone unlocked.
- **Tools.** Godot 4.8 stable (in `godot/`), code on GitHub.
- **Next milestone.** After the first playable: a second island and creature (chosen 2026-12-12); see "Pelicarn milestone 2.md".
- **Depth (milestone 5, 2026-12-12).** Aft deck rooms (third enclosure, sick bay, map room), crew Ada and Juno, rescue tools by creature size (binoculars, carry crate, rescue cart, lure satchel), reputation titles, sea charts, and an ending when all 56 creatures are home and every sea is open. See "Pelicarn milestone 5.md".
- **Guided first hour and HUD (2026-12-12).** The first rescue is taught by small hint cards on the right that tick off as you do things (never blocking, F1 skips, off with "show hints"), crew chatter lines instead of dialogue walls, an objective marker over the current target, a shorter goal line (hideable after the tutorial), and a morning summary card at 07:00 (new patients, who is nearly ready, an affordable upgrade, a rumour). Steps are data in `game/scripts/world/tutorial.gd`, so the new hands-on verbs can be added as steps later.
- **UI overhaul (2026-12-13, replaces the hint cards above).** After Romke's playtest ("static", "too many text boxes and blinking popups"), two outside reviewers (Fable and Sonnet) critiqued the build and the new UI follows where they agreed: a nearly empty screen (small time dial only), an objective line that appears when the goal changes and fades, one hint line instead of tutorial cards, one message channel, notebook stamps for discoveries, prompts floating over the thing you look at, no floating name labels or sound words, subtitles for crew, a paper-and-brass field-kit look, a two-page notebook, a drawn sea chart and workshop cards; plus a context camera, catch moments, island titles and a sleep fade. Rules: "Pelicarn UI overhaul.md".
- **Achievements (2026-12-13).** Romke asked for the base now: 39 achievements (5 secret) across the notebook, rescue and care, the ship, exploring and co-op, kept per player like on Steam and ready to map onto Steam achievements; more can be added closer to launch. See "Pelicarn achievements.md".
- **Name.** Pelicarn is the working title, possibly also the ship's name.

- **Injury cases (2026-12-13).** Romke after playing: catching shouldn't just be picking it up into a basket; each injury or sickness case needs its own hands-on gimmick. Every hurt animal now has a case (fishing line, hurt wing, hurt leg, thorns, oil, chill, stuck in mud) that shows on the animal, gives a ~10 s first-aid game in the field before you can carry it (untangle, splint, soothe, towel, warm, lever), and picks its treatment table game (new: wash). Gentle work keeps it calmer; you can't fail. Co-op: one player does it, a second can hold it still. Details in CLAUDE.md "Injury cases"; numbers are guesses until a playtest.

- **Guided opening (2026-12-14).** Romke after playing: the start had Wren talking from the boat while you stood on the island; the opening should walk you through the basics before letting you go. Now a new game starts at the foot of the beak ramp with Archivist Wren beside you. She says hello, walks you to the hurt puffin (waiting when you fall behind), crouches and whispers how to creep up (C), toss a treat (F) and give first aid (E), walks back up the ramp with you, adds the puffin to the archive, shows you a free pen and the food crate, then says "from here it's your call" and goes back to her desk in the head room. Lines are short subtitles, input is never blocked, F1 skips. Works in co-op (the host runs her, friends see her). Lines and numbers in `scripts/data/opening_db.gd` are guesses until a playtest.

- **Round 3 playtest fixes (2026-12-14, report `playtests/round3_fable.md`).** The opening keeps its length; Wren now adds one short stop at the treatment table aboard (one line and the marker) before the pen. First-aid and table games are fairer: the first key only starts the clock, mashing costs a little, and the splint warns before each flinch (it tenses up, amber) so letting go wins. Field notes need you to stop and watch (about 4 s, standing still) and never come while Wren is still leading; a daytime nap no longer counts as bedtime. The hammock only works from 18:00 until dawn (a gentle "not sleepy yet" otherwise). E no longer reaches things far above or below you (no helm from the sand). At most one achievement card during the opening (the rest come as one "+N more" card after). The first dark night teaches the lantern key. All numbers are guesses until the next playtest.

- **Round 4 playtest fixes (2026-12-14, report `playtests/round4_fable.md`).** A ladder for the middle days: the fog lantern now needs reputation 1 (was 2), so the first barrier crossing can come right after the first release (about day 3-4); the workshop says how reputation is earned (+1 per animal helped home, rarer +2 to +5, +1 per mended patch, +2 more for a thriving island), and when supplies pile up with nothing to order the goal line and the morning note name the next reputation step. Puffin Isle: the colony slope's top now ramps gently onto the high clifftop, a cliff path climbs the north face from a low sandy landing (a way out of the sea), and sea stacks only stand in the sea. Field notes and discoveries only come while you look (not with a panel or mini-game open, and the animal in front of your camera; per player in co-op). Achievement cards wait for the morning note and come as one card when unlocked together. A locked sea barrier stops the ship and turns her away, with its message at most every 20 s. The wait key works three times a day. Smaller fixes: emote wheel (pad wording, paper labels, below the island title, no walking), achievements list scrolls on a pad, toasts above the helm panel, the empty bucket goes back at the pump, the goal line matches in co-op and says "being treated" on the table, the net test imports first. All numbers are guesses until the next playtest.

## World map

Decided 2026-12-12 (Romke: take inspiration from One Piece's geography of different oceans, each with its own regions and creatures). Names and lore are our own.

Each sea is closed off by a natural barrier, and Pelicarn crosses it once the ship has the right upgrade, so new seas come from upgrading the ship plus a little reputation. Regions inside a sea unlock one after another, and every region has its own creatures. A region can hold several islands.

| Unlock | Sea | Feel | Regions | Barrier and upgrade |
| - | - | - | - | - |
| 1 | Hearthwater Sea | Cool home waters | Northern sea cliffs (Puffin Isle), Harbour town | Open from the start |
| 2 | Greenmantle Sea | Mild, misty, wooded | Woodland isle (Bramble Isle), Reedmarsh flats | The Mistbank (fog): fog lantern on the beak |
| 3 | Sunspill Sea | Warm, tropical and desert | Coral reef isles, Red badlands | The Stillwater (no wind): steam boiler for the propellers |
| 4 | Frostcrown Sea | Cold, snowy mountains | High peaks | The Ice Gate (drifting ice): brass hull plating, warm boiler room |
| 5 | The Skyreach | Floating islands above all seas | Sky islands | The Cloudwall (storm front): bigger gasbag, storm sails |

For now the helm lets the player fly to any known island; the barriers arrive when ship upgrades are built. Each sea has room for more regions later (listed in the catalogue).

## Open (from the original plan)

1. ~~Missed habitat clue?~~ Slower, less happy recovery; never blocks release.
2. ~~What makes an archive entry?~~ A clue the player applied in care and saw work.
3. ~~Smallest playable rescue?~~ See "Pelicarn first playable.md".
4. How does the player find an injured creature, and tell it is ready for release? First version in the first playable (follow signs; it tests its wing); needs more depth later.
5. ~~How does the player choose the next stop?~~ First version: the helm on deck opens a map of known islands (milestone 2).
6. ~~Camera and art style?~~ Third person with first-person switch; bright chunky stylized 3D with steampunk materials.
7. What do crew and residents aboard do day to day, and how does the player help?
8. How do supplies work?

## Gaps not yet in the plan

- Timeline and what counts as a first milestone.

## Question rounds

### Round 1 (asked 2026-12-12)

1. Scope and team: solo hobby project or something you hope to release? Platform? How familiar are you with Godot?
2. View and art style: 3D third person, 2D side view, or 2D top-down/isometric? Any games whose look you want to be near?
3. Tone and failure: no-fail and cozy, or can a creature get worse or not survive if care is wrong?
4. Visual references: can you add the two airship images to this folder?

Answers (2026-12-12):

1. **Scope.** Solo project, built fully with AI help (no prior Godot or coding experience). Possible release later if it turns out good. Windows PC on Steam first.
2. **Look.** Match or improve on the art and camera style of "friendslop" co-op games such as RV There Yet? (chunky, stylized 3D, played with friends).
3. **Tone and failure.** Cozy. A creature can die if neglected (no food, no life), as nature does, but that should not hurt overall progression, or only a little.
4. **References.** Saved in `references/`:
   - `ref-airship-steampunk.png`: painted steampunk airship at sunset; brass, rivets, wooden hull, sails, warm sky.
   - `ref-pelican-beak-building.png`: bright pixel-art building shaped like a pelican head with a beak big enough to hold a room. Use for the shape idea only; it looks like art from an existing game, so do not copy it.

### Round 2 (asked 2026-12-12)

1. Multiplayer: friendslop games are online co-op. Should Pelicarn be co-op (each friend a crew member), single player, or single player first?
2. Camera: first person (like RV There Yet?) or third person (you see your character)?
3. Art direction: the two references point different ways (warm painted steampunk vs bright cartoon). Is the target bright stylized 3D with warm steampunk materials (brass, wood, sails) on a pelican-shaped ship?

Answers:

1. Single player, co-op-ready (chosen 2026-12-12). Later the same day Romke changed this: online co-op for at least 4 players at launch.
2. Third person as the default (coziest). A first-person toggle is wanted if viable; it is, so plan both with third person first.
3. Yes: bright, chunky stylized 3D with warm steampunk materials (brass, wood, sails). The pelican-head building was the spark for the whole idea: an airship like a pelican, or with a pelican head as its front.

### Round 3 (asked 2026-12-12)

See "Pelicarn first playable.md" for the proposed smallest playable rescue.

1. Does that first playable feel right? Anything missing or unwanted?
2. Creatures: real-world animals, invented fantasy creatures, or a mix?
3. Time: a day/night cycle where care happens across days, or care without a clock?

Answers:

1. First playable proposal approved.
2. Real animals first if easiest, expandable later; invented or mixed creatures add an otherworldly feel. Plan: real animals for familiar species (early regions), invented creatures for rare and legendary ones. This matches the archive table: the more otherworldly, the less the archive knows. First playable creature: an Atlantic puffin.
3. Day/night cycle. Different creatures keep different bedtimes (puffins settle at dusk; nocturnal species later).

### Round 4 (asked 2026-12-12)

1. Progression: what should grow over the game? For example the ship (new rooms and enclosures), crew, tools, reputation, regions.
2. Story: an overarching story or goal, or open-ended?
3. Building: start on the first playable now? Needs Godot 4 installed, and a GitHub repository is recommended to keep the work safe.

Answers:

1. Progression: a mix of all of them (ship rooms and enclosures, crew, tools, reputation, regions), unlocked in steps.
2. Story: open-ended. The game counts as finished once every creature has been found and every zone unlocked.
3. Building: yes. Godot 4.8 (stable, win64) is in `godot/`. A GitHub repository may be created.

## Road to sale (2026-12-12)

Romke asked for the game to become something a 15 to 25 year old would pay for. The prioritised design plan is in "Pelicarn road to sale.md": solid world first, then hands-on rescue and care, then the airship as the star, then sale readiness. No new species, islands or seas until those are in.

## Nights, ship touches, living world (decided 2026-12-13)

Romke answered four design questions:

1. Nights: a mix. Clear nights are moonlit and playable; cloudy nights are dark, and the hand lantern (L / D-pad down) is a real tool: at night you can only make animals out from close by unless it is lit. Night animals notice a lit lantern sooner. (Playtesters found nights too dark, so moonlit nights are now brighter.)
2. Ship decorating: light personal touches only. Each player has their own small cabin on deck (blanket, pennant, rug, lamp colour, a plant), with a shelf of keepsakes earned from rescues (one per animal set free, for everyone who was there). More choices unlock with keepsakes. No free placement.
3. Released animals greet you on their island: they recognise you, trot over with hearts, and tag along for a bit. They don't visit the ship.
4. Daily happenings: weather events (rainbow after a shower, warm rain, sea fog, shooting stars, northern lights) and rare sightings only, told in the morning note. Nothing that acts as a to-do list.

Built in PR "Nights, crew cabins, keepsakes and friendly released animals" (all co-op). Numbers (sight ranges, unlock counts, chances) are first guesses to tune after a playtest.

## Legends and mending the islands (built 2026-12-14)

Romke chose "Both" as the long-term goal after the first hours: legendary creatures, and restoring damaged island habitats so more wildlife returns, with the legends living on restored islands. Built as described in "Pelicarn legends and restoration.md": 24 damaged patches across the 13 islands (wreckage to carry to the landing's salvage crate, trampled ground to replant, blocked water to heave clear), thriving islands get more wildlife, and the seven legends leave signs once their island thrives, are found caught in old wreckage, need the whole crew near them to come close and keep quiet, and a new tool (rigging knife, chain cutters or pry bar) to free. No markers or quest log. Numbers are first guesses to tune after a playtest.
## Ship upgrades and progression (2026-12-14)

Romke picked "Nell builds it overnight" for how building feels. Ship parts are ordered at Nell's workbench (supplies paid at once, one order at a time), scaffolding with a work lamp goes up where the part will be, Nell hammers away at night, and the part is there at 06:00 the next morning with a line in the morning note. Tools are still handed over at once. The four sea upgrades are now real parts that change flying: the fog lantern shines a beam ahead, the steam boiler adds a "Full steam" throttle notch (about 30% faster), brass plating means bumps barely stop her, and the storm sails with a bigger gasbag climb and sink 50% faster. Each sea barrier stays up after its upgrade until the ship flies through it the first time, which shows a crossing line and parts the wall. Three new achievements (53 in all). Numbers are first guesses to tune after a playtest.

## Creature personalities and wild group life (decided 2026-12-14)

Romke chose "both" when asked how creatures should feel more alive:

1. Personalities: every animal has a nature: shy, greedy, playful, sleepy, grumpy or curious (legendaries are one of a kind and have none). It changes how it is caught (a shy one hears you sooner, a greedy one can't resist a treat, a curious one walks up to you if you stand still) and what helps it heal best in its pen (shy: the right nook; sleepy: the right lamp; grumpy: a swept pen; greedy: a treat tossed into its pen; playful: someone keeping it company for a while). Gentle: the right thing speeds healing up a bit, the wrong thing slows it a little, it never fails a rescue.
2. Shown by behaviour, not popups: a shy one shrinks back when you come close, a greedy one begs, a playful one bounces about (and mopes when nobody visits), a sleepy one nods off, a grumpy one turns its back, a curious one watches you. Only the pen's record (press E empty-handed on its nook or basin) names it in one line. Released animals keep their nature as friends.
3. Wild groups: animals of a kind groom each other, play chase, and squabble (puffed up, hopping, until one gives way). At bedtime they sleep snuggled up next to each other. Birds and other flocking animals take off together when one is startled, unless you were sneaking (crouching).

Built in PR "Creature natures and wild group life" (all co-op). Numbers (how often groups do things, how much a nature speeds or slows healing) are first guesses to tune after a playtest.

## Full controller support (decided 2026-12-14)

Romke chose "Yes, full controller": the whole game should be playable on a gamepad, good for the Steam Deck. Built in PR "Full controller support": every action has a button, the mini-games take the stick or d-pad, the map, notebook, workshop and care pickers work with the d-pad (B closes them), the helm camera turns with the right stick, prompts and hints switch between keyboard and controller names (Xbox / Steam Deck, PlayStation or Nintendo, picked from the controller or chosen in Settings), controller buttons can be changed in Settings > Controls, and there is a little rumble on catches and hard landings. The sticks stay fixed (left walks, right looks). Typing a chat line still needs a keyboard (on the Steam Deck, Steam + X opens one).


## Gathering food and medicine (2026-12-15)

Romke asked for food and medicine you gather in the world, growing back on a random timer with staggered starts, and wondered whether the things you could already grab were useful. Built as described in "Pelicarn gathering.md": every island has 5-8 forage spots (berry bushes, wild greens, hazelnuts, grub logs, lichen, night flowers, seaweed, rock pools, four healing herbs and a fishing spot with a cast-wait-reel mini-game). Food goes into the pantry as fresh food, which heals patients 20% faster; herbs go into Ada's medicine chest and make the treatment table easier. The ship's stores still cover every food, so nothing is blocked if nobody gathers. Everything you could already pick up turned out to have a use (wreckage, seedlings, supply piles); their prompts now say what it is. Part of v1 push 3 "something to do every day". Numbers are first guesses.
