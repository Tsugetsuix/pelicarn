# Pelicarn playtest report

Round: 1
Tester (model or person): Fable 5.2 (Claude, AI model)
Date: 2026-12-13
Build tested (commit or folder date): commit 442ec66 (2026-12-12), "Early access build 0.6"
Machine: cloud VM, Linux, 4 cores, no GPU (software OpenGL through xvfb), no sound device
How tested: partly played (scripted input + screenshots in a cloud VM, no real hands)
Minutes played: about 75 minutes of simulated play over 17 scripted sessions (new games and continued saves, 9 in-game days). Input was real game input (move, look, crouch, E, T, toss, menu keys, mouse clicks); nothing was set by code except teleports in the break test, which are marked.
Average frame rate: not measurable (software renderer, 5 to 10 fps; says nothing about a real PC)

Notes on method. I started new games from the title screen, drove the player with the game's own input actions, and judged clarity only from what was on screen in screenshots and from the text visible on the HUD. Code was read afterwards, to explain what I saw. Feel, fun and visual scores are estimates. Sound could not be heard at all. Screenshots are in `/tmp/playtest/shots/`.

## Goals
G1: Done, minute 1, title screen is clear (`round1_fable_01_title.png`), New game is focused, and within 30 seconds Wren says "We fly from island to island, patch up injured wild creatures and send them home" (`round1_fable_04_first_view.png`). What the game is about is obvious. What I noticed just as fast: the goal line already tells me how to solve the first problem ("The puffin is skittish: crouch (C) and creep up slowly") before I have even seen a puffin.
G2: Done, about minute 20, the tutorial ends with the first release. Never stuck. 15 different tutorial cards went by in that time.
G3: Done, minute 3. Running at the puffin three times only made it keep 6 to 9 m away, with no message and no prompt (`round1_fable_42_after_E_running.png`). Crouching caught it on the first try.
G4: Done, minute 5. Wren registers it in 5 dialogue lines; marker leads to the enclosure.
G5: Done, minute 9. Shelter and bathing clues are sparkles with a marker pointing at them. The third (bedtime) only works at dusk; the fisher hints at that, which is the one nice bit of deduction on the island.
G6: Done, minute 12. Basin picker worked with real mouse clicks (`round1_fable_22_basin_picker.png`). Feeding needed no thought: the crate was already set to the right food.
G7: Done, about minute 20. In one run I never set the enclosure up at all and only fed and slept: the puffin still recovered (15% a day) and was released on day 8. See "Structure and freedom".
G8: Done, about minute 24. Release gave 2 supplies, driftwood 1, built the second enclosure. Could not tell from the screen that anything on deck had changed.
G9: Done, about minute 26. Helm, pick Gullrock Skerries from a list, 30 seconds of automatic flight.
G10: Not done. Caught a kittiwake on Gullrock (it was asleep at 21:00, first try), registered it and put it in the enclosure, but did not play its recovery through to release. In another new game I caught a pipistrelle on Saltmere on day 2 without ever touching the puffin.
G11: Done. Results below under Bugs. Short version: the world is solid. 37 props of 26 kinds walked into; one fence can be walked through. Could not leave the deck by jumping, also not in flight. Falling under the world puts you back ("Whoops! Back on solid ground."). The sea has no edge at all.
G12: Done. Main volume 80 to 74 with the keyboard, quit, restart: still 74, and "Continue · day 8" was there. Save loaded with the right day, ship position, supplies and patient.
G13: Done, and the answer is "almost nothing". Details under S2 and "Structure and freedom".
G14: Done. Crouch catch works well on the puffin. A treat changed an otter from "Hurt, skittish" to "Eating" (`round1_fable_35_treat.png`). The otter then could not be picked up at all without a carry crate from the workbench, which I learned only by walking up to it.
G15: Not done. Not in this build: there are no healthy wild creatures to watch, only signs to read.
G16: Not done. No treatment mini-games found.
G17: Not done. Care is still menus.
G18: Not done. Not found.
G19: Not done. Flight is automatic.
G20: Not done by hand. The automated test (`tests/run_net_test.sh`, host plus 2 clients) passed 98 checks with 0 failures.
G21: Not done.
G22: Not done. Not found.

