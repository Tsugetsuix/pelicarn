# Push 1 C: the pen answers your care, and the release moment

Branch `p1-pen`. Fix list items 16 and 21 (`playtests/round5_fix_list.md`),
review sections 6.3 and 8.1 (`playtests/round5_video_astra.md`). Concept
pictures matched: `concept/v1/10_pen_cared_for.png`, `11_pen_before_after.png`,
`09_release.png`.

## 1. The pen changes as you care (looks only, every machine)

All of it is worked out on every machine from synced state (pen `settings`,
the creature record, the synced clock). Nothing new is decided on a client.

- **Food in the bowl, eaten bite by bite.** New creature field `fed_at`
  (game hours since day 1 began, set by the host in `Creature.feed`, -1 when
  not fed today; saved in SaveGame creature records and sent in the Net
  `creatures` record). `care_mood.meal_left()` turns it into "share of the
  meal left": 1.0 when it goes in, down a step at each of `BITES` (7, 10.5,
  14, 17.5 s after) to `MEAL_LEFT` 0.3 (a little stays for later, so a
  cared-for bowl never looks bare). Wrong food stays untouched (sniffed and
  left). `enclosure.meal_left()` also shows food waiting for a patient
  (`settings.bowl`). The heap from `assets/care/food_bowl.glb` shrinks with it
  (`FOOD_SCALE`). The station bowl model's own kibble (`food_0..10`, always
  visible before) is hidden, so an empty bowl looks empty.
- **The animal walks about its pen** (`care_mood.gd`, "Pen life"): still only
  an offset of the `Animal` visual (`_off`), so the creature node, its record
  and the host's rules don't change. Activities (`_pick_activity`, by the
  synced clock so every machine agrees):
  - `eat`: from `EAT_FROM` 2.4 s after the meal (after its cheer) until
    `EAT_TILL` 19.5 s, at the bowl, pecking at each bite (munch sound).
  - `wait_bowl`: hungry, waits by the empty bowl.
  - `basin`: part of each game hour (`BASIN_VISIT`) when the basin is right;
    bathing species (need id/label "bath", e.g. puffin) step into the water
    (`BATH_Y`, splash, ripples every `SPLASH_EVERY` s), others drink at the rim.
  - `nook`: part of each hour (`NOOK_VISIT`) when the nook is right: sits by it.
  - `sleep_nook`: at bedtime with the right nook it sleeps beside it.
- **Posture**: unhappy patients hunch and fluff up low (`HUNCH_SCALE`, head
  down; `HUNCH_PER_NEED` per unmet need among hungry, wrong food, nook, lamp,
  basin, mess); content ones stand a little taller (`CONTENT_STRETCH`).
  The shy shrink-back now applies in every activity (moved into `_finish_pose`).
- **E still works where it shows**: `scripts/care/pen_grab.gd` (child
  `PenGrab` of each creature) sits at the visual's spot and is in group
  `interactable` only while the animal is more than 0.9 m from where it was
  put down; it forwards `get_prompt` / `can_interact` / `interact` to the
  creature. Same position on every machine, so the host's reach check agrees.
- **Water** (`shaders/pen_water.gdshader`, set by `enclosure._update_visuals`):
  ripples and shine for watery fills (`WET_FILLS`), matte for dust/snow/mud;
  `enclosure.stir_water(amount)` sends rings across it (drinking, splashing).
- **Lamp**: `enclosure.lamp_level()` = 1 on, `LAMP_DIM` 0.28 when dimmed by
  its setting, `LAMP_OFF` 0 for "fully dark" (`late_dark`) while dark; eases
  at `LAMP_FADE`. Drives the OmniLight (`LAMP_ENERGY` 2.2), the glass globe's
  glow (material override on the lamp_post.glb `globe`), and a warm pool of
  light on the floor (`LampPool`, `shaders/pen_lamp_pool.gdshader`,
  `LAMP_POOL_SIZE`, `LAMP_POOL_STRENGTH`) that reads by day.
- **Nook**: the existing nook props already appeared when placed; the animal
  now visits them and sleeps by them.
- Need bubbles unchanged (round 5 cap kept), except that the bubble now sits
  over the animal wherever it has walked to.
- Waiting by an empty bowl it keeps facing the bowl whatever else it shows.

## 2. The release moment (about 8 s)

- `Creature._release` (host) still gives every reward at once and exactly
  once (Archive rescue, Progress reputation/gift, Keepsakes trophy + friend,
  achievements via those). The basket is set down on the ground 0.9 m in
  front of the releaser (`_release_ground`), and the wild animal that
  Wildlife makes there (`add_released`) gets `brain.start_release(player, dir)`
  (dir = towards its group, or away from the player when the group is close).
  The immediate creature call moved to the old fallback exit (the moment has
  its own call).
- `CreatureBrain`: state `RELEASE` appended to `S`; `release_t`,
  `release_peer`, `release_spot`, `release_dir`; host `_release_step` (wait,
  careful steps out with a pause, turn to look back at the releaser, then
  `IDLE` with a calm timer and the normal walk home); `skip_release()`;
  `net_state` index 12 carries `[t, peer, spot xyz, dir]` while releasing
  (clients advance `t` locally between packets). `_on_became_active` no
  longer resets a releasing animal to IDLE.
