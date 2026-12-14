# Pelicarn playtest brief

For outside testers (AI models from other vendors, or people). You are asked to play Pelicarn like a 15 to 25 year old who just bought it on Steam for about 10 to 13 dollars, then score it and report back in the fixed format at the end. Be honest and specific. Harsh is useful, vague is not.

Pelicarn is a cozy wildlife rescue game aboard a pelican-shaped airship: fly to islands, rescue injured creatures, work out what they need, care for them aboard, release them. "Pelicarn road to sale.md" describes where the game is heading; you do not need to read it to test.

**What we most need from you.** Earlier rounds scored the checklist well but missed problems a human saw in the first minute: a busy screen, animals discovered just by standing still, a guide who talks and walks off before you can read her, a glass wall you can walk through. So the report now starts with your honest view of the game as a whole, then the first 10 minutes, then the goals. A tidy goal table with a weak first impression is worth less to us than three blunt sentences about why a buyer would close the game.

**Two kinds of review.** You (the agent tester) play the build and judge the whole game: clarity, what to do, systems, bugs, progression. Romke also records a one-minute video of real play on his own PC and has a video-capable model review it ("Pelicarn video review prompt.md"). That video review is where motion, screen clutter, pacing and feel are judged, for the reason below.

**Your frame rate is not the real one.** In a cloud VM the game runs on a software renderer at about 1 to 2 frames a second (sometimes slower than real time), with colours brighter than on a real graphics card and often no sound. So:

- Do judge from still frames: layout, what is on screen at once, readable text, whether you know what to do, whether a character waits for you, whether something happens too easily.
- Don't score smoothness, camera motion, animation or effects as if you saw them move. Describe what the stills show (for example "five effects on screen at once in this frame") and mark motion-based judgements "see video review".
- Remember timing. A line that stays 4 seconds of game time may pass between two of your frames. If game time and real time differ, say so, and note anything that disappeared before you could read it.

## Rules for testers

1. **Play first, read later.** Do your first session without reading the game's code, the README walkthrough or the plan files. Use only what the game itself shows you. If you get stuck for more than 5 minutes on one thing, note it as a clarity problem, then look up the answer in `README.md` and carry on.
2. **Say how you tested.** Real play with screen and keyboard is what we want. If you could only read code or run the headless tests, say so at the top; your scores for feel, fun and visuals then count as guesses and must be marked "not played".
3. **Do not change the game.** No edits to files in `game/`. Report, don't fix.
4. **One session is 45 to 90 minutes** of play on a new game.
5. **Judge what is there**, not what is promised. Clunky is acceptable; boring, confusing or broken is not.
6. Take screenshots of anything that looks wrong and name them `round<N>_<tester>_<short-name>.png`.
7. **Write your first impressions before you look anything up**, and before you work through the goals (see "Part 1"). Don't go back and soften them later; add a note instead if your view changed.
8. **Count, don't feel.** Where you can, give numbers: how many messages or pop-ups in the first 5 minutes, how many things on screen at once, how many seconds before you first did something with your hands.

## Install and run (Windows)

1. Use the folder `D:\Projects\Pelicarn` (or a fresh copy of the GitHub repository `Tsugetsuix/pelicarn`, branch `main`).
2. Start `godot\Godot_v4.8-stable_win64.exe`. If the `godot` folder is missing, download Godot 4.8 stable (standard version, Windows 64-bit) from godotengine.org.
3. In the Project Manager click **Import**, choose `game\project.godot`, then **Import & Edit**. The first import takes a few minutes.
4. Press **F5** to run. Start a **new game** (main menu, or F9 in older builds).
5. Controls are shown in the game and listed in `README.md`. Basics: WASD move, mouse look, Space jump (press again in the air to glide), Shift sprint, C crouch, F toss a treat, E use, Tab notebook, V first or third person, L lantern, Esc pause. A controller works too.

Write down at the top of your report: the date, the commit or folder date you tested, your machine (or "cloud VM"), and average frame rate if you can see it.

## Part 1: first impressions (whole game)

Start a new game from the title screen. Play the first 5 minutes without reading anything outside the game, then stop and write these down **before** doing anything else. Short, honest, specific.

| ID | Question |
| - | - |
| F1 | In one sentence: what is this game, and who is it for, judging only by the first 5 minutes? |
| F2 | What did you notice first on the screen? Was that the thing you were meant to notice? |
| F3 | Clutter: list everything on screen that competed for your attention in a typical frame (effects such as light shafts, haze, swirls, grass, glow; text; icons; markers; characters). For each: keep, tone down or remove. |
| F4 | Earned or given away? Did anything happen just because you were there (discoveries, notes, rewards, achievements, unlocks) before you had done anything to earn it? List each one with the minute. |
| F5 | People: when someone talked to you, did they face you, wait for you and stay long enough to be read? Or did they talk and leave? |
| F6 | Solid world: did you walk through anything that looked solid (walls, glass, fences, pens, furniture, rocks) in the first 5 minutes? |
| F7 | The honest gut feeling: would a buyer still be playing at minute 5? Why, or why not? |