## Scores (1 to 10, or "not played")
S1 Clarity: 7, I always knew the next step, and the key caps, goal line and marker are well made. It loses points for too much of it: up to five text sources on screen at once (goal, tutorial card, Wren bubble, prompt, controls strip, `round1_fable_47_in_enclosure.png`), and goal line and tutorial card often said different things (goal "Feed the puffin" while the card said "Be a detective 0/2", `round1_fable_10_deck_by_enclosure.png`).
S2 Fun per minute: 3 (estimate), the only thing my hands enjoyed was the 15-second crouch catch. The rest of the first rescue is walking a marker, pressing E on text, and sleeping seven times. With no goal there was nothing to play with.
S3 Feel and controls: 5 (estimate, no real hands), movement, step-up, swimming and getting out of the water all worked and nothing trapped me. The enclosure fences on deck make walking between the stations fiddly, and the camera goes outside the hull at the helm (`round1_fable_68_flight.png`).
S4 Visuals: 6 (estimate, software renderer), the title, the ship, the characters and the houses are charming and have an identity. The islands do not: each is a flat disc with things placed in a ring (`round1_fable_14_top_island.png`, `round1_fable_31_gullrock_top.png`, `round1_fable_61_saltmere_top.png`). Archive and world map are plain text panels. Creatures are tiny on screen.
S5 Sound and music: not played (no sound device in the VM).
S6 Creatures: 4, the loose behaviour is the best thing in the game (wary, flees, sleeps, eats a treat). But there is one of each, it is small, and once in the enclosure it is a label reading "Uneasy - recovery 15%". I felt nothing when I released it.
S7 Progression and pull: 4, the workshop list and locked seas promise a lot, but the second rescue is the first one again with different words, and "1/56" reads as 55 more of the same.
S8 Stability: 7, no crash, no stuck state, saves and settings held, co-op test clean. One rare bug made the player model break at low frame rate, one fence has no collision, one of the game's own tests fails.
S9 Co-op: not played (automated test only: 98 checks passed with host and 2 clients)
S10 Overall: 4, a well-built, clearly explained shell around a loop that is not yet a game: you are told what to do, you do it, you sleep.

## Buyer answers
Would pay today: no
Fair price today (USD): 0
Price it could reach (USD): 10 to 12, if islands become places with animals to find and the care loop asks for thought
Recommend, in one sentence: Not yet: it looks sweet and the airship is lovely, but you spend your time following an arrow and reading cards rather than finding animals.
Best moment: Creeping up on the puffin crouched, after it had run from me three times, and scooping it up. Second best: finding out I could ignore the puffin, fly to Saltmere and pick up a sleeping bat instead.
Wanted to quit when: Day 3 to day 7 of the first rescue: walk to the bowl, press E, walk to the hammock, press E, read the morning card, repeat.

