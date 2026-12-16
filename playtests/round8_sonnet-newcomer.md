# Pelicarn playtest report

Round: 8
Tester (model or person): sonnet-newcomer (Claude Sonnet 5.5, agent, "tester A")
Date: 2026-12-16
Build tested (commit or folder date): main, commit 838ec53 (copy in /home/user/tester_a)
Machine: cloud VM, 4 cores, no GPU (llvmpipe OpenGL fallback), no sound
How tested: partly played. A throwaway driver script sent REAL key and mouse events (WASD, Shift, C, V, E, F, mouse look, mouse clicks on menu buttons) and took screenshots. Title screen > New game > slot 1 > guided opening with Wren > first aid > carry > treatment table > pen > food > water were all played through the real UI. SHORTCUTS I USED (so feel/clarity scores are partly guesses): (1) the driver sets `Tutorial.guide_enabled = true` (it is false in `--script` runs; a real player has it true); (2) one `interact()` call on the puffin to pick it up (see B3); (3) `interact()` calls on the feeding bowl, the basin, the pump and, once, the food crate to avoid fighting my own clumsy third-person steering in the pen; (4) `GameClock.advance_hours()` to skip 4 days (instead of the hammock). A "follow Wren" steering helper (real WASD key presses) was used for part of the walk. I did NOT read the README, CLAUDE.md walkthrough or plan files before Part 1 (the task prompt happened to inject the project notes into my context; I did not use them to play the first minutes, but I did glance at `enclosure.tscn` node names to find the bowl).
Minutes played: about 25 game-minutes of actual rescue play (08:10 to 14:32 game time on day 1) plus skipped days 2-5. About 2.5 hours wall time.
Average frame rate: roughly 1-3 fps in the VM; not judged.
Game time vs real time (e.g. "1 game second = 8 real seconds"): game clock ran about 1 game hour per 8-12 real minutes of driver time; line durations in game time were mostly unobservable. Subtitles stayed up long enough to be photographed 5 s apart.

