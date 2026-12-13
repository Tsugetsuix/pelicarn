# Pelicarn playtest report

Round: 2
Tester (model or person): Fable 5.2 (Claude, AI model)
Date: 2026-12-13
Build tested (commit or folder date): commit ea45a1a (main + UI overhaul + co-op fixes), "Early access build 0.6", copy at `/tmp/pt-build`
Machine: cloud VM, Linux, 4 cores, no GPU (software OpenGL through xvfb), no sound device
How tested: partly played (the real game driven through its own input actions, keys and mouse clicks by live driver scripts; screenshots looked at by me; no real hands)
Minutes played: about 90 minutes of simulated play. Solo: one new game played live for about 50 minutes (5 in-game days), two shorter sessions (20 minutes) for menus, saves and the break test. Co-op: 24 minutes with one host and three clients as four separate game processes.
Average frame rate: not measurable (software renderer, a few frames a second while drawing; says nothing about a real PC)

Notes on method. Every session started at the title screen. Movement, camera, E, crouch, treats, jumping, menus and pickers went through real input. Three things were done by code and are marked where they matter: (1) teleports to free the player from the stuck bug and to set up start positions in the collision test, (2) reading game state to compare the four co-op machines, (3) the driver "sees" by listing animals and props near the camera, which stands in for my eyes between screenshots. Code was read only afterwards, to explain what I saw. Feel, fun and visual scores are estimates. Sound could not be heard. Co-op players were four scripted instances of me, not four people. The game's own tests were also run: `run_net_test.sh 3` (host + 3 clients) 183 passes, 0 failures; `smoke_full_rescue`, `smoke_creatures`, `smoke_player_feel` 0 failures.

Screenshots are in this folder, `round2_fable_01` to `round2_fable_25`.

