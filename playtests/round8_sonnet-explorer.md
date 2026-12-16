# Pelicarn playtest report

Round: 8
Tester (model or person): sonnet-explorer (Sonnet 5.5, "tester B, the explorer")
Date: 2026-12-16
Build tested (commit or folder date): commit 838ec53 (copy in /home/user/tester_b)
Machine: cloud VM, 4 cores, no GPU (llvmpipe OpenGL fallback), no sound
How tested: partly played. I drove the real game scene with scripts that send real key and action events (E, Space, W/A/S/D, C, P, Esc), then read screenshots. Not a human at a keyboard. Setups I made from scripts, so you can discount them: tutorial skipped with Tutorial.skip() (like F1) in every run; supplies 300 and reputation 6 and Fog lantern built through Progress for flying and workshop runs; teleports to every island and to spots on the deck (real input only for the last few metres, helm, E presses, fishing, glider); camera yaw set by script (no mouse). Rescue, treatment games, wildlife watching, second rescue, co-op and the real opening were NOT played. Feel, motion and fun scores are guesses.
Minutes played: about 25 minutes of in-game clock spread over 8 short runs (plus clock jumps by skip_to_hour); about 2 hours wall time.
Average frame rate: about 0.5 fps at 1280x720, a bit better at 960x540 (about 1-2 fps)
Game time vs real time: the clock runs real time (1 game hour = 50 real seconds, so about 0.8 s per game minute), but frames are 1-2 s apart. A dusk "puffin pass" or a toast can come and go between two of my frames. Physics catches up slowly (about 8 steps per frame).

## Part 1: first impressions (written at minute 5, not edited later)
Adapted: I skipped the tutorial and the first rescue (see How tested), so this is the first minutes of free play after the opening on Puffin Isle, not the first 5 minutes of a real new game. Scores for S11 are therefore low-confidence.
F1 What it is and who for: a cosy, bright animal-rescue game where you live on a pelican-shaped airship and hop between islands; for people who like Animal Crossing / A Short Hike style relaxed games, 15-25 and up.
F2 Noticed first: the island name card "Puffin Isle / Hearthwater Sea" in huge letters in the middle of the screen, then the ship with its ramp. The name card is fine at arrival, but it is the biggest thing in the frame and sits over the ship. The intended thing (the hurt animal / goal line at top left) is small and grey on sky; the goal line text ("Something is hurt somewhere on Puffin Isle. Look and listen.") is readable but easy to ignore.
F3 Clutter (item: keep / tone down / remove): island name card at arrival: keep, but shorter (it was still faintly visible, fading, while I was already under the glass pens, see deck_pens frame). Toast "Tutorial skipped..." (white box bottom centre): keep. Goal line top left: keep. Drifting white particles / sparkle squares on flight views (little white pentagons around the glider and over the sea): tone down. Wind and updraft streaks: fine in stills. Morning-note card (top right, 3 lines) stays up for minutes of game time and sits on top of the view at midday (see tide_low, bramble_forest frames): tone down, it should fade after about 10 s. Night: the player and NPCs read as near-black silhouettes (see night_cabins): tone down the darkness on characters. In general the HUD is calm: 1-3 items per frame. Good.
F4 Given away before earned (item, minute): (a) "New species discovered: Common eider (1 of 56)" stamp appeared within about 20 s of teleporting to Puffin Isle's clifftop with Wildlife switched off by my script; I did nothing to earn it (I stood still near the lookout rock; the eider is the "decorative" bird of the tide pool/lookout system, or came from the first wildlife spawn before I disabled it, not sure which); (b) achievement "First Page" at 18:55 day 1 after I only skipped the tutorial and stood at the rock; (c) "Mind Your Hat" achievement just for standing within range of the dusk puffin flypast, not looking up (I was looking out to sea); (d) "Through the Weather" popped while the autopilot flew to Bramble Isle, i.e. for being a passenger; (e) "Umbrella Weather" for one glide; (f) "Night Owl" secret at 14:00 (state from earlier runs of mine, not clean). Most of these are small and cheerful; (a) and (c) feel the most given away.
F5 People who talk: Nell's dialogue (glove return) is a bottom-centre panel with speaker name, faced me (she stood on the deck, I was close), two short lines, then moved on to a second dialogue (job) by itself in the same press chain (I pressed E six times quickly, which is my driver; a human would see the second speech start right after the first, which is fine). I did not test Wren's walking opening.
F6 Walked through solid things: nothing in the places I walked. One odd thing: in my night deck run the player ended up standing on top of a 1 m crate/box beside the Spare cabin wall and then on the cabin's side step (see night_cabins, livery frames). I teleported there so it is not proof, but the box invites climbing next to the rail.
F7 Would a buyer still play at minute 5: yes, if the first rescue is as good as the ship and islands look. The pelican ship, the white hull, the warm deck and the sea read as a real product, not a prototype. What I could not judge is the hands-on rescue.
Later notes (optional): see Feature by feature. After 2 hours of poking, the thing that most pulls me in is the ship itself and the small stories (Biscuit and the glove); what worries me is how many shops of numbers (workshop cards, reputation, supplies) sit between me and the animals.

