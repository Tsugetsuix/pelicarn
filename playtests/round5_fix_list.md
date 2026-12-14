# Round 5 fix list (from Astra's video review)

2026-12-14. Source: `playtests/round5_video_astra.md` (Astra 6.3, 3:46 recording of a new game) plus Romke's own notes from the same day. Astra's scores: first impression 5, clarity 4, appeal 6, onboarding 6, pacing 5, feel 4, overall 5, would not buy. Quit moment: 1:53, the puffin arrives in its pen and the camera is swallowed by a hanging plant.

The fixes below are listed in the order I'd build them. Each tier is one build round that can be re-recorded and compared. Where Astra named a cause, I checked it in the code. **Checked** means I confirmed it; anything not marked is Astra's reading or my guess. All numbers are starting guesses.

## Tier 1: things that look broken (do first, one PR)

| # | Fix | Where in the video | Cause and plan |
| - | - | - | - |
| 1 | **Pen glass is solid.** You can't walk or jump through any visible glass, the doorway reads clearly as a door, and there's a second doorway at the back so you don't have to walk all the way round | 2:35, 2:54 (and Romke) | **Checked:** the greenhouse is 4.6 m tall but the pen's walls are still the old 0.6 m fences (`enclosure.tscn`). Add full-height colliders that follow the glass, and doorway frames in a clear colour. Test: `smoke_solid` |
| 2 | **Camera inside pens and rooms.** Move the camera closer in pens and cabins (about 2.5-3 m instead of 4.5 m), and fade glass, roof and hanging plants when they come between the camera and the player. Move the hanging plants that block the view | 1:51, 1:53 (quit moment), 2:00, 2:13, 2:22, 2:48 | Camera arm in `player.gd` / `camera_feel.gd`; local to each player, so co-op is unaffected |
| 3 | **Need bubbles stay small.** Cap their size on screen (about 40-56 px at 1080p), fade them when you're very close, show one need at a time, and drop the floating sound words ("scratch scratch") | 1:57, 2:31, 2:55 | **Checked:** `care_mood.gd` uses fixed world-size sprites (`pixel_size`), so they grow without limit as the camera gets close |
| 4 | **One message at a time, and stale ones disappear.** The moment something is done, cancel the messages about it: no "Now's your chance!" after you're carrying the animal, no "put it down" from Wren once it's in the pen, no "Tightened, 2 more to go" left over during flight. Species and achievement cards wait until Wren has finished talking | 0:13, 1:18, 1:53, 2:25, 3:21 | The feed, Wren's lines, tutorial hints and prompts each have their own queue (`hud_feed.gd`, `wren_guide.gd`, `tutorial.gd`). Add one priority order across them and "cancel when done" rules. Toast timers also pause while a screen is open, which is why old ones hang on |
| 5 | **Hide the helm panel while the map is open** | 3:17 | `helm_control.gd` together with the map |

## Tier 2: a quieter screen (small, same PR or straight after)

| # | Fix | Where | Cause and plan |
| - | - | - | - |
| 6 | **No "tornado" in the first rescue.** Move Puffin Isle's hill updraft away from the puffin meadow. Updraft swirls show faintly while you walk and clearly while you glide | 0:33, 0:51 (and Romke) | **Checked:** `updrafts_db.gd` puts one at (14, -12) "over the grassy hill" |
| 7 | **Footstep dust:** none on wood, much less on sand and grass | 0:29, 1:48 | `character_anim.gd _dust` |
| 8 | **Fewer effects around animals:** shorter grass where small animals live, far fewer floating particles and clue sparkles, less fluorescent green, fainter light shafts and haze, less haze on the title screen, wind ribbons over the sea that don't repeat as visibly | 0:01, 0:33-0:42, 3:14 (and Romke) | Grass, particle and haze settings in `LookGrass`, `LookAir`, `FxKit`, `day_night.gd`. Judge with before and after screenshots from the same camera |

## Tier 3: a fair, guided opening