## Goals
G1: Done, minute 1. Title is clear (`round2_fable_01_title.png`). In the world the only words are "Something is hurt somewhere on Puffin Isle. Look and listen.", four key caps and one line from Wren (`round2_fable_02_first_view.png`). I knew what the game was and had eiders at my feet within 20 seconds.
G2: Done, minute 32 (first release). There is no tutorial any more, only a goal line that fades and one-line hints. Never needed outside help.
G3: Done, minute 3. Walked through a group of healthy puffins, saw "That puffin is limping!", ran at it, it fled, the goal line then said to crouch, crouched, scooped it (`round2_fable_04_crouch_catch_prompt.png`). The hint coming after the failure is exactly right.
G4: Done, minute 5. Wren registers it in 5 lines; the pen is at the back of the deck.
G5: Done. Bathing note written by itself when I ran past the wild puffins (minute 3); bedtime by standing near sleeping puffins at 22:00 (minute 14); shelter from a sparkle sign (minute 15).
G6: Done, minute 16. Food from the crate to the bowl, seawater from pump to basin, burrow kit to the nook spot, one click on the lamp. I gave berries first on purpose: the puffin "sniffs and only nibbles", and I could put it right the same day.
G7: Done, minute 32, in-game day 3 (two nights). Round 1 needed seven nights.
G8: Done, minute 41. 1 driftwood + 2 rope + 2 release gift = 5 supplies; built the second enclosure, which appeared on deck at once.
G9: Done, minute 22. Flew by hand to Gullrock Skerries in 26 seconds and docked with E.
G10: Not done. After the first release I had reputation 1. Every other hurt animal I could reach (eider and otter on Gullrock, fox cub and gull on Saltmere) needs the carry crate, which needs reputation 2. The only patient I could carry was another puffin, which appeared on day 4. See B2.
G11: Done. 16 props of 14 kinds walked into: all solid (the campfire can be walked over). Could not jump over the deck rail. Swimming 52 m out gives "Splash! The crew fishes you out with a big net and plonks you back on deck." (round 1's endless sea is fixed). But I got stuck three times in 90 minutes without trying to: see B1.
G12: Done. Main volume 80 to 77, "Save and quit to title", closed the game, started again: 77% still set, "Continue · day 1" loaded the right time and place.
G13: Done. On Gullrock there was about 5 minutes of new things (details under S2), then nothing new.
G14: Done. Crouching works on the puffin. A treat made the hurt otter eat and go "Calm and full", and healthy animals eat treats too, but the otter then says it needs the carry crate.
G15: Done, minute 2. Stood and watched the eiders for 20 seconds: "FIELD NOTE · SHELTER, Eider" (`round2_fable_03_field_note_by_watching.png`). Also gannet and otter notes on Gullrock.
G16: Not done (2 of 3). Bandage and thorns played; the medicine game never came up with one patient species.
G17: Done, minute 16 (`round2_fable_09_basin_filled_need_bubble.png`).
G18: Not done. Found nothing about trust or following in play; the code has no such feature.
G19: Done. Flew by hand (`round2_fable_15_flying_by_hand.png`), glided off the ramp with the umbrella (`round2_fable_19_umbrella_glider.png`), slid down the winch line and rode it back up.
G20: Done, with scripted players. Hosted from "Play together", three clients joined through the same menu; 24 minutes, four players for the first 9 minutes, three after one client was dropped (B6).
G21: Done, in-game day 5. Host caught, registered and bandaged; one client fed, one did water and nook, one flew the ship; a client carried the puffin home and released it (`round2_fable_25_coop_client_carries_puffin.png`). All machines agreed on pen settings, the patient's place and recovery, clock, supplies and reputation every time I compared them. Out of step: see B3, B8, B9.
G22: Not done. Nothing on the ship can be customised and there is no photo. You can choose your own hat and colours in "Play together" (`round2_fable_23_play_together_look.png`), which only shows online.

## Scores (1 to 10, or "not played")
S1 Clarity: 7, the quiet HUD is a big step up: one goal line, prompts over the thing, hints that come after a failure. It loses points for hints that stick for a whole day and say the wrong thing ("E set it free anywhere on its island" at 44% recovery, "E catch it gently" while gliding), a goal that sends you to an animal you cannot carry, and mini-games whose 15-second timer runs while you read the rules.
S2 Fun per minute: 6 (estimate), up from 3. The first 30 minutes had something for the hands almost all the time: sneaking, watching, carrying food and water, flying, gliding. In a 5-minute wander on Gullrock I got 5 new species, 6 field notes from watching, fed two hurt animals and a seal with treats. It drops because the care pickers are lists of words, the mini-games are thin, and after the first release the next step is the first step again.
S3 Feel and controls: 5 (estimate, no real hands), walking, step-up, swimming, the glider and the helm all responded well, and the ship is a joy to steer. Getting wedged three times, the camera ending up inside the player's head by the mast (`round2_fable_20_camera_inside_head.png`) and E putting the bucket or broom down when you are a step too far from the target keep it at 5.
S4 Visuals: 7 (estimate, software renderer), islands now have hills, paths, stacks and a lighthouse, the ship interior is lovely, flying over the sea with an island ahead and a salvage balloon drifting by looks like a game I would buy (`round2_fable_15_flying_by_hand.png`, `round2_fable_17_gullrock_sunset_seal.png`). Weak spots: animals are tiny on screen, the pen is a big bare floor, night is close to black, the mini-games and pickers are plain panels.
S5 Sound and music: not played (no sound device in the VM)
S6 Creatures: 6, up from 4. Groups of healthy animals forage, bathe, nest, sleep at night, notice you, flee and eat treats; the patient shows what it wants with a picture bubble and says "yay!" when you get it right. Still small and hard to tell apart at a distance, all of them asleep at once at night, and the release is a line of text (`round2_fable_18_release_anticlimax.png`).
S7 Progression and pull: 5, the notebook pulled me: 8 of 56 species after two islands, each with four slots to fill. The pull breaks right after the first release: goal and morning card point at animals I cannot carry and an island I cannot reach, and the only way forward is a second puffin.
S8 Stability: 5, no crash, saves and settings held, the game's own tests pass. But I was stuck unable to move three times in 90 minutes (the pause menu's "I'm stuck" button saved each one), and one co-op client was dropped.
S9 Co-op: 6 (scripted players, so an estimate), four players stayed in step on everything I compared, a client can fly the ship while the others walk the deck, the sleep rule ("Waiting for the crew: 2 of 4 asleep") is clear, chat and emotes work. It is the same game with more hands, which suits the care jobs. Marked down for the food-before-patient trap (B3), the dropped client, and name tags that overlap.
S10 Overall: 6, up from 4. It is now a game: islands worth walking, a ship worth flying, care you do with your hands. It needs the stuck bug gone and a second hour that is not the first hour again.

