# Pelicarn playtest report

Round: 3
Tester (model or person): Fable 5.2 (Claude, AI model)
Date: 2026-12-14
Build tested (commit or folder date): commit 1673139 (branch `claude/project-thread-0ugg1o` = main after PR 32: guided opening, injury cases, natures, legends and mending)
Machine: cloud VM, Linux, 4 cores, no GPU (software OpenGL through xvfb), no sound device
How tested: partly played (the real game driven by my own throwaway driver scripts through its input: real key events for walk, crouch, E, F, the mini-game keys; screenshots looked at by me; no real hands)
Minutes played: about 35 minutes of driven play in 9 sessions (not the 90 asked for: this round went deep on the changed features instead of a full 5-day run). Solo: the whole guided opening twice (137 s from "new game" to Wren's goodbye), every field first-aid game 4 to 5 times in different play styles, a 4-day rescue from catch to release, a map voyage walked on deck, night and lantern, mending Puffin Isle, 60 s of watching wild groups. Co-op: host + 2 clients as three game processes through the whole opening (client 1 does the first aid, client 2 holds the animal), plus the game's own `run_net_test.sh 3` (host + 3 clients).
Average frame rate: not measurable (software renderer)

Notes on method. Sessions started in the world scene on an empty save with Wren's guide switched on (she is off by default in script runs), not at the title screen. Walking, sneaking, treats, E and all mini-game input went through real key events; a mini-game "player" presses with a human delay (0.15 to 0.35 s) and reads the same things a player sees (red flinch, needle, loose end). Pickers were "clicked" by pressing the button from code. Long walks that were not the thing under test were replaced by a teleport plus a real last few metres. Feel, fun and visual scores are estimates. Sound could not be heard. Code was read afterwards to name the file behind each finding. Not re-tested this round: title screen and menus, settings and save slots (G12), the break-the-world tour (G11), glider and winch, flying by hand, workshop.
The game's own co-op test with 3 clients: 268 passes, 1 failure (B12).

Screenshots: `/mnt/project-files/pelicarn/playtests/round3/round3_fable_01` to `_19`.

## Goals
G1: Done, minute 1. You stand at the foot of the beak ramp, Wren waves and says "Something is crying out on the island. Walk with me.", the goal line says "Walk with Wren. She heard something hurt." (`round3_fable_01_opening_wren_hello.png`). Nothing to work out.
G2: Done, minute 2.5. The whole opening took 137 s playing briskly: hello 8 s, walk to the puffin 15 s, creep and treat 15 s, first aid 9 s, walk back and up the ramp 17 s, pen 10 s, food 10 s, goodbye 23 s. Not too long. She never got stuck, never floated, never jumped, in three runs (solo twice, co-op once).
G3: Done, minute 1.5. Crouch, treat, E, fold the wing, it sits in the basket.
G4: Done, minute 2. Wren registers it herself once you are aboard, then waits by the free pen.
G5: Done, but far too easily: see B4. The bathing and shelter notes wrote themselves within the first minute while I was following Wren, in every run; the bedtime note too in 2 of 3.
G6: Done for food, seawater and lamp. The nook kit was not placed this round (my driver's mistake, not the game's).
G7: Done, in-game day 3 (two nights), about 2 minutes of real time because the hammock works at 07:00 (B14).
G8: Not done (not attempted; 2 supplies after the release).
G9: Done by map autopilot (35 s to Gullrock). Flying by hand not re-tested.
G10: Not done (not attempted). After the release the goal line said "You can afford the second enclosure. Build it at Nell's workbench." and a small hedgehog and swift were out there, so round 2's dead end looks improved.
G11: Not done this round (not re-tested). For what it is worth: no stuck or auto-unstick event in about 20 minutes of driven walking, three pours at the basin from the bow side included (round 2's B1 did not come back).
G12: Not done this round (not re-tested).
G13: Done. Mending the beach (4 pieces of wreckage to the salvage crate, 57 s, "Puffin Isle is thriving again!") and a minute of crouching by the puffins: one napped, two played, gulls bickered.
G14: Done (crouch + treat in the opening).
G15: Done, without trying (B4).
G16: Not done as written: bandage, medicine and wash played (wash only as a stand-alone panel), thorns not. All six field games played.
G17: Not done fully: food and bucket by hand, nook kit not placed.
G18: Not done. No trust or following for patients; released friends that greet you were not reached.
G19: Done for the part that changed: walked, jumped and opened the pantry on deck during a map voyage (`round3_fable_11_walking_deck_midflight.png`). Glider, winch and hand flying not re-tested.
G20: Not done as written. Three scripted players for 2.5 minutes (the opening), not 20 minutes with four.
G21: Not done (the co-op session ended at "patient fed in its pen").
G22: Not done (cabins not tested).

## Scores (1 to 10, or "not played")
S1 Clarity: 8, up from 7. Wren walking the first rescue with you is the right idea and it works: short lines, she waits, the goal line follows her. Points off: she walks you past the treatment table without a word while the goal line mentions it in brackets, the goal line still says "Something is hurt somewhere" for up to 18 s after she says "Shh. There. See it?", nothing ever tells you the lantern key, and the mini-game panels have traps (B1, B2).
S2 Fun per minute: 7 (estimate), up from 6. The first ten minutes are now dense: sneak, treat, a first-aid moment that differs per injury, carry, feed, and a deck you can walk while the ship flies. It stays at 7 because the hands-on games are 10-second panels with shapes on them, two of them reward not playing (B1, B2), the notebook fills itself in a minute, and you can sleep through any day.
S3 Feel and controls: 6 (estimate, no real hands), up from 5. No wedging this round, walking the deck in flight is solid (deck height 8.00 to 8.15 for 35 s, five jumps, never slid off). E still ignores height (I took the helm from the sand under the ship), and E with a broom in hand put the broom down instead of sweeping once.
S4 Visuals: 8 (estimate, software renderer), up from 7. The pelican ship over the beach, the lush island, a moonlit deck with a warm lantern pool and the line-wrapped puffin are all screenshot material (`_03`, `_12`, `_13`, `_14`). The thin brass focus outline is tasteful (`_04`). Down a point for the first-aid and table panels (a dark box with a tan circle, unlike the paper UI everywhere else) and a crowded first screen (island title, goal, key caps, subtitle, species stamp and achievement card at once).
S5 Sound and music: not played (no sound device)
S6 Creatures: 7, up from 6. Injuries you can see on the animal, a patient that sits properly in its basket, natures that show as behaviour (a sleepy one napping at 9 in the morning, a greedy one asking for a treat), pairs that play and squabble. Still tiny at walking distance: at the "Shh. There." moment the puffin is a dark dot 11 m away (`_02`).
S7 Progression and pull: 6, up from 5. After the first release there is now a next step (build the pen), a keepsake and a thriving island. But the notebook's best hook (working out needs) is spent in the first minute, four achievements pop in the first 70 seconds so they stop meaning anything, and mending the beach pays reputation +3 for one minute of carrying against +1 for a whole rescue.
S8 Stability: 7, up from 5. No crash, no stuck state, no lost player in any play session. One script error in the HUD prompt (B10), one failing check in the 4-process co-op test (B12).
S9 Co-op: 7 (scripted players, an estimate), up from 6. Host and two clients went through the whole opening in step: every machine heard Wren's lines, saw the same beat and goal, the first-aid panel opened only for the player doing it, and the friend's "E: Hold the puffin still (makes it easier)" showed "(held steady: easier!)" on the other screen. Holding still is a real second job now. Marked down for the joining glitch (B6).
S10 Overall: 7, up from 6. The first fifteen minutes now feel like a finished game's opening. What is missing is depth in the hands-on moments and a reason not to skip the days.

## Buyer answers
Would pay today: yes
Fair price today (USD): 8
Price it could reach (USD): 13 to 15
Recommend, in one sentence: A warm little airship game where an old archivist walks you to a hurt puffin, you fold its wing, carry it home in a basket and watch it get better; lovely first evening, thin after that for now.
Best moment: Crouching next to Wren, tossing a treat, then walking back up the beak of a pelican-shaped airship with a puffin sitting upright in my basket while she hurries ahead to show me the pen.
Wanted to quit when: The towel game told me "It wriggled out of the fold!" on my very first key press, before anything on the panel had moved (`round3_fable_06_field_towel_first_press_miss.png`).

## Bugs
Priority P1 = fix before anyone else plays, P2 = fix this round, P3 = when convenient. No P1 found.

B1 | Major (P2) | Field first aid, "Fold and splint" (the first mini-game every player meets) | 1. New game, reach the hurt puffin, E. 2a. Hold E from start to finish and ignore the red flinches. 2b. Or play by the rule: let go when it turns red (I let go 0.22 s after the red shows). | Expected: playing by the rule scores better. Actual: holding E throughout scores 0.70 in 6.0 s, every time. Playing by the rule scored 0.70, 0.55 and, with a friend holding the animal, 0.49 ("It's a bit shaken"). The push is counted on the first frame of the flinch, so a human can never let go in time; there is no warning before the red. `field_aid_ui.gd _splint_step` | Always | round3_fable_05_field_splint_panel.png
B2 | Major (P2) | Field games "towel" and "lever" (played); table game "medicine" takes the same path in the code (not played that way) | 1. Start the first aid on an oiled or stuck animal. 2. Read "Ready when you are", press E once. | Expected: the first press starts the game. Actual: nothing moves until the first press, and that same press is also counted as a move at the frozen position: a miss in the towel game ("It wriggled out of the fold!") and a weak heave (0.31) in the lever game. Best lever score for someone who presses to start is about 0.77; hammering E three times gives 0.78 in 1.2 s; the only way to 1.00 is to wait 20 s for the clock to start by itself. `treatment_ui.gd _input` sets `_started` and then passes the same event to `_game_input` | Always | round3_fable_06_field_towel_first_press_miss.png, round3_fable_18_field_lever_first_press_counts.png
B3 | Major (P2) | Anywhere under or over something usable; found at Puffin Isle under the ship | 1. New game (tutorial skipped). 2. Walk on the sand to the spot under the helm (ship-local 4.6, -1.2, -4.5; the helm is at y 8). 3. Prompt "E: Take the helm" shows; press E, then M, pick Gullrock. | Expected: no prompt 9 m below the wheel. Actual: "You take the wheel", and on picking an island you are moved up to the helm and fly off. Reach is measured flat. `player.gd _update_focus` (`to.y = 0.0`) | Always | none
B4 | Major, design (P2) | Opening walk on Puffin Isle | 1. New game. 2. Follow Wren to the puffin, nothing else. | Expected: needs are something to find out after the rescue ("Watch its wild kin to learn what it needs", she says at the end). Actual: "Field note, puffin (bathing)" and "(shelter)" arrived between second 35 and second 80 in every run (3 solo, 1 co-op), before or during the first aid; "(bedtime)" too in 2 of 3 solo runs. That bedtime note came at 08:44 and 09:12 in the morning with the text "At dusk the puffins all fly home": a sleepy-natured puffin's nap counts as showing its bedtime. `wildlife.gd` (WATCH_TIME 3 s at 11 m, no need to stand still), `creature_brain.gd showing_need` (returns "lamp" for any REST, naps from `_nature_whim` included) | Always | round3_fable_09_notebook_notes_after_1_minute.png
B5 | Minor, design (P2) | Opening, back aboard | Follow Wren from the first aid to the pen. | Expected: the treatment table is part of the first rescue, or not mentioned. Actual: Wren leads straight to the pen; the goal line says "Put the puffin in a free enclosure (treat it at the table first to heal faster)". A new player skips the bandage game and the +25%. `wren_guide.gd` beats, `opening_db.gd` | Always | none
B6 | Minor (P2, co-op) | Joining a host during the opening | 1. Host starts a new game. 2. A client loads the world, 6 to 9 s later joins. | Expected: the friend sees the host's Wren. Actual: the client had started a Wren of its own while still offline; on joining it heard "I'll be in the head room if you need me." as its first line and for about 10 s showed Wren at beat 7 near the ramp (2.9, 1.5, 30.4) while the host's Wren was at the puffin (12.0, 2.6, -2.1). Then it matched. `tutorial.gd _update_guide` does not look at `SaveGame.joining`. I joined from a script; from the menu the offline gap may be shorter, so please check there. | Always in my setup (2 of 2 clients) | none
B7 | Minor (P2) | First two minutes | Play the opening. | Expected: achievements mark moments. Actual: First Page (second 1), Nature Watcher and Ruffled Feathers (walking past the puffins, I never saw what they were for) and Gently Does It: four cards in the first 70 seconds, a fifth (Steady Hands) at the table. The card also sits on top of the supplies, rank and notebook chips. `achievements_db.gd`, `wildlife.gd _watch_social` | Always | round3_fable_01_opening_wren_hello.png
B8 | Minor (P3) | After a field game | Finish a splint or warm game while still tapping keys (seen on the hurt-leg hedgehog and the chilled puffin). | Expected: the animal stays in the basket. Actual: an E press just after the panel closes is "Put down": the animal was on the ground again in 2 of 7 runs played by hammering keys. A half-second pause on E after first aid would do. `field_aid.gd finish_for` / `player.gd _on_interact_pressed` | Sometimes | none
B9 | Minor (P3) | Mending | Mend the beach on Puffin Isle (4 pieces, 57 s). | Expected: a reward in step with rescues. Actual: "Reputation +3" (a full rescue gives +1), which also unlocks the carry crate's reputation at once. One piece, the splintered plank, lies on top of the boulder at (17.5, 3.85, 21.4), 2.3 m above the sand, and the patch reads as a few small props round a rock. `restore_db.gd`, `restoration.gd` | Always | round3_fable_16_wreckage_plank_on_boulder.png
B10 | Minor (P3) | HUD prompt | Have a thing in focus when it is removed (seen when a focused animal was freed). | Expected: nothing. Actual: "SCRIPT ERROR: Left operand of 'is' is a previously freed instance" at `hud_prompt.gd:113 _anchor_point` | Once | none
B11 | Minor (P3) | Hammock | Press E on the hammock at 07:01. | Expected: sleeping is for the evening, or asks first. Actual: "Sleep until morning" works at any hour, so feed, sleep, feed, sleep releases the first patient in about two minutes and nothing in a day needs you awake. `station.gd interact` (kind sleep) | Always | none
B12 | Minor (P3) | Co-op test | `tests/run_net_test.sh 3` | Expected: 0 failures. Actual: 1 of 269: "[host] client's movement shows up here (off by 2.00 m)". Probably timing with three clients on one machine. | Once (one run) | none
B13 | Minor (P3, tools) | `tests/screenshot_injuries.gd` under xvfb | Run it as its header says. | Expected: 15 pictures. Actual: Godot dies with signal 11 at line 141 (`ui.simulate(0.8)` on a panel that already finished and freed itself during `shot()`), after two pictures, twice out of two runs. | Always here | none
B14 | Cosmetic (P3) | Helm map | E at the helm, M. | Expected: a clear chart. Actual: the helm panel still covers the bottom of the chart (Saltmere's label and the zoom hint), as in round 2. | Always | round3_fable_10_chart_under_helm_panel.png
B15 | Cosmetic (P3) | Spotting a hurt animal | Spot an oiled, tangled or stuck animal. | Expected: words that fit. Actual: always "That puffin is limping!". | Always | round3_fable_06_field_towel_first_press_miss.png
B16 | Cosmetic (P3) | Opening | Arrive at the puffin with Wren. | Expected: goal line and Wren agree. Actual: in 2 of 3 runs the goal still read "Something is hurt somewhere on Puffin Isle. Look and listen." while Wren said "Shh. There. See it?"; it changed up to 18 s later. | Sometimes | none
B17 | Cosmetic (P3) | Nights | Read "Heavy cloud tonight... Bring your lantern." | Expected: a key hint the first night. Actual: no hint for L anywhere in play. | Always | round3_fable_13_night_lantern.png
B18 | Cosmetic (P3) | Field first aid, third person | Start any first aid. | Expected: the animal in view (the panel was moved right for that). Actual: the camera sits behind the player, who hides the animal; the panel shows a circle and a stick. | Always | round3_fable_05_field_splint_panel.png
B19 | Cosmetic (P3) | Pen care | Pour a bucket, then try to put it back. With a broom, press E 1.3 m from a dropping. | Expected: a place for the bucket; the broom sweeps. Actual: the pump only offers "Fill the bucket", so the empty bucket ends up on the deck; the broom prompt was "Put down broom" (once, low confidence). | Always / once | none

Checked and fine this round: Wren (no stuck, no floating, no teleport seen, waits at 12 m and calls "Over here! It's not far.", crouches at the puffin, hurries when you are behind her; the ship's Wren hidden the whole time and back after the goodbye: never two Wrens). Carried animals (upright in the basket, seen from behind and from the front while walking, `_07`, `_08`; no slip-outs on the walk back). Deck during autopilot. Focus outline (a thin brass line on the animal, `_04`; none on people according to `interact_fx.gd`, which I read but did not get a finished picture of). Round 2's B1 (wedged at the basin, 3 pours) and B17 (black nights) did not come back; round 2's B3 (food before patient) was not re-tested.

## Top 5 fixes, most important first
1. Make the first-aid games honest (B1, B2). Give the flinch a half-second tell (a shiver, a sound) before it counts, let the first key press only start the clock, and make hammering keys score worse than playing. These ten seconds are the game's new signature moment and right now the best strategy is to hold E and look away.
2. Put the animal in the mini-game. A 15 to 25 year old buyer will screenshot a puffin being wrapped in a towel, not a tan circle on a brown box. Move the camera to the animal for the ten seconds and draw only the gauge as UI, in the paper style of the rest of the HUD.
3. Give the notebook back its puzzle (B4). Notes should need you to stop and watch (stand still or crouch, 6 to 8 s, the animal in view), naps should not count as bedtime, and none should arrive while Wren is leading. Then her last line, "Watch its wild kin", sends you to do something that is still there to do.
4. Let Wren take one more minute for the treatment table (B5), and slow the achievement rain to one card in the opening (B7). The table is the best hands-on moment aboard and new players walk past it.
5. Make a day worth staying awake for (B11) and fix reach by height (B3): sleep only from dusk (or ask "sleep through the day?"), and give each day one small thing that happens at a set hour (the check-up, a wish from its nature, the evening call of its wild group).

## Three things to keep exactly as they are
1. The guided opening's shape and length: about two and a half minutes, no blocking dialogue, she waits when you dawdle and hurries when you keep up, and every beat follows what you actually did.
2. The injury you can see on the animal (the line loops round the puffin) and the animal sitting in its basket afterwards.
3. Walking the deck while the ship flies, and the moonlit night with the lantern's warm circle.

## Ideas (optional, at most five, original only: no copying of existing games)
1. Wren hums or mutters the hint when you do the first aid well or badly ("easy... wait for it to settle"), so the tell for the flinch is a voice, not a colour.
2. The helper in co-op gets a gauge too: keep your hands still (do not touch the mouse) while the animal's heartbeat shows on your screen only; you call out when it is calm.
3. A nap, a squabble or a game seen in the wild goes in the notebook as a small sketch of that one animal's nature, separate from the species' needs, so naps are a find and not a spoiler.
4. Wreckage you haul to the salvage crate shows up as raw material at Nell's bench the next morning, with a line about what she made of the barrel.
5. On a cloudy night the lantern draws moths to the deck; a patient of the night family watches them, and that is its "company" for the day.

## Summary line
round=3, tester=fable-5.2, S1=8, S2=7, S3=6, S4=8, S5=not played, S6=7, S7=6, S8=7, S9=7, S10=7, pay=yes, price=8, goals_done=12/22, blockers=0