| # | Fix | Where | Cause and plan |
| - | - | - | - |
| 9 | **No free discoveries.** Nothing is added to the notebook while Wren is greeting you. A sighting takes about 2 s of looking (now 1 s), small animals must be closer, and the hurt puffin is the first species you discover | 0:13, 0:16, 0:32 (and Romke: 3 species just by spawning in) | **Checked:** `wildlife.gd` `SIGHT_RANGE` 18 m, `SIGHT_TIME` 1 s. Astra also says the sighting timer is kept per animal instead of per player, so two players looking at once count double (to check) |
| 10 | **Wren waits and is readable.** She waits once you're about 6 m away (now 12 m) and walks on at about 3.5 m (now 7 m). She stops and faces you for important lines, each line stays up long enough for its length, and she points at things more and talks less | 0:18-0:24, 1:53, 2:38 (and Romke: she talks and runs off) | **Checked:** `opening_db.gd` `WAIT_DIST` 12, `RESUME_DIST` 7 |
| 11 | **The notebook opens on your current patient** | 2:07 | `notebook_screen.gd` remembers the last page |
| 12 | **The pantry shows the known food first**, with the other 16 foods behind a "Browse other foods" button (and the same for the pump and nook store) | 2:04 | Picker lists `OPTIONS` in full (`station.gd`) |
| 13 | **No black loading screen:** a field-journal page or the ship flying, with a tip | 0:04-0:11 | `Menus.change_scene`. Check the loading time in an exported build too, since the editor is slower |

## Tier 4: the animal at the centre (biggest job, most value)

Astra's main point, and I agree: **the puffin is hardly ever on screen in its own rescue.** This tier is what moves the game from "working systems" to "I care about this bird".

| # | Fix | Where | Plan |
| - | - | - | - |
| 14 | **First aid and the treatment table happen on the real animal.** A close camera at ground or table height with the animal at about a third of the screen height, a small instruction strip instead of the big black panel, and the animal tensing, flinching and relaxing in place of the circle-and-line diagram. The bandage appears on the wing. Keep the current rules, timing and scoring | 0:53-1:05, 1:35-1:42 | `field_aid_ui.gd`, `treatment_ui.gd`. Prototype on the puffin (hurt wing) first, then reuse it per body type |
| 15 | **Carrying looks careful:** the basket is held forward in both hands with the animal peeking out, and it's set down gently | 1:14 | Carry pose in `character_anim.gd` |
| 16 | **The pen changes as you care:** food visible in the bowl and the animal eating it, water in the basin, the nook appearing, the lamp's light changing | 1:53-2:29 | Build on `care_mood.gd` |
| 17 | **Puffin Isle art pass:** a composed puffin meadow (short grass, burrows, the hurt puffin easy to spot), a dressed-up beach (driftwood, pools, shells), better cliff shapes, a softer palette | 0:11-0:53 | `test_island.tscn`, `puffin_cliffs.gd`. Finish this island fully before touching the others |

## Tier 5: later polish

| # | Fix | Where |
| - | - | - |
| 18 | Workshop cards with a picture of each part, the parts you can almost afford first, less red text | 2:41 |
| 19 | Better run cycle, plus kneeling and reaching for the player | 0:26, 1:48 |
| 20 | Fill the edges of the deck (ropes, crates, plants, lanterns) while keeping open space for 4 players; crew who react when a patient arrives | 1:48, 3:27 |
| 21 | A 6-10 s release moment: the animal steps out, looks back and rejoins its group (can be skipped) | not shown |
| 22 | Flight polish: weight at take-off, clouds that vary more | 3:06-3:17 |
| 23 | A trailer cut that opens on the ship flying (Astra's 60 s outline is in the review) | 3:06 |

## Things I'd treat with care

- **"Freeze new features"** (Astra's section 5). I agree until tiers 1-3 are done: more species won't help if you can't see the first one. That is Romke's call.
- **Two pen doorways** (fix 1): my recommendation, not a requirement.
- **Astra's player-testing targets** (10 new players aged 15-25) are a good bar but need real people. Until then, re-record the same 3-4 minutes after each tier and run the video prompt again with a fresh reviewer.
- At 1:07-1:11 the bird was put down and caught again. That could be Romke trying it out, or the bird slipping out of the basket. I need to check which.
- The editor build is slower to load than an exported game, so the black screen may be shorter for players (fix 13 is still worth doing).

## How we'll know it worked

After tiers 1-2: re-record the same opening and run the video prompt again. Target clarity 7+, quit moment gone. After tiers 3-4: target first impression 7+, onboarding 8, overall 7+, "would buy". Each fix also gets a headless test and before/after screenshots, as usual.