- `scripts/creatures/release_moment.gd` (class `ReleaseMoment`, child of the
  freed animal on every machine, made when the brain enters RELEASE): builds
  `ReleaseBasket` under the world (wicker tub with fleece lining, bands,
  straps; an open crate for medium animals; nothing for large/huge), tips it
  onto its side (mouth to the way out), keeps the animal tucked inside, then
  stretches it out of the basket, head tilt while looking back, hearts + call
  at `CALL_AT` (brain `_hello_fx`), a wing stretch (or the `fly` clip) at
  `WINGS_AT`; basket lingers `BASKET_LINGER` 16 s then shrinks away. On the
  releaser's own machine: the camera turns gently to frame the animal from
  behind the shoulder (`CAM_RATE`, `CAM_PITCH_DEG`) until the player moves or
  looks (from the side by `CAM_SIDE`, `CAM_CLOSER` m nearer: it sets the
  player's `cam_distance_extra` after CameraFeel each frame), and a farewell `wave` emote at `WAVE_AT` (Social, so everyone sees it).
- The basket is set down `BASKET_BACK` 0.45 m behind the animal, so once it
  tips forward the animal lies inside by the open end; it creeps `PEEK` 0.3 m
  to peek out, then steps out.
- Timeline constants (guesses): `TIP_AT` 0.5, `TIP_END` 1.2, `OUT_AT` 1.5,
  `OUT_END` 3.4, `OUT_DIST` 1.6 m, `OUT_SPEED` 0.95, `LOOK_AT` 3.5,
  `CALL_AT` 4.1, `WAVE_AT` 4.4, `WINGS_AT` 5.9, `DONE_AT` 7.6.
- Skipping: nobody is frozen. The releaser's E or jump (after `INPUT_GRACE`)
  ends it (host: `skip_release`; client: new `Net.request_skip_release(animal)`,
  host checks the sender is the releaser); every player beyond `SKIP_RANGE`
  14 m ends it too.

## Files

- `game/scripts/care/care_mood.gd` (pen life, posture, PenGrab)
- `game/scripts/care/pen_grab.gd` (new)
- `game/scripts/ship/enclosure.gd` (lamp level/pool/globe, water shader, bowl level, kibble hidden)
- `game/shaders/pen_water.gdshader`, `game/shaders/pen_lamp_pool.gdshader` (new)
- `game/scripts/creatures/creature.gd` (`fed_at`, `_release_ground`, start_release hand-off)
- `game/scripts/creatures/creature_brain.gd` (state RELEASE, net_state index 12)
- `game/scripts/creatures/release_moment.gd` (new)
- `game/scripts/net/net.gd` (`fed_at` in creature records, `request_skip_release`)
- `game/scripts/autoload/save_game.gd` (`fed_at`)
- Tests: `tests/smoke_care.gd` (pen life, lamp, water, posture, PenGrab,
  release moment and skip, rewards once), `tests/net_test.gd`
  (`host_release_check` / `client_release_check`), shots
  `tests/screenshot_pen_care.gd -- <dir> [names]` (p1c_*.png).

Not touched: camera_feel.gd (framing done from release_moment.gd through the
player's `camera_pivot`, like `_frame_speaker`), wildlife.gd, creature models.

## For CLAUDE.md (suggested lines)

- Hands-on care: "Pen life (push 1): care_mood walks the patient's visual
  about its pen (eat bite by bite from synced `fed_at`, wait by an empty bowl,
  bathe/drink, nook visits by the clock, sleep by the nook), hunches when
  needs go unmet; `PenGrab` keeps E working where it shows. Lamp level/pool,
  rippling water and the bowl level are in enclosure.gd."
- Loose creatures / Natures: "Release moment: brain state RELEASE (index 14),
  `release_moment.gd` looks on every machine, `Net.request_skip_release`."

## Tests run (all green on the final commit)

smoke_care (new pen-life, lamp, water, posture, PenGrab, release moment and
skip checks), smoke_full_rescue, smoke_living_world, smoke_natures,
smoke_achievements, smoke_depth, smoke_creatures, smoke_tutorial, and
`GODOT=godot tests/run_net_test.sh 2 7831` (TOTAL FAILURES 0, with the new
`host_release_check` / `client_release_check`). Under heavy load (a
screenshot run at the same time) net_test had timing failures in older
checks (voyage deck, a movement 1 m off, grooming) and smoke_achievements
once failed "Gently Does It"; both passed when re-run on an idle machine.

Screenshots (`tests/screenshot_pen_care.gd`, xvfb GL fallback, 1280x720):
/tmp/shots/p1c_pen_unhappy.png, p1c_pen_unhappy_close.png,
p1c_pen_cared.png, p1c_pen_cared_close.png, p1c_pen_bath.png,
p1c_release_basket.png, p1c_release_lookback.png.

## Left for later

- The wide pen shot is far from the concept framing: our pen is a wide
  10 m square with the stations in its corners (the concept is a narrow
  greenhouse). Moving the stations is the ship-art thread's call.
- "Mess disappears with a subtle reaction", "keepsake revealed" and "the
  notebook records the rescue" from review 8.1 are not part of this change
  (the keepsake still comes as a toast at release).
- The releaser doesn't kneel (crouch is the player's own input; no pose hook).
