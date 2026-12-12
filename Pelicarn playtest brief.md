# Pelicarn playtest brief

For outside testers (AI models from other vendors, or people). You are asked to play Pelicarn like a 15 to 25 year old who just bought it on Steam for about 10 to 13 dollars, then score it and report back in the fixed format at the end. Be honest and specific. Harsh is useful, vague is not.

Pelicarn is a cozy wildlife rescue game aboard a pelican-shaped airship: fly to islands, rescue injured creatures, work out what they need, care for them aboard, release them. "Pelicarn road to sale.md" describes where the game is heading; you do not need to read it to test.

## Rules for testers

1. **Play first, read later.** Do your first session without reading the game's code, the README walkthrough or the plan files. Use only what the game itself shows you. If you get stuck for more than 5 minutes on one thing, note it as a clarity problem, then look up the answer in `README.md` and carry on.
2. **Say how you tested.** Real play with screen and keyboard is what we want. If you could only read code or run the headless tests, say so at the top; your scores for feel, fun and visuals then count as guesses and must be marked "not played".
3. **Do not change the game.** No edits to files in `game/`. Report, don't fix.
4. **One session is 45 to 90 minutes** of play on a new game.
5. **Judge what is there**, not what is promised. Clunky is acceptable; boring, confusing or broken is not.
6. Take screenshots of anything that looks wrong and name them `round<N>_<tester>_<short-name>.png`.

## Install and run (Windows)

1. Use the folder `D:\Projects\Pelicarn` (or a fresh copy of the GitHub repository `Tsugetsuix/pelicarn`, branch `main`).
2. Start `godot\Godot_v4.8-stable_win64.exe`. If the `godot` folder is missing, download Godot 4.8 stable (standard version, Windows 64-bit) from godotengine.org.
3. In the Project Manager click **Import**, choose `game\project.godot`, then **Import & Edit**. The first import takes a few minutes.
4. Press **F5** to run. Start a **new game** (main menu, or F9 in older builds).
5. Controls are shown in the game and listed in `README.md`. Basics: WASD move, mouse look, Space jump, Shift sprint, E use, Tab archive, V first or third person, Esc pause or free the mouse.

Write down at the top of your report: the date, the commit or folder date you tested, your machine (or "cloud VM"), and average frame rate if you can see it.

## Goals

Try them in order. For each, record **Done**, **Done with help** (you looked something up) or **Not done**, plus the minutes of play when you got there.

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
| S3 | Feel and controls | Movement, jumping, camera, swimming, carrying, how responsive actions are |
| S4 | Visuals | Look of the world, ship, creatures and characters; readability; does it have its own identity? |
| S5 | Sound and music | Does it support the mood, does everything you touch make a sound? |
| S6 | Creatures | Do they feel alive, distinct and worth caring about? |
| S7 | Progression and pull | Did you want to keep going? Was there always a next thing to look forward to? |
| S8 | Stability | Crashes, stuck states, save problems, frame rate (10 means none found) |
| S9 | Co-op (round 2) | Is it better with friends? Does everything stay in step? |
| S10 | Overall | Your overall score as a buyer |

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

## Goals
G1: Done | Done with help | Not done, minute , note
G2: 
... (every goal for this round)

## Scores (1 to 10, or "not played")
S1 Clarity: , reason
S2 Fun per minute: , reason
S3 Feel and controls: , reason
S4 Visuals: , reason
S5 Sound and music: , reason
S6 Creatures: , reason
S7 Progression and pull: , reason
S8 Stability: , reason
S9 Co-op: , reason
S10 Overall: , reason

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
round=, tester=, S1=, S2=, S3=, S4=, S5=, S6=, S7=, S8=, S9=, S10=, pay=, price=, goals_done=/, blockers=
```

## How the reports are used

- Each round's reports go in `playtests/`. The design thread compares the summary lines across testers and with the previous round, and turns the top fixes and bugs into items for the build threads.
- **Targets.** Round 1: every tester completes G1 to G9 without help, no Blocker bugs, S1 and S3 at 6 or above, S8 at 7 or above. Round 2: S2, S6 and S7 at 7 or above, S9 at 7 or above, most testers answer "would pay" with a fair price of 8 dollars or more.
- Scores from testers who did not really play are listed separately and not averaged in.