Then keep playing and come back to Part 1 only to add notes, never to rewrite it.

## Part 2: the first 10 minutes

Most players decide in the first 10 minutes whether to refund. Fill in this timeline from your notes (game minutes from pressing New game). One line each; "nothing" is a valid answer.

| Minute | What to write |
| - | - |
| 0-1 | What you saw and did; first thing you did with your own hands, and at what second |
| 1-3 | Did you know your goal? Who or what told you? |
| 3-5 | First moment that felt like play rather than instructions |
| 5-10 | Did you still have a reason to continue? What was pulling you forward? |

Then answer:

- **T1** How many separate messages, pop-ups, cards and lines of dialogue appeared in the first 10 minutes (roughly)? How many did you actually read?
- **T2** The longest stretch in the first 10 minutes where you were only walking, waiting or reading, in minutes.
- **T3** Was the start guided? Could you have done the first rescue without the guide? Did the guide ever get in the way?
- **T4** The single change that would most improve the first 10 minutes.

## Part 3: what would make you quit

Answer as a player who paid for the game, not as a tester:

- **Q1** The moment (with the minute) when you most wanted to stop, and why.
- **Q2** If you were refunding after 30 minutes, what would you write as the reason?
- **Q3** If you would keep playing for hours, what is pulling you? If not, what is missing?

## Part 4: goals

Try them in order. For each, record **Done**, **Done with help** (you looked something up) or **Not done**, plus the minutes of play when you got there.

Goals check the game works and can be finished. They matter, but they come after Parts 1 to 3: a goal you complete in a frustrating way is a finding for Part 3, not just a "Done".

### Round 1 goals (after solid world, menus and tutorial, art round 2)

| ID | Goal |
| - | - |
| G1 | Start a new game from the main menu and understand within 2 minutes what the game is about and what to do first |
| G2 | Finish the tutorial or opening without outside help |
| G3 | Find the first injured creature and bring it aboard |
| G4 | Register it and place it in an enclosure |
| G5 | Discover at least two of its needs on the island |
| G6 | Set up the enclosure correctly using the care stations and feed it |
| G7 | Complete the first rescue: recover and release the creature |
| G8 | Earn supplies and build one upgrade at the workbench |
| G9 | Use the helm and reach a second island |
| G10 | Rescue a second, different species |
| G11 | Try to break the world: walk into at least 10 different rocks, trees, buildings and props, jump off the ship, jump into the sea and swim, go to the edge of an island. Report every place you pass through something, get stuck or fall out of the world |
| G12 | Change a setting (volume, mouse speed, a key), quit, start again, and check your save and settings are still there |
| G13 | Play 10 minutes with no goal: wander, poke things, watch creatures. Was there anything to do or enjoy? |

### Round 2 goals (after hands-on care and co-op), in addition to G1 to G13

| ID | Goal |
| - | - |
| G14 | Catch a loose creature using crouching or food |
| G15 | Learn a need by watching healthy wild creatures rather than reading a sign |
| G16 | Do each treatment mini-game once |
| G17 | Care by hand: carry food, fill a basin, place a nook item |
| G18 | Raise a creature's trust until it follows you |
| G19 | Fly the ship yourself between two islands; use the glider and winch if present |
| G20 | Host a co-op game and have at least one other tester join; play 20 minutes together (aim for four players) |
| G21 | In co-op, complete one rescue as a team and note anything that only one player could see or that went out of step |
| G22 | Customise something on the ship or take a photo |

## Scorecard

Score each from 1 to 10 using these anchors: **1 to 2** broken or absent, **3 to 4** poor, **5 to 6** acceptable for a hobby project, **7 to 8** good enough to sell at about 10 dollars, **9 to 10** better than most paid games of this kind. Give one or two sentences of reason for every score. If you could not judge something, write "not played", not a number.

| ID | Category | What to judge |
| - | - | - |
| S1 | Clarity | Did you always know what to do and how? Tutorial, goal line, prompts, menus |
| S2 | Fun per minute | How often were you doing something enjoyable with your hands, as opposed to walking, waiting or reading? |
| S3 | Feel and controls | Movement, jumping, camera, swimming, carrying, how responsive actions are. At 1-2 fps, judge only responsiveness you can check (does the action happen, is it the right one) and write "motion: see video review" |
| S4 | Visuals | Look of the world, ship, creatures and characters; does it have its own identity? |
| S4b | Readability | Is the screen easy to read? Can you tell at a glance what matters and what to interact with, or is it busy? Judge from still frames |
| S5 | Sound and music | Does it support the mood, does everything you touch make a sound? |
| S6 | Creatures | Do they feel alive, distinct and worth caring about? |
| S7 | Progression and pull | Did you want to keep going? Was there always a next thing to look forward to? |
| S8 | Stability | Crashes, stuck states, save problems, frame rate (10 means none found) |
| S9 | Co-op (round 2) | Is it better with friends? Does everything stay in step? |
| S10 | Overall | Your overall score as a buyer |
| S11 | First impression | Your score after the first 5 minutes only (from Part 1), before you knew anything else |