## Buyer answers
Would pay today: yes
Fair price today (USD): 6
Price it could reach (USD): 12 to 14
Recommend, in one sentence: A sweet airship game where you learn about animals by actually watching them, great for an evening or two with a friend right now, wait a few patches if you want more than that.
Best moment: Casting off by hand for the first time, turning the ship round and seeing Gullrock ahead with a salvage balloon drifting past, then landing and getting three field notes in a minute just by crouching near gannets and otters.
Wanted to quit when: Standing frozen next to the basin with a bucket in my hands, no key doing anything, and no word from the game about why. Second: reading "A hurt eider is on Gullrock Skerries. Fly there from the helm" when I already knew I could not pick it up.

## Bugs
B1 | Major (a Blocker for anyone who does not find the pause-menu button) | Ship pen, beach, foot of the ramp | Three cases in 90 minutes. (a) Solo: fill a bucket with seawater, walk up to pen A's basin from the bow side, press E to pour. Stuck at (-2.90, 8.0, 111.88); repeated in a second game at (-3.93, 8.0, 111.88) on the 3rd of 5 tries. (b) Solo: on Puffin Isle sprint into the driftwood log at (-14.6, 1.5, 35.6) from the south-west; stuck at (-14.19, 1.5, 36.58), 2 of 2 from that side. (c) Co-op client: after gliding into the sea, swim ashore and walk towards the ramp from the west; ended up under the low end of the ramp at (-1.46, 1.5, 44.2) with head and shoulders through the planks. | Expected: you slide along or stop. Actual: no key moves you (walk, sprint, jump, crouch); the body sits 1 mm above the floor and the upward speed is stuck at 2.25. Lasted 4 minutes until I gave up. Pause > "I'm stuck: back to the ship" works every time. | Sometimes at (a), always at the spot in (b), once at (c) | round2_fable_21_stuck_at_basin.png, round2_fable_22_stuck_under_ramp.png
B2 | Major (design) | After the first release | 1. New game, rescue and release the puffin (reputation 1). 2. Read the goal line and the morning card. | Expected: a next patient I can take. Actual: goal says "A hurt eider is on Gullrock Skerries. Fly there from the helm", the eider says "too big for a basket. Needs the carry crate", the crate needs reputation 2, and reputation only comes from releases. All four reachable patients were medium-sized; the only one I could carry was a new puffin on day 4. The morning card also says "Word from Bramble Isle: an animal there seems to be hurt" every day, and Bramble Isle cannot be reached. | Always in my game | none
B3 | Major in co-op, Minor solo | Pen, any day | 1. Put the right food in the bowl of an empty pen ("Sand eels is in the bowl, ready for a patient."). 2. Put the patient in that pen. 3. Sleep. | Expected: it eats. Actual: goal line says "Feed the puffin" with food in the bowl, next morning "The puffin went hungry yesterday", recovery 0% for the day. A teammate preparing the pen while another catches the animal is the natural way to split the work. | Always | none
B4 | Minor | HUD hint line, solo and co-op | Play day 2 with a patient at 44%. Or: get the catch hint once, then go aboard, glide or swim. | Expected: a hint goes away when it no longer applies. Actual: "E set it free anywhere on its island" stayed all of day 2 to day 4 while the puffin was not ready; "E catch it gently" stayed for hours aboard, in the air and in the sea. | Always | round2_fable_12_day2_pen_stale_hint.png, round2_fable_19_umbrella_glider.png
B5 | Minor | Treatment table | Lay a patient on the table and read the two lines of rules. | Expected: the timer starts on the first input. Actual: about 15 seconds run from the moment the panel opens; my first bandage game ended before I pressed anything. The other way round, pressing W D S A in a circle as fast as possible finishes 17 wraps in 2 seconds for "Perfect work! +25%". | Always | round2_fable_06_bandage_minigame.png
B6 | Minor (may be the VM) | Co-op | Host + 3 clients on one machine. | Expected: stay connected. Actual: one client was dropped after 9 minutes while its game hitched for a few seconds; its screen said "The host left" although the host was still running, and it carried on alone in a copy of the world with no offer to rejoin. With the developer start `-- --host` all three clients dropped within a minute. | Once each | none
B7 | Minor | Start with `-- --host` and no save | Run the game with `-- --host`. | Expected: a running world. Actual: the clock stays at 08:00 for ever. Hosting from the menu is fine. | Always | none
B8 | Minor | Co-op, morning card | Sleep with a patient aboard, compare screens. | Expected: same card. Actual: clients list "The puffin is nearly well (55%)" and no Gullrock line; the host lists the Gullrock line and no patient line. On day 2 one client read "recovering (0%)" and another "went hungry yesterday". | Always | none
B9 | Minor | Co-op client | As a client, release a healed animal. | Expected: prompt goes, a "free!" message. Actual: 4 seconds later the client still shows "E Release the puffin" with empty hands and no message; host and other client got the reward at once. | Once | none
B10 | Minor | Sparkle signs on Gullrock | Press E on the "Look closely" sparkles. | Expected: a note or "nothing to see now". Actual: about half of 20 gave no response at all. | Often | none
B11 | Minor | After loading a save | Spot the hurt puffin, save and quit, continue. | Expected: still "Catch the hurt puffin". Actual: back to "Something is hurt somewhere on Puffin Isle" and the WASD hint returns. | Once | none
B12 | Cosmetic | Deck, near the mast | Use "I'm stuck", or stand with your back to the mast. | Expected: camera behind the player. Actual: the player's face fills the screen. | Once | round2_fable_20_camera_inside_head.png
B13 | Cosmetic | Anywhere | Hold C. | Expected: a visible crouch. Actual: in four screenshots taken while crouching the character stands upright. | Always in my shots | round2_fable_04_crouch_catch_prompt.png
B14 | Cosmetic | Helm map | Press M at the helm. | Expected: a clear chart. Actual: the helm panel covers the bottom of the chart, sea names sit under island labels, and all 13 islands are named from the first minute. | Always | round2_fable_16_chart_under_helm_hud.png
B15 | Cosmetic | Winch line at anchor | Slide down the winch line while docked. | Expected: land on the island. Actual: you are lowered into the sea beside the hull and swim 60 m. | Always at Puffin Isle | round2_fable_11_winch_line_night_dark.png
B16 | Cosmetic | Co-op | Stand together. | Expected: readable names. Actual: name tags overlap into one word, the coloured ring sits round the waist like a hoop, and join messages say "Player 2" where the name tag says "Keeper". | Always | round2_fable_24_coop_pen_three_players.png
B17 | Cosmetic | Night | Be outside at 21:00 or later. | Expected: dark but readable. Actual: sea and player are near black in this renderer, and every animal on the island is asleep at once. | Always | round2_fable_11_winch_line_night_dark.png