## Part 2: first 10 minutes
Adapted: I did not play the real first 10 minutes. The lines below are what the first 10 game minutes of FREE PLAY after the opening looked like for me (tutorial skipped by script).
0-1: Spawned at the foot of the ramp on Puffin Isle at 10:00 with a green meadow, an orange path and a toast saying the tutorial was skipped. The island name card filled the middle. First thing with my hands: walk up the ramp by teleport, then in the first real-input second I took the helm (E).
1-3: Goal known from the top-left line ("Something is hurt somewhere on Puffin Isle. Look and listen."), but the line gave no direction (by design, "no marker"). The helm HUD told me everything I needed in one box: throttle, altitude, heading, key hints.
3-5: First "play" moment: casting off. Climb with Space, throttle up with W (three presses), the island dropping away and the ice-spire barrier on the left, chase camera behind the ship. This felt great even in stills.
5-10: Reason to continue: Bramble Isle 298 m away ("Bramble Isle: 298 m NE" line in the helm HUD), the glove story and the rainbow event. Nothing forced me.
T1 Messages shown / read: in the first 10 minutes of free play I counted about 8 toasts (tutorial skipped, built, welcome, casts off, sea-opened line, achievements x3). I read all of them. In one night (sleep) 7 toasts came in a row (see Bugs, B3).
T2 Longest walk/wait/read stretch (min): about 1 minute in game terms, the flight to Bramble (550 m at 24 m/s) is short and OK.
T3 Guided start: not tested (skipped). I can say the goal line alone is not enough to find the hurt puffin without Wren.
T4 One change for the first 10 minutes: shorten the island name card and let the morning/news card fade by itself, so the first screen shows the ship and the goal line instead of three overlapping big things.

## Part 3: what would make you quit
Q1 Most wanted to stop (minute, why): no real quit moment in 25 minutes. The nearest was the hammock sleep at 21:41: the screen jumped to "Day 2, 07:00" and then 6 grey toasts in a row ("A lookout spotted an injured pelican / crab / fox / tortoise / owl ...", and "Nell worked through the night") in the same second. That reads as a notification flood, not a cosy morning.
Q2 Refund reason after 30 minutes: "Pretty and calm, but it is mostly menus about supplies and reputation; I want to be with the animals more." I cannot back this up from my own play (no rescue played), so treat it as a risk rather than a finding.
Q3 What pulls you on, or what is missing: pulls: flying the ship by hand, the ship interior, little discoveries (Biscuit, dusk puffins, fishing). Missing for me: something to DO with the herbs / fish except pile numbers in a pantry (I did not see the pantry in the pen, only the counts), and a reason to go back to Gullrock's tide pool.