Then answer:

- **Would you pay for it today?** Yes or no.
- **Fair price today** in US dollars (0 if you would not pay).
- **Price it could reach** if its three biggest problems were fixed.
- **Would you recommend it to a friend, and what would you say in one sentence?**
- **The moment you enjoyed most** and **the moment you most wanted to quit.**

## Bugs

List every bug. One row each, most serious first.

| Field | What to write |
| - | - |
| ID | B1, B2, ... |
| Severity | Blocker (cannot continue), Major (spoils play), Minor (noticeable), Cosmetic |
| Where | Island or ship area, and time of day if it matters |
| Steps to reproduce | Numbered, starting from a known point |
| Expected and actual | One line each |
| Repeatable | Always, sometimes, once |
| Screenshot | File name, if any |

## Feedback template

Copy this, fill it in, and save it as `playtests/round<N>_<tester>.md`. Keep the headings and IDs exactly as they are so reports can be compared across testers and rounds.

```
# Pelicarn playtest report

Round: 
Tester (model or person): 
Date: 
Build tested (commit or folder date): 
Machine: 
How tested: real play / partly played / not played (code and tests only)
Minutes played: 
Average frame rate: 
Game time vs real time (e.g. "1 game second = 8 real seconds"): 

## Part 1: first impressions (written at minute 5, not edited later)
F1 What it is and who for: 
F2 Noticed first: 
F3 Clutter (item: keep / tone down / remove): 
F4 Given away before earned (item, minute): 
F5 People who talk: 
F6 Walked through solid things: 
F7 Would a buyer still play at minute 5: 
Later notes (optional): 

## Part 2: first 10 minutes
0-1: 
1-3: 
3-5: 
5-10: 
T1 Messages shown / read: 
T2 Longest walk/wait/read stretch (min): 
T3 Guided start: 
T4 One change for the first 10 minutes: 

## Part 3: what would make you quit
Q1 Most wanted to stop (minute, why): 
Q2 Refund reason after 30 minutes: 
Q3 What pulls you on, or what is missing: 

## Goals
G1: Done | Done with help | Not done, minute , note
G2: 
... (every goal for this round)

## Scores (1 to 10, or "not played")
S1 Clarity: , reason
S2 Fun per minute: , reason
S3 Feel and controls: , reason
S4 Visuals: , reason
S4b Readability: , reason
S5 Sound and music: , reason
S6 Creatures: , reason
S7 Progression and pull: , reason
S8 Stability: , reason
S9 Co-op: , reason
S10 Overall: , reason
S11 First impression: , reason

## Buyer answers
Would pay today: yes | no
Fair price today (USD): 
Price it could reach (USD): 
Recommend, in one sentence: 
Best moment: 
Wanted to quit when: 

## Bugs
B1 | severity | where | steps | expected / actual | repeatable | screenshot
B2 | ...

## Top 5 fixes, most important first
1. 
2. 
3. 
4. 
5. 

## Three things to keep exactly as they are
1. 
2. 
3. 

## Ideas (optional, at most five, original only: no copying of existing games)

## Summary line
round=, tester=, S1=, S2=, S3=, S4=, S4b=, S5=, S6=, S7=, S8=, S9=, S10=, S11=, pay=, price=, goals_done=/, blockers=, given_away=<F4 count>, messages_10min=<T1>, quit_at=<Q1 minute>
```

## How the reports are used

- Each round's reports go in `playtests/`. The design thread compares the summary lines across testers and with the previous round, and turns the top fixes and bugs into items for the build threads.
- **Targets.** Round 1: every tester completes G1 to G9 without help, no Blocker bugs, S1 and S3 at 6 or above, S8 at 7 or above. Round 2: S2, S6 and S7 at 7 or above, S9 at 7 or above, most testers answer "would pay" with a fair price of 8 dollars or more.
- Scores from testers who did not really play are listed separately and not averaged in.
- **Read together with the video review.** The design thread puts each round's agent reports next to the video review of the same build (`playtests/round<N>_video_<model>.md`). Where they disagree on feel, motion or clutter, the video review wins; where they disagree on clarity, systems or bugs, the agent report wins.
- **Targets from round 5.** S11 (first impression) and S4b (readability) at 7 or above, F4 empty (nothing given away before it is earned), no talking character who leaves before being read, fewer than 15 messages in the first 10 minutes, and the video review's overall at 7 or above with "would buy".