## Top 5 fixes, most important first
1. Stop the player getting wedged (B1). Three times in 90 minutes, twice in places every player goes (the basin and the ramp). Until it is fixed, show "Stuck? Pause > I'm stuck" by itself after a few seconds of walking with no movement.
2. Give the second hour its own shape (B2). After the first release, make sure a small, new species is within reach, or let the first release pay for the carry crate. Never point the goal line or the morning card at an animal the player cannot carry or an island they cannot reach.
3. Make the pickers and mini-games as hands-on as the rest of care. The pantry is 17 word buttons with the answer printed above them; the treatment games are a panel over a view of the bookshelves with the patient out of sight. Show the foods as things in the crate and the animal on the table.
4. Let food that is already in the bowl count when the patient arrives (B3), and clear hints when they stop being true (B4).
5. Make the animals bigger on screen and the ending of a rescue visible: a patient you can see from across the deck, and a release where the bird runs or flies to its group.

## Three things to keep exactly as they are
1. Notes that write themselves when you stand still and watch, and the hint that only tells you to crouch after the animal has run from you once.
2. Flying the ship by hand: the telegraph throttle, the chase camera, docking with one key, salvage balloons and wind on the way.
3. The quiet HUD: one fading goal line, prompts on the thing itself, the patient's picture bubble and its "yay!" the second you get a need right.

## Ideas (optional, at most five, original only: no copying of existing games)
1. A spyglass on the crow's nest that fills "seen" slots from the deck, so flying past an island is also a way to scout it.
2. Let a healed animal walk out of the pen and down the ramp behind you on release day; the walk home is the reward.
3. Night shift: half the island's animals wake at dusk, with a lantern you carry that scares some and draws others.
4. In co-op, a second pair of hands at the treatment table gets its own small job (hold still, pass the bandage) instead of only making the first player's game easier.
5. Things you bring back go on the ship: a feather on the rail for each species helped home, placed by hand.

## Summary line
round=2, tester=fable-5.2, S1=7, S2=6, S3=5, S4=7, S5=not played, S6=6, S7=5, S8=5, S9=6, S10=6, pay=yes, price=6, goals_done=18/22, blockers=0