## Bugs
B1 | Major | Ship deck, day 1 | 1. New game, catch puffin, settle it, open and close the world map at the helm. 2. Walk down the right-hand side of the deck towards the workshop while the frame rate is very low (software renderer, about 5 fps, game at double speed). | Expected: nothing special. Actual: endless warnings "Vector3 cannot be normalized" from `character_anim.gd` line 276 (`_lean_and_squash`), then 398 renderer errors "!v.is_finite()" (the player model's position became not-a-number, so it can no longer be drawn). Likely cause, from reading the code: the "squash" bounce maths blows up when one frame takes longer than about a tenth of a second. Would hit slow PCs and long hitches. | Once (second attempt did not reproduce) | none
B2 | Minor | Puffin Isle, fence on the hill at about (18, 3, -10) | 1. Walk up the hill to the burrow clue. 2. Walk east straight at the fence section. | Expected: fence stops you. Actual: you walk through its middle, both ways. | Always (3 of 3) | none
B3 | Minor | Game's own test `tests/smoke_creatures.gd` | Run it headless. | Expected: 0 failures. Actual: "FAIL creatures flee, and tire or get cornered, under a sprinting chase". In play, sprinting at the puffin three times never tired or cornered it either. | Always | none
B4 | Minor | Anywhere, after F1 | 1. New game. 2. Press F1 to skip the tutorial. | Expected: Wren's bubble goes away. Actual: "The lookout spotted a hurt puffin on this beach. Let's go and find it!" stays on screen for the rest of the session (still there 7 in-game hours later, 400 m out at sea). | Always | none
B5 | Minor | HUD | Play the first rescue. | Expected: goal line and tutorial card agree. Actual: they often name different tasks (goal "Feed the puffin" with card "Be a detective"; goal "Set up the puffin's enclosure" with card "Every day counts"). | Always | round1_fable_10_deck_by_enclosure.png
B6 | Minor | Hammock, any time | Press E on the hammock at 08:05 on day 1. | Expected: a question, or sleep only when it is late. Actual: 23 hours vanish at once; fed-today and the day's gathering are gone. | Always | none
B7 | Minor | Open sea | Swim away from any island. | Expected: an edge, a current pushing back, or a message. Actual: you can swim for ever (tested to 400 m by swimming and 1.5 km by teleport); the only way back is to swim the whole way. | Always | none
B8 | Minor | Any island, after catching | 1. Catch a wild creature. 2. Save and quit while carrying it. 3. Continue. | Expected: still in your hands. Actual: it is loose again and must be caught again. | Once (pipistrelle) | round1_fable_60_saltmere_loaded.png
B9 | Minor | Saltmere, about 11:00 | 1. Toss a treat near the sleeping fox cub. 2. Run to it (1.6 m, mood "Sniffing a treat"). | Expected: a prompt, or the "too big, needs the carry crate" line the otter gives. Actual: no prompt and no message. | Once | round1_fable_67_fox_E.png
B10 | Cosmetic | Ship, in flight | Stand at the helm during a flight. | Expected: camera inside the ship. Actual: camera sits outside the hull and looks in through the rail. | Once | round1_fable_68_flight.png
B11 | Cosmetic | Enclosure, release day | Walk to the healed puffin. | Expected: "Pick up puffin". Actual: "Pick up injured puffin" although it is ready to go home. | Always | round1_fable_21_enclosure_day.png
B12 | Cosmetic | Beach | Carry the puffin. | Expected: see what you carry. Actual: from the normal camera the basket and bird are hidden by the player. | Always | round1_fable_44_carrying.png
B13 | Cosmetic | Sea | Swim with a caught bat or puffin in its basket. | Expected: some reaction. Actual: nothing; only "Nothing to put it down on here" if you press E. | Always | none
B14 | Cosmetic | Clue spots | Press E twice quickly on a clue. | Expected: note closes. Actual: second press reopens the same note. | Always | none

## Top 5 fixes, most important first
1. Give the player something to work out. Right now the goal line states the method, the marker points at the creature from the first second, the clues are labelled sparkles, and the right food is already selected. Take the answers off the screen.
2. Make care matter and make it quick. Feeding and sleeping alone heals any patient (7 nights for the puffin), so reading clues is optional and wrong settings cost nothing. Show the animal reacting at once to a right or wrong choice, and cut the nights.
3. Put living animals on the islands. The only creatures you can interact with are one or two injured ones; the gulls, crabs and puffins around them are scenery that ignores you and your treats.
4. Rebuild the island template. Every island is a flat disc (ground height 1.5 everywhere) with a guide and a supply crate at the same two spots and clue sparkles in neat rings of four. From above they look like clock faces.
5. Fix the player model breaking at low frame rate (B1), the fence (B2) and the failing creature test (B3).

## Structure and freedom

**How much is reading, how much is choosing?** From my logs of the first rescue (new game to release):

- Text put in front of me: 15 tutorial cards, about 12 Wren bubbles, 5 lines of register dialogue, 3 fisher lines, 2 clue notes of 2 lines each, 9 different goal lines, a morning card on each of 7 days. Roughly 60 pieces of text in about 20 minutes.
- Decisions that changed anything: one. Crouch or not. Everything else had a single right answer that the screen had already given me.
- My estimate of where the time goes: about 45% walking to a marker or carrying, 30% reading, 20% sleeping or pressing T, 5% doing something with skill or thought.
- The one real puzzle is matching a clue ("Burrows dug into the grassy slope... Puffins shelter underground") to an option in a list of 15 ("a dark burrow nook"). The picker prints the clue at the top of the list, so even that is a reading match. And it is optional: with nothing set, the puffin went 15, 30, 45, 60, 75, 90, ready.

**Where exactly it railroads you**

1. Second 1: the goal line reads "The puffin is skittish: crouch (C) and creep up slowly." The answer arrives before the question.
2. The marker shows "7 m" to the puffin from the start (`round1_fable_06_after_move.png`). There is nothing to find.
3. Floating labels "Loose feathers" and "Webbed tracks" hang in the air next to the creature. They add nothing, because the arrow already points at it.
4. On a new island the guide says "an injured kittiwake on the right as you walk in" and "an otter on the left", the morning card names species and island, and the marker does the rest.
5. Clue spots are glowing stars on flat grass, 3 or 4 per species, grouped per species in a ring (`round1_fable_33_clue_cluster.png`). You hoover them up.
6. Release must happen at the exact spot it was found, with a marker on it.
7. The world map is a list of buttons (`round1_fable_49_world_map.png`); flying is 30 seconds of "Enjoy the view".

**Freedom that already exists, and nobody tells you.** I skipped the puffin, slept, flew to Saltmere on day 2, read a fox clue for a species I had not met, and caught a bat first. The goal line adapted without complaint. Clues can be read before the animal is caught. So the systems underneath are open; it is the layer on top (goal text, marker, cards, guide) that turns it into a checklist.

**Why islands feel like a playbook.** It is literal. Gullrock, Saltmere and the others are built from one recipe: disc of about 50 m radius, flat, guide 4 m left and supplies 5 m right of the path, six species each with a ring of clue stars, at most 2 injured animals at a time. Saltmere, "a busy little harbour town", is 15 houses in a perfect circle round an empty sand square, with the same lighthouse as Gullrock (`round1_fable_61_saltmere_top.png`, `round1_fable_62_saltmere_town.png`). The houses themselves are lovely. The place is not a place.

**What the moment-to-moment loop should be**

Land, look and listen, sneak closer, watch what the animals do, write it down by watching, spot the one that is hurt, catch it, build its space from what you saw, let it go among its own kind, and see the page fill in. Hands busy with sneaking, watching, luring and placing; text only as the reward (the notebook entry), never as the instruction.

**Proposals, most important first**

1. **The notebook is the game: completion is "every species discovered and its page filled".** Each of the 56 species gets a page with a silhouette and slots: seen, food, shelter, bathing, bedtime, call. A slot fills when you witness it. Rescue becomes the deepest way to finish a page (gold stamp), not the only way to count. Why: this is the collection you asked for, it uses the 56 species and four needs that already exist, and "0/56" becomes a promise of 56 different finds instead of 56 repeats of feed-and-sleep. The ending check today is "every species released once"; change it to "every page complete".
2. **Healthy wild populations on every island, run by the creature brain you already have.** Three to six of each resident species, living on a daily rhythm: feeding where their food is, bathing where they bathe, going to their shelter at their bedtime. The brain already has wander, alert, flee, seek food, eat, rest-at-bedtime. Then replace the sparkle clue spots with those behaviours. Old Maren already says "every evening they all come home to the hill at once. Worth a look around dusk." Make that actually happen and let seeing it fill the bedtime slot. Why: it turns reading into watching, fills the islands, and makes time of day matter.
3. **Take the answers off the HUD.** Goal line states the situation, not the method: "A hurt puffin was heard near the rock pools." No marker on a creature until you have seen it; before that, its call gives a direction. Tutorial cards appear only after a failure (the puffin has fled twice: "Try crouching"). Cut the 15 cards to about 5 and remove Wren bubbles that repeat the goal. Why: the crouch catch was the best moment only because I had failed first. One discovery the player makes is worth ten that are handed over.
4. **Make care an experiment with instant feedback.** Remove the pre-selected right food. When you set something, the animal reacts within seconds: walks into the burrow and settles, or sniffs and backs away. A right choice stamps the notebook at once, not at midnight. Feeding alone should hold the animal steady, not heal it; healing needs at least two needs met; with all met, one or two nights. Why: today the cheapest way through is to ignore the island entirely, and five of my seven nights were pure waiting.
5. **Break the island recipe: zones, height, and species tied to places.** Start with Gullrock because the theme is already there: kittiwakes on ledges of the stacks, seals on rocks you swim to, otters at a stream mouth, crabs under the jetty that Agnes talks about, a lighthouse you can climb to look for animals. Three or four distinct zones per island, with real height differences and things you cannot see from the ramp. Rare, night-only or weather-only species per island. Why: an island you can read from the top of the beak in one glance has nothing to explore.
6. **Find the patient yourself.** The injured animal is one of the flock, recognisable by a limp or a drooping wing. Replace the morning list "Lookout: an injured otter on Gullrock Skerries" with softer leads (the purple rumour lines are already the right tone) and let the crow's nest give a spyglass to scan with. Why: spotting the hurt one among many is the wildlife-rescue fantasy; being told species, island and side of the path is a delivery job.
7. **Release among its own, anywhere in its habitat.** Not at a marker on the exact spot. The released animal joins the wild group, stays there on later visits, and is a little tamer towards you. Why: it removes the "deliver the parcel back" feeling and gives the release a visible, lasting result.
8. **Things to do with no goal.** Treats that any animal reacts to (today the scenery animals ignore them and there is no feedback when you toss one), a ship cat you can pet, shells and feathers to pick up and display aboard, more than one gather spot per island per day, a sketch or photo of anything alive. Why: in ten aimless minutes on Puffin Isle I found one fisher, one piece of driftwood and three signs.
9. **A real map and a ship you steer.** A drawn chart with islands, fog banks and question marks instead of a button list; short manual flights where you can spot birds and islands on the way. Why: the airship is the game's best asset and it is currently a loading screen.
10. **Shorten or remove dead time.** The hammock should ask before eating 23 hours, T should not be the main verb of days 3 to 7, and no rescue should need more than two nights. Why: the first hour decides refunds.

## Three things to keep exactly as they are
1. The loose-creature brain: wary, fleeing, dozing, eating a treat, caught only when calm or asleep. It is the one system that already makes a good moment.
2. The look of the ship, the title screen, the characters and the little houses, and the HUD's key caps and prompts.
3. The open structure underneath: you can ignore the first patient, fly anywhere unlocked, and read clues in any order, and the save, settings and co-op sync held up to everything I threw at them.

## Ideas (optional, at most five, original only: no copying of existing games)
1. Calls as a compass: every species has a call already; play it from the animal's direction and let the notebook "call" slot fill when you have followed one to its source.
2. Enclosure as a diorama: what you set (burrow, seawater, dusk lamp) appears as real objects, and the animal uses them, so a finished enclosure is a small portrait of the island it came from.
3. The released animal sends something back: a feather on the rail, a visit when you next anchor, the flock coming closer.
4. A "quiet hand" skill: the longer you stay still and crouched near a group, the more they ignore you; lets patient players get the rare observations.
5. Crew who disagree: Wren and the island guide give different guesses about a need, and the animal's reaction tells you who was right.

## Summary line
round=1, tester=fable-5.2, S1=7, S2=3, S3=5, S4=6, S5=not played, S6=4, S7=4, S8=7, S9=not played, S10=4, pay=no, price=0, goals_done=13/22, blockers=0
