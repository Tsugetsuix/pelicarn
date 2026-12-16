# Pelicarn playtest report

Round: 10 (the daily loop)
Tester (model or person): Gemini 4 Hydrogen (medium), through the Godot MCP in Antigravity
Date: 2026-12-16 to 17
Build tested (commit or folder date): main c52cb44 (push 3)
Machine: Romke's Windows 11 PC
How tested: real play (keys and mouse sent through the Godot MCP, screenshots and on-screen text read back), continuing the round 9 save
Minutes played: about 33 by the game's own play-time counter (day 4, 08:01 to day 9, 07:03), 533 moves in 6 parts
Average frame rate: not measured
Game time vs real time: the world stood nearly still while the tester was thinking

Screenshots, the tester's notes, saves after each part and logs: `D:\Projects\Pelicarn\playtests\round10\`.

**Read this first**
- **Days 4 to 8 were played; day 9 only up to the morning note. Day 10 was not reached**: the weekly Gemini allowance went from 19% to 4% and the run stopped there. Days 2 and 3 were played in round 9, before push 3.
- **Most afternoons were skipped** to save moves (wait key, then hammock). Empty afternoons in this report are the tester's doing, not proof that the game is empty.
- **No animal was rescued or released this round.** The only release is still the round 9 puffin. So the full loop (find, rescue, heal, release, again) is not judged here.
- Never tried: a patient out on deck, following the gulls, the Crow's nest, gathering and fishing, gliding, co-op.
- Nothing here says anything reliable about pace, motion, sound or how long messages stay up.
- After part 3 the tester was given a list of things not covered yet (a new rescue, the kittiwake's missing needs, steering by hand, gulls, bellows). It tried steering and the bellows after that hint, not by itself. After part 4 its belief that it had built the Crow's nest was corrected; its part 5 notes still repeated it.
- Scores and opinions are the tester's own words. Claude checked the bug table afterwards against screenshots, saves and code; "Checked" says how far.
- The tester copy matched GitHub in all scripts. Eight character textures, the loading picture and the logo differed, cause not found, so don't use this round to judge those pictures.

## Part 1: the daily loop, day by day

| Day | What it did | Worth doing? | Chore or repetitive |
| - | - | - | - |
| **4** (08:01 to evening) | Fed the kittiwake, patched the steam pipe (5 rivets, +3 supplies), ordered the Galley, took Nell's loose-fittings job, talked to Wren. Skipped from 10:43 | Yes: the pipe, the order and Nell's job "all gave clear reasons to walk the deck" | Walking around the long glass pens |
| **5** | Galley finished overnight. Fed the kittiwake, shoveled coal (4 loads, +2), met Bo, heard new lines from Nell, steered briefly and saw gulls, flew to Saltmere by map. Skipped from 10:57 | Yes: coal, Bo, Nell's new lines, the flight | Feeding again; planters, buckets and pump on the narrow outer decks |
| **6** | Fed, tightened all three fittings (+2 from Nell), explored Saltmere, discovered the feral pigeon and cogmouse, found a cogmouse nest clue, shoveled coal (+2). Didn't find Saltmere's hurt animal. Thought it ordered the Crow's nest, but hadn't. Skipped 10:28 to 13:30 and the evening | Yes, **the best day** | Feeding; getting out of the pen; dead end behind the Workshop |
| **7** | Fed, Wren gave "about 18%", patched the pipe (2 rivets, +2), steered by hand from Saltmere to Gullrock and docked ("Smooth Landing"), tried the bellows, discovered the grey seal pup, saw warm rain. Skipped from 11:10 | Yes: steering, the seal pup, the rain | Ended up under the ship beside the bow ramp; "!" over startled animals looked like a hurt-animal alert |
| **8** | Fed, Wren gave "about 24%", patched the pipe (2 rivets, +2), was blocked on deck, climbed to the stone pillars, scared off the wild kittiwakes. Skipped from 10:31 | Partly, **the weakest day**: "no real progress on my patient since Day 4" | Getting around the pens and a wooden wall |
| **9** (07:03 only) | Read the morning note: kittiwake 32%, a bellshell crab sighting | "Gives clear goals for Day 9" | Not played |

Supplies went from 3 to 13, and 3 were spent (the Galley).

**Answers about the loop (tester's words)**
- **D1, most and least worth doing:** Day 6 had the most: a rich morning note, exploring Saltmere Harbour (two new species plus a cogmouse nest note), tightening all three loose fittings, shoveling coal, and hearing Nell remember the released puffin. Day 8 had the least: aside from patching a steam pipe and Wren's 24% update, walking up Gullrock Skerries only ended with wild kittiwakes flying off before it learned anything.
- **D2, on day 15:** would still read the morning summary, explore islands for new species and hurt animals, and check Nell's workbench. Would skip hand-feeding once Bo feeds them at 10:00, and the pipe, coal and fitting chores once supplies are plentiful (13 by day 8).
- **D3, missing between morning and bedtime:** afternoons were mostly skipped, so it can't call them empty. Missing: a reliable bridge from morning care to recovery; the kittiwake gained only 6 to 8% a night because its nest and lamp needs were never learned.
- **D4, new or repeating:** the morning summary and weather felt fresh every day; Nell and Bo had new lines on days 5 and 6; Wren repeated the same "different time of day" hint on days 7 and 8 with only the percentage changing. Chores (rivets, coal, blue sparkles) are fun at first, then routine.

**What the saves and code show (Claude)**
- The kittiwake went 0, 6, 12, 18, 25, 33% in five nights. Only its water was right; its nest (rock ledge) and lamp (dusk) were never set. At this pace about 16 nights; with everything right, about 2. The goal line does say to watch wild ones, but the game only warns when healing stops completely, so "slow" looks normal. This also holds back push 3's patients on deck, which need 50%.
- The same hurt-animal line ("an otter on Gullrock Skerries, a gannet on Gullrock Skerries and 3 more") stood in the morning note on days 6 to 9. Correct, but unchanging; the tester never went to find them.

## Part 2: would a player notice the new things?

| New thing | Noticed by itself? | Tester's view |
| - | - | - |
| Steam pipe | Yes | White puffs catch the eye; prompt only appeared from one side; the four arrows look like a slider, but each is its own key |
| Coal boiler | Yes | "Immediately fun and easy to understand" |
| Bellows | Tried after a hint | Easy to spot, but not obvious that you should leave the wheel mid-flight, which also stops the ship |
| Nell's fittings | Yes | Blue sparkles are easy to find |
| Workshop pictures | Yes | "Make every upgrade's purpose clear at a glance" |
| Crew remembering things | Yes | Nell missing the puffin was a favourite moment |
| Guiding gulls | Partly | Saw gulls on day 5 and opened the map instead; on day 7 saw no clear guiding flock. No lead was completed |
| Patient on deck | Not seen | The kittiwake never reached 50% |

## Part 3: what would make you quit
- Q1: Day 8, about 09:34 to 10:31: blocked on deck by the pen fence and wooden shed, then went ashore to learn the kittiwake's needs, the wild kittiwakes flew off, used "I'm stuck" and skipped to bedtime with no progress on the patient since day 4.
- Q2 refund reason: cramped deck with dead ends and a tricky bow ramp, hard to tell hurt animals from startled wild ones or learn what a patient needs, too much time on repetitive supply chores instead of healing and releasing.
- Q3: pulls on: ship upgrades, the morning summary, the 56-species notebook. Missing: animal-care payoff (no five-day stall at 6-8%), fewer deck dead ends.

## Goals (only those this round adds to)
G8 done again (Galley). G9 done again. G10 not done (kittiwake 33%). G15 not done. G19 partly (steered and docked; no glider). G20, G21 not played (co-op).

## Scores (round 9 in brackets; round 9 scored a first rescue, this round daily life)
- S1 Clarity 6 (6): morning summary, cards and Wren's percentages are clear; price line vs Order button, "!" markers confusing.
- S2 Fun per minute 6 (6)
- S3 Feel and controls 6 (5)
- S4 Visuals 8 (7)
- S4b Readability 6 (5)
- S5 Sound: not played
- S6 Creatures 6 (8): patient stuck at 6-8% a night, nothing new rescued.
- S7 Progression 6 (7): no releases days 4-9.
- S8 Stability 7 (5): no crashes; stale "Close enough to dock" text, bellows closed early once.
- S9 Co-op: not played
- S10 Overall 6 (6)
- S11 First impression: not scored (round 9: 7)

Would pay today: no. Fair price: $6 (round 9: 0). Could reach: $12.
Best moment: day 6 morning on Saltmere Harbour (pigeon, cogmouse, nest clue, Nell remembering the puffin).

## Bugs
| ID | Severity | Where | What happened | Checked |
| - | - | - | - | - |
| B1 | Major (design) | Care, days 4-9 | Patient healed 6-8% a night because two needs were unknown; nothing says this makes healing nine times slower | Yes: saves and `creature.gd nightly_recovery` |
| B2 | Minor | Leaving the wheel in flight | "Close enough to dock at Saltmere Harbour: E" stayed up near Gullrock | Yes: `helm_control.gd` sends a 6 s hint, `hud_objective.gd` pauses its timer while steering, nothing clears it |
| B3 | Minor | Nell's workbench | Clicking the middle of a card did nothing and said nothing; only the narrow Order strip works | Yes; no order in the save |
| B4 | Minor | Wild animals | Startled "!" read as a hurt-animal alert | Yes |
| B5 | Minor | Outer deck beside the rear pen | Wooden wall closes the walkway to the Workshop | Seen only |
| B6 | Minor | Beside the bow ramp | Missed the ramp, ended on the beach under the hull | Seen only |
| B7 | Minor | Bellows | Closed at once after one press; 3 reruns without the tester lasted the full 12 s | Happened once |
| B8 | Minor | Steam pipe | No prompt until standing on another side | Partly |
| B9 | Cosmetic | Golden sparkle | Empty prompt bubble for 0.1 s | Seen |

## Top 5 fixes (tester's order; Claude would put 5 first)
1. Make the whole workbench card or Order button clearly clickable.
2. Clear deck bottlenecks and add side edges to the bow ramp.
3. Separate hurt-animal alerts from startled "!" markers; make watching wild animals more forgiving.
4. Clear the stale docking message.
5. Stop patient recovery stalling: clearer hints or a fallback for missing nest and lamp needs.

Keep: the morning summary card, the workbench cards, reactive crew dialogue.

Ideas: morning nudge after 3+ days of unknown needs; a note when Bo feeds patients at 10:00; Crow's nest hint for hurt animals; W/D/S/A labels on the steam-pipe arrows; a use for surplus supplies.

## Summary line
round=10, tester=gemini-4-hydrogen, S1=6, S2=6, S3=6, S4=8, S4b=6, S5=not played, S6=6, S7=6, S8=7, S9=not played, S10=6, S11=not scored, pay=no, price=6, days=4-8 (day 9 morning only), rescued=0, given_away=0 this round, blockers=0, quit_at=day 8 morning
