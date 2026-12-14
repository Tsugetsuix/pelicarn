# Pelicarn playtest report

Round: 4
Tester (model or person): Fable 5.2 (Claude, AI model)
Date: 2026-12-14
Build tested (commit or folder date): commit 515c7c8 (branch `claude/project-thread-0ugg1o` = main after PR 35: puffin cliffs, ship upgrades and progression, controller support, round 3 fixes)
Machine: cloud VM, Linux, 4 cores, no GPU (software OpenGL through xvfb), no sound device
How tested: partly played (the real game driven by my own throwaway driver scripts through its input: real key events, and real `InputEventJoypadButton` / `InputEventJoypadMotion` events for the controller part; screenshots looked at by me; no real hands)
Minutes played: about 40 minutes of driven play in 12 sessions. Solo: the guided opening (131 s from "new game" to Wren's goodbye, table included), three sessions on the new cliffs (walking both slopes, the clifftop, the edge, a ledge, the sea, a sea stack, gliding, the north updraft), every field first-aid game in five play styles, a 7-day loop (rescue, release, Nell's job and driftwood every day, five things ordered or built), three flights by hand (a low pass into the cliffs, the Mistbank without and with the fog lantern, a loop and a docking), and one controller-only session from the title screen to the helm. Co-op: host + 2 clients as three game processes through the whole opening with the table beat and an order at the workbench (about 2.5 minutes), plus the game's own `run_net_test.sh 3` (host + 3 clients).
Average frame rate: not measurable (software renderer). Under xvfb the world now runs at about one thirteenth of real time at 1280x720, so every screenshot session was kept short; I can't say what that means on a real graphics card.

Notes on method. Sessions started in the world scene on an empty save (the controller session started at the title screen and went through "New game" with the pad). Walking, sneaking, treats, E, gliding, the helm and all mini-game input went through real input events; a mini-game "player" presses with a human delay (0.2 to 0.4 s) and reads what a player sees (the amber tell, the loose end). Workshop and pantry buttons were "clicked" from code in the keyboard sessions and pressed with the pad's A button in the controller session. Long walks that were not under test were replaced by a teleport plus a real last few metres. One shortcut that matters: for the barrier crossing I gave myself 4 supplies and reputation 2 from the script (my honest 7-day loop ended at reputation 1, see B2), then ordered the lantern at the workbench, slept, and flew by hand. Feel, fun and visual scores are estimates. Sound could not be heard. Code was read to name the file behind each finding. Not re-tested this round: save slots and settings surviving a restart (G12), natures and wild groups, legends, cabins, the winch line.
The repository's `.godot` class cache was stale after the merge: every run failed with "Identifier DirInput not declared" until I ran `--import` once (B14).
The game's own co-op test with 3 clients: 299 passes, 0 failures (round 3: 268 and 1).