## Part 4: goals
G1: Not done (tutorial skipped, not a real new game)
G2: Not done (skipped by script)
G3: Not done (not reached in 20 min; Puffin Isle's goal line says something is hurt, I did not hunt it)
G4: Not done (not reached in 20 min)
G5: Not done (not reached in 20 min)
G6: Not done (not reached in 20 min)
G7: Not done (not reached in 20 min)
G8: Done, minute about 17 of free play (I ordered the steam boiler at the workbench by calling the order, not through the cards; Nell finished it overnight and the morning note said "Nell finished the steam boiler overnight". The workshop cards themselves I opened and read)
G9: Done with script help, minute about 5 (real helm input, E, Space, W; second island reached both by autopilot and by flying toward it)
G10: Not done (not reached in 20 min)
G11: Not done (partly: I swam, jumped off the cliff, glided into the sea; no rock/tree walk-through test)
G12: Not done (not reached in 20 min)
G13: Done (about 20 minutes of free wandering, fishing, flying, gliding)
G14: Not done (not reached in 20 min)
G15: Not done (not reached in 20 min)
G16: Not done (not reached in 20 min)
G17: Not done (not reached in 20 min)
G18: Not done (not reached in 20 min)
G19: Done, minute about 6 (helm, glider off Puffin Isle's north cliff; winch line and ladder not used)
G20: Not done (not played)
G21: Not done (not played)
G22: Done with help: paint locker opened with E, page of options read; photo mode toggled, but I did not see its frame and did not snap one
(Extra new content) bird hide: Not done (my script mended the beach but the hide node was not found at the path I used; not seen); Biscuit and the glove: Done, minute about 12; basket stand and passing a patient: not tested; Gullrock tide pool low and high: Done (viewed).

## Scores (1 to 10, or "not played")
S1 Clarity: 7, the helm HUD is exemplary (one box: throttle, altitude, heading, speed, key caps, a line for the nearest island and what docking needs). The goal line is clear but gives no direction. The workshop is a wall of text cards (10 cards, long paragraphs, a reputation lecture above them).
S2 Fun per minute: 6 (guess), flying, fishing and the glide each gave me something to do within seconds; anything with the animals I could not judge.
S3 Feel and controls: motion: see video review. Responsiveness I could check: every key did the intended thing the first time (E at helm, Space/W/A, glide on second jump press, E cast/reel). The glider needed a second press while falling and worked at frame 6 of the air time.
S4 Visuals: 8, the pelican ship (white feathered hull, balloon, brass trim, pennants) and Saltmere, Shell Cay and Redrock are charming and distinct. Puffin Isle at dusk is lovely. Weak: Bramble's and Gullrock's grass fields look flat and all the same bright green; Shell Cay's giant shell looks like a soft-serve swirl; the Gullrock tide pool reads as an inland puddle.
S4b Readability: 7, mostly calm, but the island name card and the morning card are large; the player and people at night are near-black; sparkle particles in the air in flight shots.
S5 Sound and music: not played (no sound in the VM)
S6 Creatures: not played enough (only puffins seen around the lookout rock: they sit on the rock and burrow mounds, their faces are good; I did not do any care)
S7 Progression and pull: 6, the workshop cards, overnight orders and sea barriers give a path; the ice-spire barrier on the way to the next sea looks great. I never saw a reason to gather herbs beyond a count.
S8 Stability: 8 in my runs (no crash in 8 runs); minor issues in Bugs.
S9 Co-op: not played
S10 Overall: 7, as a buyer of a ship-and-islands cosy game.
S11 First impression: 7 (low confidence, tutorial skipped)

## Buyer answers
Would pay today: yes (with the usual "if the rescue itself is good")
Fair price today (USD): 10
Price it could reach (USD): 15
Recommend, in one sentence: "You live on a flying pelican and fly it yourself, and the world is really pretty; give the rescue part a few hours."
Best moment: taking off from Puffin Isle by hand: the ship rises, the island drops and the ice spires of the next sea stand on the horizon (helm_hud, ship_side_flight frames). Second: Biscuit trotting off with the glove and sitting by the hammock with it, with the "E: Pull out the glove" prompt.
Wanted to quit when: never; closest was the hammock-sleep toast flood.

## Bugs
B1 | Minor | Puffin Isle clifftop, lookout rock, day 1 18:16 | 1. New game, skip tutorial. 2. Stand at Maren's lookout rock at dusk with Wildlife off. 3. Wait 20 s. | Expected: no species stamp until I look at or find an animal. Actual: "New species discovered: Common eider (1 of 56)" stamp (and the first-page achievement later) without any effort; may come from a wild spawn before my script disabled Wildlife, so treat as "check" | once | round8_sonnet-explorer_lookout_eider_stamp.png
B2 | Minor | Bramble Isle landing area, day 2 12:06 | 1. Stand just inland of the Bramble anchor (anchor + 3 m east, 12 m north) at ground height from a ray test. 2. Face the island centre. | Expected: a normal view. Actual: the camera is inside a huge pale green object (looks like the side of a rock or the balloon of a landmark); the player is not visible. I teleported there so I cannot say whether a walking player can reach this spot; worth checking that a landmark near the Bramble landing has no walkable top or camera hole | once | round8_sonnet-explorer_bramble_camera_inside_object.png
B3 | Minor | Ship, hammock, night 21:41 -> 07:00 | 1. Order a ship part from Nell. 2. Sleep in the hammock at 21:41. | Expected: one morning moment (a "Day 2" card and note). Actual: 7 toasts in about a second: "Nell worked through the night...", "A lookout spotted an injured pelican", "...crab", "...fox", "...tortoise", "...owl" (5 lookout toasts), then "You sleep in the hammock and wake up rested". That is a flood and the lookout lines have no place names, so they say nothing useful | repeatable (every night after the Crow's nest exists? I had it built by script, so only tested with it) | (no frame, text log)
B4 | Minor | Ship deck beside the Spare cabin, night | 1. Be on the deck at the cabin row. 2. Third-person camera: look at the cabins. | Expected: camera at normal distance. Actual: the camera pulls in until the player's back fills the whole screen (near-black), nothing else readable | repeatable on the cabin row | round8_sonnet-explorer_night_cabins_camera_close.png
B5 | Cosmetic | Gullrock Skerries, Seal Cove tide pool | View at low and high water. | Expected: a coastal cove that fills with the tide. Actual: an inland pool among grass, 3 eiders sit on it at high water, a sand bar is dry at low; reads as "a pond with a beach strip", not a tide; the tide is easy to miss | always | round8_sonnet-explorer_tide_low.png, ..._tide_high.png
B6 | Cosmetic | Puffin Isle, Maren's lookout, after dusk | Press jump twice off the north edge, glide; fly away from the cliff. | Expected: umbrella glide. Actual: works (gliding true for 54 frames), but there is no feedback telling me how long the glide can last; I fell into the sea from 20 m and swam out, a soft landing option would help | always | round8_sonnet-explorer_glider.png
B7 | Minor | Forage spots | Walk up to a bush or herb that is not ripe. | Expected: a prompt saying "empty, grows back in a while" so I know why E does nothing. Actual: no prompt at all (prompt text is empty for greens, comfrey, marigold, seaweed at 09:10 day 1) so 4 of 7 spots looked dead; I thought they were broken until I read the code | always | round8_sonnet-explorer_forage_bush.png (the ripe one)
B8 | Cosmetic | Workshop | Open Nell's workshop. | Actual: 10 cards, 8-line text block above them about reputation ("+1 for each animal you help home... +2 more when a whole island thrives") and cards in 3 columns; it reads like a wiki page, not a shop | always | round8_sonnet-explorer_workshop.png
B9 | Cosmetic | Autopilot Puffin -> Bramble | Take off by autopilot. | The target island is exactly north of Puffin Isle, so I could not judge whether the nose turns onto the course ("does the nose point where it goes?"); the ship does fly nose first. I did not test a route with a turn. | n/a | round8_sonnet-explorer_ship_side_flight.png
B10 | Cosmetic | Puffin Isle, first arrival | The island name card "Puffin Isle" is still faintly visible (ghosted) over the deck while I was already standing under the pens (deck_pens frame in my notes) and it overlaps the "Workshop" label. | sometimes | (not saved)

## Feature by feature
- Deck end to end, dressing: liked. Flower boxes, pennants, washing lines, lantern glow at night, barrels; pens read as glass greenhouses one behind the other with straw. The night deck is moody and lovely (night_deck_pens, night_bow). Meh: night characters too dark, camera pulled in beside cabins.
- Pens: liked. Greenhouse arches with straw bed look right; bowl and nook visible. I did not feed.
- Cabins and keepsakes: meh (only saw the exterior at night, "Spare cabin" sign; not tested inside).
- Paint locker / livery: liked. Clear picture buttons, live ship view outside the screen, locked options say "N more". Weak: it says "The crew has set 0 free so far" and 2/3 of the buttons are locked at start, so on day 1 you can choose 2 of 8 hull paints.
- Photo camera: not seen. I pressed the photo key (P) and the next frame still had the normal HUD; I cannot say if the viewfinder opened. Marked "unknown" not broken.
- Nell's workbench overnight order: liked. Clear card, "ready next morning", Nell's line, morning note line, goal line. Meh: the cards are text-heavy and the reputation requirement text is a lecture.
- Hammock sleep: meh. Works (07:00, 'rested') but the toast flood (B3).
- Deck at night: liked, with the dark-character caveat.
- Helm and hand flight: liked, the best part of what I saw. One HUD box, the nearest-island line, an explanation of why I can't dock yet ("fly to its anchor, 86 m S (dock within 45 m)").
- World map autopilot: liked as far as it went (lift off, cruise, arrive in about a minute, "Welcome to Bramble Isle. The beak is down."). Nose turn not tested (target was straight ahead).
- Sea barrier: liked visually (white ice spires, fog banks); I did not hit the wall.
- Glider: liked. Second jump opens a striped umbrella, steady 2.5 m/s sink, "Umbrella Weather" card. Needs a landing hint.
- Updrafts: not seen (not tested).
- Winch line, ladders: not tested (ladders visible on the hull in side view).
- Puffin Isle cliffs and north path: liked. The narrow cliff path with the sea on one side is dramatic and has a fishing spot at its end. Dark at night, expected.
- Maren's lookout at dusk: liked. Puffins sit on the rock and mounds, the moon, purple sky, the "Mind Your Hat" card. I could not see the actual flypast in my frames (about 1 s apart each, game minutes pass in about 1 real second), see video review. Feels slightly given away (F4c).
- Bramble Isle: liked (round trees, mushrooms, flowers, forest). The camera-in-object spot (B2).
- Gullrock: meh. Rock pillars on the hill look great (moai-like), the pool looks like a puddle.
- Shell Cay: liked/meh. Sandy, cheerful, palms and coral lagoon; giant shell reads as soft-serve.
- Saltmere: liked. Pastel houses, lamp posts, a clock tower on the hill, villagers. Most "real place" feeling of all.
- Redrock: liked. Red arches, cacti, oasis; strongest identity of the lot.
- Forage spots: liked/meh. Berries and rock pools are readable (E prompt with "food for the pantry"); unripe spots are mute (B7).
- Fishing: liked. E casts, bobber, line, bite after 3 s, "E: Reel in!" prompt, fish lands. Too easy and too fast to bite? It is relaxing; add a tiny timing window.
- Fresh pantry food / herbs at the table: not tested.
- Bird hide: not seen (see goals).
- Biscuit and the glove: liked, the best small story. Cat sits mid-deck with a glove in its mouth, trots off when I come within 2.6 m, hides it by the hammock; "E: Pull out the glove"; "Nell's work glove, a bit chewed. Biscuit looks very pleased with himself."; Nell thanks me and hangs it. Short, funny, readable. It started about 25 s into the autopilot flight. Nothing told me in advance; there was no toast to say "Biscuit has something", the cat was just there. Fine for discovery, but I would add a meow toast or a Nell comment.
- Passing a patient / basket stand: not tested.
- Gullrock tide pool low and high: meh (B5).
- Wildlife watching, natures, second rescue: not tested (not reached).

## Top 5 fixes, most important first
1. Collapse the morning/sleep toasts into one card (B3): one "Day 2" card with Nell's news; drop or merge the five "lookout spotted an injured X" toasts and name an island in them.
2. Give unripe forage spots a prompt: "Berry bush: empty, grows back by tomorrow" (B7). Right now most spots look dead.
3. Shorten and fade the island name card and the morning-note card (F3, B10): they overlap the ship and stay up too long.
4. Night readability of the player and NPCs, and the camera pull-in at the cabin row (B4): lighter fill on characters at night, a cap on camera pull-in.
5. Make the Gullrock tide pool read as a tide (B5): put it at the shore, or add a high/low water line with a sign and a small flag; plus check the camera-in-object spot at the Bramble landing (B2).

## Three things to keep exactly as they are
1. The helm HUD and the way flight is explained (nearest island, why you can't dock, key caps) and the ship's look from the outside.
2. Biscuit and the glove (short, funny, clear prompts, ends with a visible reward on Nell's board).
3. Islands with a strong identity (Saltmere, Redrock, Shell Cay) and the dusk on Puffin Isle's clifftop; fishing as a calm, instant-read action.

## Ideas (optional, at most five, original only: no copying of existing games)
1. A "ship log" page that writes one line per small event (Biscuit's glove, the first catch, the first time you glide) so cosy moments are saved, with a photo thumbnail from photo mode.
2. Let Biscuit sit near a pen at night and show which animal is awake, as a free "who needs me" hint.
3. Fishing: a short rhythm of three nibbles before the real bite, so there is a tiny skill.
4. A "lookout seat" at Maren's rock: E to sit, camera tilts up, time skips to the next pass of puffins.
5. Weather vane on the helm that shows the wind direction when a wind stream is near.

## Feelings in plain words
It is a really pretty game and I wanted to keep flying around in it. The pelican ship made me smile the first time I saw it from the side, the helm explains itself, and you can see the next sea's ice spires from the first island, which makes me want to go there. The small stories (Biscuit stealing Nell's glove, puffins coming home at dusk, fishing off the cliff path) are the kind of thing I'd tell a friend about. I did not get to the animals in this short session, so I can't tell you if the rescue is the heart of it. 

What would make me tired: too much text and too many numbers around the edges. The workshop is a page of cards and rules, the morning after you sleep is a pile of toasts, and half the herb bushes just sit there with no message. If the animal care is half as warm as the ship, I'd pay $10 and play for hours. If it is mostly managing supplies and reputation, I'd put it down after the first island.

## Summary line
round=8, tester=sonnet-explorer, S1=7, S2=6, S3=7, S4=8, S4b=7, S5=not played, S6=not played, S7=6, S8=8, S9=not played, S10=7, S11=7, pay=yes, price=10, goals_done=5/22 (G8, G9, G13, G19, G22; rest not reached or skipped), blockers=0, given_away=6, messages_10min=8, quit_at=none (nearest: hammock sleep, 07:00 toast flood)