## Part 1: first impressions (written at minute 5, not edited later)
F1 What it is and who for: A cozy, good-looking "rescue hurt animals and nurse them on your flying pelican ship" game, aimed at Animal Crossing / Wylde Flowers / Spiritfarer-type players. The title screen and first island sell that very well.
F2 Noticed first: Wren (a purple-coated woman) beside me, the big bright island and the huge "Puffin Isle" title card in the middle of the screen. Yes, Wren and the title were what I was meant to see. In one run where Wren was missing (my driver, see above) the first frame was far busier: island title, goal text, key hints, three status chips, a "NEW SPECIES Common eider" stamp and a few "!" marks over wild eiders.
F3 Clutter (item: keep / tone down / remove): (with Wren) island title card: keep (it fades); goal line top left: keep; key-hint row "WASD walk / Mouse look / Space jump / Shift run": keep, it vanished by minute 2; Wren subtitle: keep; the coloured paper/cube bits lying all over the meadow (treat cubes and pink/yellow/white flat tiles): remove or tone way down, they look like litter and I could not tell what they were; ~10 identical decorative puffins around the hurt one: tone down (see B1); first-person-style big character body in the centre of the screen: fine; objective diamond: keep but make it brighter over the patient. Without Wren: the free "NEW SPECIES" stamp and "!" over wild eiders: remove (given away).
F4 Given away before earned (item, minute): (a) with Wren: nothing I noticed in minutes 0-5, discovery seems properly held. (b) Without Wren (my driver's first attempt): "NEW SPECIES: Common eider 1 of 56" at minute 0 from just standing on the beach. (c) Later: the puffin's favourite food shown as "Known favourite of the puffin" in the pantry picker (min 28 of game time, I think fair for a first rescue), and the notebook note "Bathes in seawater" after I guessed the basin right.
F5 People who talk: Wren faces me when she speaks and the lines stayed up long enough to read (each ~3-4 s, photographed fine). But she often ends up directly BEHIND or beside my character so the line is spoken at the back of my head, and twice her body filled the screen (see `wren_blocks_screen`). She waits at "Keep close, I'll wait" when I out-walk her, good. Bad: her line at the end of first aid said "Up the beak ramp. I'll show you the pens." while the puffin was not in my hands yet (see B2).
F6 Walked through solid things: nothing. I walked into the potted plants and pen fence and was stopped each time.
F7 Would a buyer still play at minute 5: Yes. The first 5 minutes look lovely and the pace is calm, but a buyer would be mildly confused about which puffin is the hurt one.
Later notes (optional): Score of S11 is for the look and calm; the confusion in the middle of the rescue (B1, B2) would cost a few buyers.

## Part 2: first 10 minutes
0-1: New game > slot > a loading screen > the foot of the beak ramp, Wren beside me waving, "Walk with me." First thing done with my hands: held W at about second 20 (real wait was loading).
1-3: Goal line "Walk with Wren. She heard something hurt." Wren told me. She stopped and waited ("Keep close, I'll wait.") each time I ran ahead; the first time I did not notice she had stopped because she was off screen behind me. The off-screen arrow at the screen edge helped.
3-5: "Shh. There. See it?" and the goal line flipped to "A puffin with a hurt wing" with a hint "F toss a treat". I tossed a treat (F) and the puffin ate. That felt like play. The first-aid close-up camera (kneeling beside the puffin, "Fold and splint") is the best moment of the opening.
5-10: Pulled forward by "carry it aboard", then the treatment table and the pen. I never lost the goal but I did lose the puffin (B2).
T1 Messages shown / read: roughly 25 distinct lines in the first 10 game minutes (goal-line changes x6, Wren lines x9, toasts x5, key-hint lines x3, island title, minigame instruction strips x2). I read about 80% because they sat in different places (top-left, bottom centre, over the prompt).
T2 Longest walk/wait/read stretch (min): about 2 minutes of walking from the ramp to the puffin (walking at normal speed is slow, Wren waits for me), and about 1.5 minutes carrying back.
T3 Guided start: Yes, guided. I could not have found the puffin on my own: it looks like ten other puffins (B1). Wren did not get in the way except by standing in the camera (B4). The guide never blocked input.
T4 One change for the first 10 minutes: make the hurt puffin visibly different from the ambient ones (a bandage/ruffled-wing pose, a warm highlight ring from far away, or hide the ambient puffins until after the rescue) and always pick the animal up when first aid ends.

## Part 3: what would make you quit
Q1 Most wanted to stop (minute, why): Around game minute 25 (09:25-11:00): after the splint, Wren said "Up the beak ramp", I walked 40 m to the ship with an EMPTY basket (the puffin was not picked up), Wren stayed by the puffin, and the goal line gave no hint that I had left it behind. I walked back and the puffin had wandered 8 m away and then would not respond to E (no prompt, B3). That is a refund moment for a casual buyer.
Q2 Refund reason after 30 minutes: "Beautiful but fiddly: I could not tell which puffin was hurt and the game let me carry nothing to the ship."
Q3 What pulls you on, or what is missing: What pulls me: the look of the ship and deck, the close-up first aid and the table mini-game, the cosy morning note (3 lines, nicely written). What is missing: feedback on whether the puffin is happy (I never saw a score), a clear water hint (the pump lists 8 water types and the puffin's need is "not known yet", so it is guessing), and anything to do on the ship while a patient mends other than waiting.

## Goals
G1: Done, minute 1 (title screen to Wren greeting, clear within 2 minutes)
G2: Done with help (I had to look at node positions to find the hurt puffin and the bowl; the first aid, table, pen steps themselves were guided)
G3: Done with help, minute ~25 game time (B1/B2/B3: used an interact() call to pick it up)
G4: Done, minute ~30 (registered when aboard, placed in pen A)
G5: Done with help (archive "entries": food and bath found; the basin need arrived as a notebook note after I guessed seawater)
G6: Done with help, minute ~32 (food through the real pantry picker UI, bowl and basin via interact() shortcuts)
G7: Not done (not reached in 20 min): I skipped 4 days and the puffin went hungry, recovery stalled at 6.0
G8: Not done (not reached in 20 min)
G9: Not done (not reached in 20 min)
G10: Not done (not reached in 20 min)
G11: Not done (not reached in 20 min) (but I did hit invisible stops, see B5)
G12: Not done (not reached in 20 min)
G13: Not done (not reached in 20 min)
G14: Done, minute ~14 game time (F tossed a treat, the puffin ate, state EAT)
G15: Not done (not reached in 20 min)
G16: Done for one game (the wing wrap at the table, 16 wraps, real keys); the others Not done
G17: Done with help (carry food from crate, pump picker clicked; bowl/basin via shortcuts)
G18: Not done (not reached in 20 min)
G19: Not done (not reached in 20 min)
G20: Not done (not reached in 20 min)
G21: Not done (not reached in 20 min)
G22: Not done (not reached in 20 min)

New things asked to look at: gathering/forage on Puffin Isle: Not done (not reached in 20 min); basket stand by the head room door: Not done; deck dressing: seen, see S4; paint locker/photo: Not done.

## Scores (1 to 10, or "not played")
S1 Clarity: 5. The goal line and Wren are clear until the first aid ends; then the hurt-puffin identification, the pick-up step and the unknown water need break it (B1, B2).
S2 Fun per minute: 6. Treat toss, close-up splint and the table game are fun; the walk out and back is slow.
S3 Feel and controls: 4 (motion: see video review). Third-person camera collapses into my face in pens and when walking toward it (B4); W/A stalled several times with "No room here" (B5); E needs very precise aim and gave no prompt on the puffin at 2 m (B3).
S4 Visuals: 8. The island, cliffs, ship, deck dressing and the head room are gorgeous and coherent; ambient puffins and litter-like tiles hurt readability.
S4b Readability: 5. Cluttered meadow bits, ten identical puffins, text stacked in four places (goal, hint, toast x2, subtitle).
S5 Sound and music: not played (no sound in the VM).
S6 Creatures: 6. The puffin close-up looks good and it ate the treat; not enough time to judge personalities.
S7 Progression and pull: 6. The morning note ("heavy cloud tonight", "word from Gullrock Skerries") promises more; I did not see the pull of a release.
S8 Stability: 7. No crashes. Camera and movement stalls are bugs; no errors seen in the log.
S9 Co-op: not played.
S10 Overall: 6. A strong cozy front end with a rescue loop that is hard to follow once Wren stops hand-holding.
S11 First impression: 8. The title screen, the ramp scene and the first meadow are very appealing.

## Buyer answers
Would pay today: yes (cautiously)
Fair price today (USD): 10
Price it could reach (USD): 18
Recommend, in one sentence: "It's a really pretty cozy animal-rescue airship game with a lovely first-aid scene, but at the moment you will spend a while wondering which puffin you're supposed to help."
Best moment: the kneeling first-aid close-up on the hurt puffin (`first_aid_closeup`) and the wide shot of the ship deck full of flower boxes.
Wanted to quit when: carrying an empty basket to the ship while Wren stood by the puffin (game minute ~25).

## Bugs
B1 | Major | Puffin Isle meadow, 08:30 | 1. New game, follow Wren to "Shh. There. See it?" 2. Look at the meadow | Expected: the hurt puffin is unmistakable. Actual: about ten ambient puffins sit and wander in the same meadow; the hurt one only gets an orange ring and a prompt when I am within ~3 m and aimed exactly at it; from my default camera it is often hidden behind my own character | Always | `hurt_puffin_behind_player`, `wren_hidden_behind_player`
B2 | Major | Puffin Isle, 09:25 | 1. Finish the splint 2. Toast says "Into the basket with the puffin, gently." and Wren says "Up the beak ramp. I'll show you the pens." 3. Walk to the ramp | Expected: the puffin goes into my basket (project notes say it does) or the goal says to pick it up. Actual: puffin stays on the ground, my hands are empty, goal line reads "A puffin with a hurt wing. Help it, then carry it aboard.", Wren stays by the puffin, I walked 40 m and found out later; the puffin then wandered off about 8 m and had to be chased | Once (not repeatable by me since I never tried a second time) | `wren_blocks_screen`
B3 | Major | Puffin Isle, 11:00 | 1. Crouch, creep to within 2 m of the aided puffin in its "rest" state 2. Press E | Expected: "E: Pick up puffin". Actual: no prompt and E did nothing (twice); only a direct interact() call picked it up | Twice | none
B4 | Major | Pen on deck, port rail, island meadow | 1. Walk S (toward the camera) or turn the camera round inside the pen 2. Look at the screen | Expected: camera keeps distance. Actual: camera jams in front of my face / chest so the screen is only a face, and E prompts do not work from there; I had to rotate the camera 180 degrees to get out | Often | `camera_in_face`
B5 | Minor | Island beach (17.7, 20.1), ship deck port side, inside pen A | 1. Carry the puffin basket 2. Hold W (once with Shift) | Expected: move. Actual: no movement and toast "No room here" for several seconds; releasing and pressing again freed me. Might be the carried basket touching a flower pot or bush | Sometimes (6 times) | none
B6 | Minor | Ship deck day 2 06:38 | 1. Skip the night 2. Look at the bottom of the screen | Expected: one text line. Actual: the notebook stamp text and Wren's subtitle print on top of each other | Once | `text_overlap`
B7 | Minor | Ship deck day 1 12:59 | Finish the table game | Expected: toast "patched up". Actual: a second toast "The puffin doesn't need treatment right now" appears on top, plus the goal, hint, subtitle (5 text items) | Once | `clutter_after_table`
B8 | Minor | Pump menu | Open the pump after the puffin is in the pen | The menu says "Puffin - not known yet" then lists 8 water kinds with no hint; the puffin's need is a blind guess in a first-rescue tutorial that otherwise hand-holds | Always | `pump_picker`
B9 | Minor | Day 5 | Let the puffin go hungry 2 days | Recovery stayed 6.0 and a new "A lookout spotted an injured puffin" repeated; I could not tell if the first puffin died, left or is still aboard (it was still at (2.5, 8, 112)) | Once | none
B10 | Cosmetic | Meadow | Look at the ground | Small flat pink/yellow/white rectangles and cubes (treat objects?) lie everywhere after one treat toss and do not disappear | Always | `hurt_puffin_behind_player`

## Top 5 fixes, most important first
1. Make the hurt puffin unmistakable: a distinct hurt pose or bandage, a gentle bright ring or sparkle visible from 15 m, a real world marker, and fewer identical ambient puffins in the Wren area.
2. End of first aid must put the puffin in the basket (or Wren must say "now pick it up", with a prompt) and Wren must wait or walk with the carrier; if the player leaves the puffin behind, the goal line should say so.
3. Fix the third-person camera so it never ends up in front of the player's face (pens, walking toward the camera, deck rails), and keep Wren and other people out of the camera line.
4. Fix the "No room here" movement stalls while carrying, and make E work on the puffin at 2 m without perfect aim (a soft "closest interactable" pick).
5. Reduce text pile-ups (goal, hint, toast, toast, subtitle, stamp) and give the first water choice a hint ("it dips its feet in the sea") so the first rescue never needs blind guessing.

## Three things to keep exactly as they are
1. The first-aid and treatment-table close-ups (kneeling camera, paper strip, simple key games that "can't fail").
2. The ship look: deck dressing (flower boxes, laundry, lanterns), the head room and the pen greenhouse; plus the title screen.
3. The three-line morning note and the pantry picker with the favourite food shown first.

## Ideas (optional, at most five, original only: no copying of existing games)
1. A "paw-print trail" that leads the eye from Wren to the hurt animal, fading as you get close.
2. When a patient is left behind, Wren calls "Don't forget the little one!" and walks back to it.
3. A tiny "tell" line from Wren when a water or lamp choice is wrong ("It keeps shaking its feet").
4. Let the player name the first puffin at registration; it makes the release feel special.
5. Let a held treat be thrown by an aim reticle so the player learns F lands where they look.

## Summary line
round=8, tester=sonnet-newcomer, S1=5, S2=6, S3=4, S4=8, S4b=5, S5=n/a, S6=6, S7=6, S8=7, S9=n/a, S10=6, S11=8, pay=yes, price=10, goals_done=6/22, blockers=0, given_away=3, messages_10min=25, quit_at=game minute 25

## Feelings in plain words
It's honestly gorgeous. The title screen, the island and that moment when you kneel next to the puffin to fold its wing made me smile, and the ship deck with all its flower boxes and washing lines looks like a place I would want to live. For the first five minutes I thought "ok, I'm in".

Then it fell over a bit for me. I couldn't tell which of the ten puffins was the hurt one, the camera kept sticking its face into mine, and after the splint I walked all the way to the ship holding nothing while the puffin stayed behind. I felt silly, not clever. The care part (feed, water, bed) is cute, but I was guessing at the water and I never got to the happy release, so I can't tell you if it lands. I'd tell a friend to wait for a couple more patches and then buy it.