Screenshots: `/mnt/project-files/pelicarn/playtests/round4/round4_fable_01` to `_33` (28 to 33 come from the game's own `tests/screenshot_upgrades.gd`, the rest from my sessions).

## Goals
G1: Done, minute 1. Same strong start as round 3, now with the cliffs behind Wren (`round4_fable_01_opening_wren_hello.png`).
G2: Done, minute 2.2. The opening took 131 s: hello 8 s, walk 7 s (after I had stood still 23 s to see her wait), creep and treat 15 s, first aid 7 s, back aboard 16 s, treatment table 12 s, pen and food 20 s, goodbye 23 s. Wren never got stuck, floated or jumped. No field note wrote itself while she led (round 3's B4: fixed).
G3: Done, minute 1.2. Crouch, treat, E, fold the wing. Playing by the rule (let go 0.3 s after the amber tell) scored 1.00.
G4: Done, minute 1.8. Wren registers it aboard, then stands by the treatment table: "The treatment table first. Lay it down there and press E: a good bandage helps it heal." Goal line and marker agree (round 3's B5: fixed). Bandage played at a human pace: "Perfect work! The puffin heals 25% faster now."
G5: Done. With the tutorial skipped the bathing and shelter notes arrived in the same second, 4 s after I stopped next to the hurt puffin, while the first-aid panel was open (B7). Bedtime and seawater came as archive entries at midnight.
G6: Done for food, seawater and lamp. The nook kit was again not placed: I was still holding the empty bucket, which has nowhere to go back to (B12).
G7: Done, in-game day 3 at 07:45 (two nights), "Homeward Bound", a puffin feather for the cabin shelf.
G8: Done. Honest earnings: Nell's bolts 2 a day, driftwood 1 a day, release gift 2. Ordered the second enclosure on day 1 (scaffolding on deck, "Nell worked through the night: the second enclosure is ready!", morning note line), the galley on day 2, the crow's nest on day 5; bought the carry crate and binoculars at once.
G9: Done with help (the reputation for the fog lantern came from my script, B2). Flew by hand: cast off, climbed to 52 m, Full ahead, 27 s to Bramble Isle. Without the lantern the ship stopped 190 m out with "The Mistbank is too thick to fly through... (Needs the fog lantern.)". With it: "The fog lantern cuts a bright path through the Mistbank. Green islands appear out of the haze: the Greenmantle Sea!", the wall went, "Through the Weather". I overshot the Bramble anchor at full speed and did not dock there (my flying); docking by hand at Puffin Isle worked first time ("E: Dock at Puffin Isle", 4 s, "Smooth Landing").
G10: Not done (a hedgehog with thorns was waiting 4 m from where the ship arrived; no time left).
G11: Done for the new land. Pushed and jumped at the inner rock bank in two places: blocked cleanly at 46 m from the centre, walked away again. Stood on a sea ledge, on a sea stack, at the cliff edge; swam at the cliff foot; flew the ship into the cliffs four times ("Bonk! Pelicarn nudges the island and bounces back. Nothing broken, only pride.", crew stayed on deck). No wedging, no fall through the world, no auto-unstick event. One trap: B1.
G12: Not done (settings were changed with the pad, but no quit and restart).
G13: Done. The cliffs give the island a second place to go: up the colony slope among the burrows, look back at the ship, run off the north edge with the umbrella, ride the updraft from 15 m to 38 m in five seconds and land back on the turf.
G14: Done (crouch and treat in the opening).
G15: Done, without trying (B7).
G16: Not done as written: bandage and medicine at the table, wash as a stand-alone panel, thorns not. All six field games played, each five ways.
G17: Not done fully: food and bucket by hand, nook kit not placed.
G18: Not done (no trust or following for patients; friends not reached).
G19: Done. Hand flying, docking, the glider off the cliffs and off the deck in flight (17.8 s in the air from 45 m). Winch line not re-tested.
G20: Not done as written. Three scripted players for 2.5 minutes, not 20 minutes with four.
G21: Not done (the co-op session ended at "patient treated, fed in its pen, second enclosure on order").
G22: Not done (cabins not tested).

## Scores (1 to 10, or "not played")
S1 Clarity: 8, same as round 3. Wren's table beat closes the last gap in the opening, the hammock says when it is for, the helm panel says "Bramble Isle: 193 m N (locked)" and "E: Dock at Puffin Isle". Held at 8 because the new things explain themselves less well: nothing says how reputation is earned while six workshop cards say "Needs reputation N" in red, and the cliffs don't show which slope leads to the high top (B1).
S2 Fun per minute: 7 (estimate), same. The first-aid games now reward playing them (fold by the rule 1.00, hold and ignore it 0.50, hammer keys 0.13), and the cliff, umbrella and updraft are the best half minute in the game. But a normal day after the first rescue is still Nell's same three bolts, one piece of driftwood and ten presses of the wait key.
S3 Feel and controls: 7 (estimate, no real hands), up from 6. E no longer reaches through the deck, no wedging on the new terrain, the ship turns and docks predictably by hand, and the controller worked on every screen I tried.
S4 Visuals: 8 (estimate, software renderer), same number, but the top of the band now. Puffin Isle with its banded cliffs, burrows and sea stacks is the first place in the game that looks like its concept art (`_09`, `_12`), and the first-aid panel now leaves the animal in view (`_03`). Held back by the dark mini-game panel, the low-contrast emote wheel (`_23`) and cards that sit on top of each other (B8).
S5 Sound and music: not played (no sound device)
S6 Creatures: 7, same (not this round's subject). The colony on the slope makes the island feel lived in.
S7 Progression and pull: 7, up from 6. Ordering a part, seeing the scaffolding, waking to "Nell finished the galley overnight. Go and have a look!", and flying through a wall that stopped you yesterday is a real loop with a real payoff. It loses a point to the stall in the middle: from day 3 to day 6 I had supplies and nothing I was allowed to order (B2).
S8 Stability: 8, up from 7. No crash, no stuck state, no script error from the game in any session, co-op test clean. One engine error when a menu opens (B10) and the stale-cache trap for anyone running from a fresh pull (B14).
S9 Co-op: 8 (scripted players, an estimate), up from 7. Host and two clients stayed in step through the opening, the table beat, the helper at both the animal and the table, and an order at the workbench (supplies, order and scaffolding the same on all three). Round 3's joining glitch did not come back: both clients saw the host's Wren as a puppet the moment they joined.
S10 Overall: 7, same number, a stronger 7. Three of round 3's five top fixes are done and the new island and the upgrade loop are both good. What keeps it from 8 is the same thing as last round: the days between the big moments.

## Buyer answers
Would pay today: yes
Fair price today (USD): 10
Price it could reach (USD): 13 to 15
Recommend, in one sentence: A warm airship game where you splint a puffin's wing on a cliff island, order ship parts that are built while you sleep, and then fly your pelican through a fog wall yourself; the quiet days in between still need more to do.
Best moment: Running off the north cliff with the umbrella, catching the updraft, and looking back down at the whole island, the sea stacks and the ship from 38 m (`round4_fable_12_updraft_over_cliffs.png`).
Wanted to quit when: Day 6, 7 supplies in hand, every remaining workshop card saying "Needs reputation" and the goal line saying only "Something is hurt somewhere on Puffin Isle. Look and listen."

## Bugs
Priority P1 = fix before anyone else plays, P2 = fix this round, P3 = when convenient. No P1 found.

B1 | Major (P2) | Puffin Isle, colony slope top (north) | 1. Walk up the colony slope from the grassy hill (9 s, easy). 2. At the top, turn west towards the high clifftop and walk, sprint or jump at it (tried from 4 places). | Expected: the slope the island leads you up reaches the cliffs, or it is plain that it doesn't. Actual: the slope top is at 17 m, the clifftop next to it at 22 to 24 m, with a 5 to 7 m wall between (`_08`); best height reached 18.3 m. One sprint-jump at it went over the sea side and dropped me 12.9 m onto a ledge at (-13.8, 5.4, -81.4); a ledge has no way up, so it is a jump into the sea and a 39 s sprint-swim round to the east beach. The west slope by Maren's camp does connect (walked onto the top at (-76, 21.5, -3)), but nothing points there. `puffin_cliffs.gd:37-40` (SLOPES, SLOPE_TOP 17 against HEIGHT 17-25), `:126 _profile` | Always | round4_fable_08_step_up_to_high_clifftop.png, round4_fable_13_on_a_ledge.png
B2 | Major, design (P2) | Workshop, days 3 to 6 | 1. New game, rescue and release the first puffin (day 3), do Nell's job and the driftwood daily, order what you can. | Expected: always something to work towards that the game names. Actual: after the release reputation is 1. Second enclosure, galley, crow's nest, carry crate and binoculars are done by day 5; everything else needs reputation 2 to 15. On day 6 I had 7 supplies and nothing to order, and the first sea upgrade (fog lantern, reputation 2) needs a second full rescue. The cards say "Needs reputation 2" in red and the footer says where supplies come from, but nothing says where reputation comes from, and the goal line goes back to "Something is hurt somewhere". (Mending the beach gave +3 in round 3; this round my driver did not finish it, so I can't say if it still does.) `upgrades_db.gd:14` (fog_lantern), `hud.gd:757` (status line), `hud.gd` workshop footer | Always | round4_fable_26_pad_workshop.png
B3 | Minor (P3) | Sea round the cliffs | Glide or fall into the sea anywhere along the north or west cliffs. | Expected: some way back up near where you fell. Actual: the lowest ledge is about 5 m above the water along the whole cliff, so the only way out is to swim to the east beach (39 s sprinting from the north face). The overboard net only comes more than 220 m from an island. A low landing rock or a rope on the north side would do. `puffin_cliffs.gd:42` (LEDGES) | Always | round4_fable_14_swimming_at_cliff_foot.png
B4 | Minor, design (P3) | Any day | Press the wait key ten times, then the hammock. | Expected: the 18:00 rule makes the day matter. Actual: the hammock now refuses nicely ("You're not sleepy yet. The hammock's for after 18:00; the day is still yours."), but the wait key skips ten hours in three seconds, so feed, T x10, sleep is the same loop as before. `game_clock.gd:38` | Always | none
B5 | Minor (P3) | Controller, emote wheel | Hold LB. | Expected: a controller hint and readable labels. Actual: the hint reads "Point and let go" (a mouse word), the labels are grey on the sky and the wheel is drawn over the island title; the left stick keeps walking the player while it is open. `social_ui.gd:108`, `:247` | Always | round4_fable_23_pad_emote_wheel.png
B6 | Minor (P3) | Controller, achievements screen | Title, Achievements with A. | Expected: the list scrolls with the stick or d-pad. Actual: focus starts on the scroll box, the first d-pad press jumps to "Back" and stays there; I could not find a way to scroll (not checked with the right stick). `menus.gd:1121 open_achievements` | Always | none
B7 | Minor, design (P3) | Field notes after the opening | Tutorial skipped, stand next to the hurt puffin and start the first aid. | Expected: a note needs watching. Actual: "Field note, puffin (bathing)" and "(shelter)" both arrived 4 s after I stopped, with the first-aid panel open and my back to the colony. During Wren's opening none arrive (fixed). `wildlife.gd` (WATCH_TIME, no "panel open" or facing check) | Always | none
B8 | Minor (P3) | Morning after a part is built | Order a part, sleep. | Expected: read the morning note. Actual: "Shipwright" and "Overnight Delivery" unlock at the moment you wake and their card sits on the top of the morning note (both top right). Two achievements for one event, too. `achievements.gd:622` (CARD_TOP) against the morning note in `hud.gd:283` | Always | round4_fable_29_upgrade_parts_side.png
B9 | Minor (P3) | Flying into a locked sea | Fly at the Mistbank without the lantern and keep the throttle open. | Expected: the ship turns or the message fits. Actual: "Pelicarn turns back" but she only stops and creeps forward again; the same toast came three times in 16 s. `sky_db.gd:46`, `ship_flight.gd:387 _barriers` | Always | none
B10 | Minor (P3) | Title or pause, "Play together" | Open the screen. | Expected: nothing in the log. Actual: "ERROR: Node not inside tree. Use look_at_from_position() instead." every time. `menus.gd:1357` (`cam.look_at` before the camera is in the tree) | Always | none
B11 | Cosmetic (P3) | Colony slope top | Look west from the top of the slope. | Expected: sea stacks in the sea. Actual: one stack stands in the turf beside the slope top. `puffin_cliffs.gd:401-406` (placed at coast + 14..30 m without checking for land) | Always | round4_fable_08_step_up_to_high_clifftop.png, round4_fable_07_slope_top_view_to_ship.png
B12 | Cosmetic (P3) | Pen care | Pour a bucket, go back to the pump. | Expected: a place for the empty bucket. Actual: the pump only offers "E: Fill the bucket (pick the water)"; with the bucket still in hand the nook store says "No room here" (round 3's B19, still there). `care_source.gd` (pump) | Always | none
B13 | Cosmetic (P3) | Goal line, co-op and table | a) A friend carries the patient back. b) The patient lies on the treatment table. | Actual: a) the carrier reads "Carry the puffin aboard with Wren." while host and the other friend read "Carry the puffin up Pelicarn's beak to Wren."; b) everyone, the player treating included, reads "Pick up the puffin and put it in a free enclosure on deck." during the bandage game. `goals.gd:83` | Always | none
B14 | Minor (P3, tools) | Fresh pull of main | Run any test or `tests/run_net_test.sh` without `--import` first. | Expected: it runs, or says why not. Actual: "Parse Error: Identifier DirInput not declared" in `treatment_ui.gd:82`, `net.gd` and `menus.gd` fail to compile, the world loads half-built and the net test just waits for its timeout. One `--import` fixes it; the net test script could run it itself. | Always after new `class_name` scripts | none
B15 | Cosmetic (P3) | Helm | Take the wheel while a toast is up. | Expected: the toast above the panel. Actual: toasts are drawn behind the helm panel. | Always | round4_fable_27_pad_helm_panel.png
B16 | Cosmetic (P3) | Morning note | Sleep on day 3 and day 4. | Expected: different news. Actual: days 4 and 5 showed the same three lines (showers and a rainbow, an animal hurt on Gullrock, a cogmouse at Saltmere). Seen once; may be chance. `happenings.gd:108 roll` | Once | none

Round 3's bugs, re-checked:
- B1 splint: fixed. By the rule 1.00 (6.6 s); letting go only at the red 0.50 to 0.75; holding throughout 0.50; hammering 0.13.
- B2 first press counts as a move: fixed in the code I read (`treatment_ui.gd:267-285`), and hammering no longer pays (towel 0.30, lever 0.48, wash 0.05, warm 0.00). I did not see it directly: my careful player waited for the towel to swing before pressing, and the board stays frozen until the first press, so it sat there the full 20 s until the clock started itself. A small clarity point in itself: "Press when it's over the towel" can't be judged on a board that doesn't move yet.
- B3 E reach by height: fixed. No prompt on the sand under the helm.
- B4 notes during the opening: fixed (0 notes in 131 s). See B7 for after it.
- B5 Wren's table beat: fixed, solo and with three players.
- B6 joining during the opening: fixed (both clients got the puppet at once).
- B7 achievement rain: better. Unlocks in the opening: First Page, Gently Does It, Steady Hands. I could not check the "+N more" card in a picture.
- B11 hammock at any hour: fixed (but see B4).
- B12 co-op test failure: gone (299 of 299).
- B19 bucket: still there (B12). The "broom puts itself down" half was my driver aiming at droppings that weren't there; sweeping works.
- Not re-checked: B8 (E just after first aid), B9, B10, B13 to B18.

Controller, what worked (one session, real joypad events): title menu with d-pad and left stick, Settings with LB / RB tabs and B back, Play together, Credits, New game and slot with A, walking and camera on the sticks, A jump, Start pause and B resume, notebook on View with RB to turn the sea and B to close, emote wheel on LB with the right stick, pantry picker with X then d-pad and A, workshop order with A and B to close, helm with X, one throttle step per stick push (held 1.5 s = one step), A climb, D-pad up map with a pin focused and "B to close", B closes the map without leaving the wheel, Menu leaves the helm. Glyphs were right everywhere I looked under a display: "Left stick walk, Right stick look, A jump, LT run" (`_20`), an X key cap on the prompt (`_24`), "archive (View)", "(A) choose (B) back (LB / RB) switch tabs" (`_17`), the helm panel (`_27`), "B: do it quickly and move on" in the first-aid footer. All six field games played with stick and X scored the same as with keys. Note for testers: in a headless run every key name falls back to the keyboard (`hud_style.gd:169`), so glyphs can only be checked with a display.

## Top 5 fixes, most important first
1. Give the middle of the game a ladder (B2). Say on the workshop cards how reputation is earned ("each rescue +1, mending an island +3"), let the goal line name the next reputation step when supplies are piling up, and put the fog lantern within reach of the first release (reputation 1) so the first barrier crossing, the best new moment, comes on day 3 or 4 and not after an empty stretch.
2. Join the colony slope to the high clifftop (B1), or make the wall read as a wall. A ramp of turf at the slope's west edge would let the opening's island lead straight up to the view, the edge and the updraft. Add one low way out of the sea on the north side (B3).
3. Give the quiet day something to do (B4, same as round 3's fifth fix). Nell's job is the same three bolts in the same places every morning; vary where they are, add a second job kind, and make the wait key cost something or ask ("Skip to evening?").
4. Tidy the overlaps: achievement card on the morning note (B8), toasts under the helm panel (B15), emote wheel over the island title with mouse wording on a pad (B5), the achievements list on a pad (B6).
5. Make notes need watching outside the opening too (B7): no notes while a panel is open, and the animal has to be in front of the camera.

## Three things to keep exactly as they are
1. The cliffs, the burrows on the slope and the north updraft: run off the edge, rise 22 m in five seconds, land back on the turf, or glide 71 m down to the beach by the ship.
2. Ordering at the workbench, scaffolding where the part will be, and "Nell worked through the night" with its line in the morning note.
3. The first barrier by hand: stopped with a plain message the day before, then the lantern "cuts a bright path" and the wall is gone for good.

## Ideas (optional, at most five, original only: no copying of existing games)
1. A puffin burrow on the clifftop that is too deep to see into by day; at dusk with the hand lantern you can count the eyes, and that count is a notebook entry.
2. Nell leaves her tools on the scaffolding overnight; the ship cat sleeps on whichever part is being built, so you can tell from the deck what is on order.
3. The first time through each barrier the whole crew comes on deck to watch, and whoever is not at the wheel can ring the ship's bell for a small shared achievement.
4. A ledge halfway down the north cliff where a tangled animal can only be reached by gliding in, so the cliffs get a rescue of their own.
5. Reputation shown as letters pinned up in the head room: one from each island you helped, readable, and the count on the wall is the number the workshop asks for.

## Summary line
round=4, tester=fable-5.2, S1=8, S2=7, S3=7, S4=8, S5=not played, S6=7, S7=7, S8=8, S9=8, S10=7, pay=yes, price=10, goals_done=14/22, blockers=0
