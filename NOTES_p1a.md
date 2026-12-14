# Push 1, part A: a fair, readable opening (2026-12-14)

Round 5 fix list tier 3 (fixes 9-13). Merge into CLAUDE.md; all numbers are guesses.

## No free discoveries (fix 9)
- `wildlife.gd`: `SIGHT_TIME` 2.0 (was 1.0). New `SIGHT_SIZE` {small 0.6, medium 0.8, large 1.0, huge 1.2} multiplies `SIGHT_RANGE` per species size (`Wildlife.sight_size_mult(id)`, static).
- Astra's claim checked: the old loop `break`-ed after the first player who saw an animal, so two players did not literally double-count, but the timer was per animal (one player's look could finish another's). Now `_seen_t` / `_watch_t` are keyed per player (`"peer:iid"`, `"peer:iid:setting"`), the `break` is gone, and anything nobody looks at this tick is forgotten.
- `Tutorial.discovery_held(species_id)`: true while Wren is at GREET/LEAD (nothing is found), and after that, until her patient's species is discovered, for every other species (the hurt animal is the first one found). False once she is gone (skip/finish). Wildlife skips held species entirely (no spotting message either).

## Wren waits and is readable (fix 10)
- `opening_db.gd`: `WAIT_DIST` 6 (was 12), `RESUME_DIST` 3.5 (was 7). `SAY_GAP` replaced by `READ_PACE` 15 chars/s, `LINE_MIN` 2.5 s, `LINE_HOLD` 1.0, `LINE_PAUSE` 0.2 and `OpeningDB.line_seconds(line)`.
- `wren_guide.gd`: each line's `_talk_t` = its reading time; the next line comes `LINE_HOLD + LINE_PAUSE` later. While `_talk_t > 0` (not in HANDOFF) she stands still and turns to the nearest player. GREET ends only once her hello lines are read (or the player walks off). SNEAK goes straight to AID when a treat is already by the animal (no "toss it a treat" after one landed). TABLE's "lay it on the table" line is not said while the patient is already being treated. DONE_BEATS + `forget(speaker)` from round 5 already drop "put it down inside" once it is in the pen (checked, on clients too via `net_apply_state`).
- `hud_feed.gd`: every subtitle now shows `OpeningDB.line_seconds(text) + LINE_HOLD` (was `SUB_SECONDS` 4.2 + 0.035/char, which made Wren's subtitles pile up behind her). This also shortens other crew chatter subtitles a little.

## Notebook opens on the patient (fix 11)
- `notebook_screen.gd current_patient_species()`: the creature this machine's player carries (`Net.local_player()` + `Held.of`), else the least-recovered patient in care, else "" (last page as before). Only discovered species; `open()` also switches to that species' sea tab.

## Pantry, pump and nook store show the known choice first (fix 12)
- `CareSource.known_values(tree, setting, pen)` (value -> short names; patients in that pen, else all in care, else the one this machine's player carries; only archive entries, not field notes) and `CareSource.with_known(spec, ...)` add `known`, `known_who`, `browse`, `kind` to picker specs (`care_source.gd picker_spec`, `station.gd picker_spec` for the pens' pantry crates).
- `hud.gd open_options(enclosure, setting, browse := false)`: with known choices it shows only them ("Take sand eels", brass frame, "Known favourite of the puffin") and a "Browse other foods" / "Other kinds of water" / "Other nook kits" button (meta `browse`) that reopens the list with everything, known first and highlighted. No patient or nothing known: the full list as before. Choice buttons carry meta `choice`. Pad: first button gets focus as before.
- `scripts/ui/care_choice_icon.gd` (`CareChoiceIcon`): small drawn pictures on each choice (bowl heaped in `CareItem.FOOD_COLORS`, bucket in `CareItem.fill_color`, heap in `NOOK_COLORS`); stand-in until painted ingredient pictures (concept v1/12_care_items.png).

## Loading picture (fix 13)
- `scripts/ui/loading_screen.gd` (`LoadingScreen`): `assets/ui/loading/loading_ship.jpg` (concept v1/01_style_anchor.png as JPG, 1672x941; the source is smaller than 1920 so it was not upscaled), the logo, a paper strip with "FIELD TIP" and a tip changing every `TIP_SECONDS` 4.5 (8 tips in `TIPS`, `{action}` tokens via `HudStyle.keys_plain`), status on the right ("Setting sail..." or the change_scene label).
- `Menus.change_scene`: for any scene but the title, after the fade it shows the loading screen, loads with `ResourceLoader.load_threaded_request` and polls, keeps it at least `LOADING_MIN_SECONDS` 1.6, then `change_scene_to_packed`, waits 3 frames and fades it out. `Menus.loading_screen()` returns it while shown. Loading the title still uses the plain fade.

## Tests
- `smoke_tutorial`: nothing discovered on the walk, puffin first (via `Wildlife.discovered`), `discovery_held`, she stands still while a line is read, `line_seconds`.
- `smoke_care`: pantry shows only the known food + "Browse other foods", browsing lists all with the known first, notebook opens on the patient in care.
- `smoke_wildlife`: waits 2.6 s for sightings, faces the hurt puffin; also re-sets the gull's routine in 4c (it was flaky: a pairing-up can end the routine meanwhile).
- `smoke_menus` section 9: `Menus.change_scene` shows the loading picture with picture, logo and a filled tip, then the world.
- `net_test.gd`: host checks `discovery_held` while the guide leads and that two players looking at one animal each get their own sighting time (`host_sight_per_player_check`).
- Shots: `tests/screenshot_p1a.gd` -> /tmp/shots/p1a_loading, p1a_pantry, p1a_pantry_browse, p1a_pump, p1a_notebook.

No edits to the files other agents own (field_aid_ui, treatment_ui, camera_feel, character_anim, care_mood, enclosure, creature).
