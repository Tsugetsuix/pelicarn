# Push 1 part B: the animal at the centre (notes to merge)

Round 5 video review tier 4 #14 and #15 (`playtests/round5_fix_list.md`), Astra's "Round 3" and
"What feels bad 1." Concept pictures 05-08 in `concept/v1/`.

## What changed (player's view)

- **First aid happens on the real animal.** Pressing E on a hurt animal now blends the camera
  (0.7 s) into a low close shot: the animal at about a third of the screen height, turned
  three-quarters towards the camera, and the player kneeling beside it reaching in (they step in
  to kneel when the ground is clear and flat). The big dark panel is gone: a slim paper strip at the
  bottom (title, what to do, how it goes, time bar, footer) and a small dark card with the old
  drawing at 60% sits beside the animal on screen (on the side away from the player). Words of the
  moment ("It's tensing up...", "Snug!") float over the card.
- **The animal reacts in place** (looks only, on its `Animal` node, the model is never edited):
  splint: squashes and trembles during the tell, pulls away on a flinch, its drooping wing comes
  back as it folds; soothe: breathes with you, stiffens when out of step; towel: sways side to side
  with the game's own sway (time E on the animal itself); warm: shivers less as it warms; lever:
  rises out of the mud with each heave; untangle: tugs, and the loops of line come off one by one;
  table thorns: tenses as the pull nears red; medicine: breathes with the circle (press at its
  smallest); every good move gives a small hop of relief, every rough one a startle.
- **Calm moment:** when a game ends by itself the shot rests ~1.1 s on the relieved animal (hop,
  three hearts, "It relaxes.") before it goes into the basket; then the camera blends back (0.6 s).
  Esc still ends at once.
- **Treatment table the same way:** close shot from slightly above, looked at from the side the
  patient's bandage goes on; the player steps up to the table and leans over it with both hands on
  the patient; in the bandage game the model's own `Bandage` node grows on the wing as you wrap and
  stays after. A helper pressing E still holds it still (easier), and kneels/leans too.
- **Bandage only after the table:** a hurt animal in the wild no longer wears its bandage (the
  injury cue shows instead); it appears at the table (or once in care).
- **Careful carry:** a small animal's basket is held forward at the belly in both hands (two-bone
  reach of each arm to the basket's sides), the basket is narrower and deeper while carried, and the
  animal peeks out over the rim, breathing and looking about now and then. Putting it down lowers it
  slowly (0.45 s, ease in/out) with a bend, and its landing squash is softer.

## Co-op

- The close shot, the strip and the reactions are local to the machine whose player does it
  (the UI already opens only on the `user_peer` machine). Other players see it from synced state:
  `field_aid.gd` / `treatment_table.gd` set a `care_pose` meta (`{pose, at, frame}`) every frame on
  the players of `user_peer` and `helper_peer` on every machine; `character_anim.gd` turns that into
  the kneel (field) or lean (table) and faces `at`.
- Stepping in to kneel moves only this machine's own player (its authority), so it syncs as normal
  movement. A treatment table aboard a flying ship: the shot and the step are kept relative to the
  patient.
- Toasts and subtitles sit above the strip (`hud.gd` reads group `care_strip` -> `screen_gap()`,
  like the helm panel).

## Files

- New `game/scripts/care/care_closeup.gd` (`CareCloseup`): the local close shot (own Camera3D,
  blend in/out), stepping in, reactions on the `Animal` node (added on top of whatever the creature
  set, taken off at the end), the growing bandage, `screen_rect()` / `player_screen_x()` for the UI.
  Constants: `BLEND_IN` 0.7, `BLEND_OUT` 0.6, `FIELD_FOV` 50, `TABLE_FOV` 46, `SCREEN_SHARE` 0.33,
  `FIELD_ORBIT` 0.55, `TABLE_ORBIT` 0.4, `FIELD_EYE` 0.7 (+0.12 m), `TABLE_EYE` 0.5,
  `TURN_TO_CAMERA` 0.5, `KNEEL_GAP` 0.42, `KNEEL_STEP` 0.6, `BODY_ROOM` 0.3, `TABLE_STAND` 0.85,
  `CAMERA_ROOM` 0.45, `BANDAGE_TURN` 1.0, `BANDAGE_PUFF` 3.2, `MIN_DIST` 0.8, `MAX_DIST` 7. All
  guesses tuned on screenshots.
  - Camera place: six candidates (either side of the line player-animal, three orbit angles), each
    scored by rays to the animal's middle, its look point and the player's head plus a sphere query
    of `CAMERA_ROOM` (ground/terrain ignored); the clearest wins, then it is pulled in front of any
    hit and kept above the ground. (A tree trunk filled half the splint shot before.)
  - Table: the patient turns (on its `Animal` node, eased in with the blend) so the side its
    `Bandage` sits on faces the camera (`BANDAGE_TURN`, measured in the body's own frame so a
    patient still easing down from the hands doesn't fool it). The player steps up to the table's
    edge when it stands further back (ray at hip height; never steps back).
  - The models' bandage rings sit almost inside the limb (the puffin's is 1.5 cm thick in a 4 cm
    wing), so in the close shot it was invisible. While wrapping, the bandage thickens across its
    thinnest axis up to `BANDAGE_PUFF` (the other axes 0.8 -> 1); it returns to its own size when
    the shot ends. Suggestion for the creature art thread: make the bandage rings stand proud of
    the limb so they read in pens too.
  - `screen_rect()` adds room for the reactions (a quarter of its height each side).
- `game/scripts/care/treatment_ui.gd`: new layout (strip + card + floating words), opens the close
  shot (`_subject()`, `_closeup_mode()`; retries 2 s on a client), `react_state()` / `_game_react()`,
  `_relief()` / `_startle()` (also from the sounds in `RELIEF_SOUNDS` / `STARTLE_SOUNDS`),
  `begin_calm(score)` / `is_calm()` / `CALM_HOLD` 1.1, `screen_gap()`, hearts, test hook
  `hold_for_test`. `CALM_HOLD`, `BOARD_SCALE` 0.6, `STRIP_WIDTH` 980, `RELIEF_TIME`, `STARTLE_TIME`.
  Rules, timing and scoring unchanged (the wash mouse spot scales with the card). `_board_rect()`
  (the card's drawing area without its scale: `Control.get_rect()` includes the scale in Godot 4,
  which pushed the drawings off-centre); field_aid_ui.gd uses it too.
  `_panel_shift()` removed (also from field_aid_ui.gd).
- `game/scripts/care/field_aid_ui.gd`: `_subject()`, `_closeup_mode()`, `_game_react()` per game,
  startle/relief on towel misses, rough rubs and lever heaves.
- `game/scripts/care/field_aid.gd`: `_pose_players()`, static `set_pose()`, `POSE_FRAMES`,
  `_update_bandage()` (hidden while wild and never treated), `set_cue_progress()` (fishing-line
  loops come off).
- `game/scripts/care/treatment_table.gd`: `patient_node()` (works on clients), `_pose_players()`.
- `game/scripts/art/character_anim.gd`: care poses (`kneel` = `idle_tend` looped between
  `KNEEL_FROM` 0.22 and `KNEEL_TO` 0.74 of the clip; `tend` = `carry_idle` + `TEND_LEAN` 1.0 spread
  over spine/spine_02/chest (0.45/0.35/0.2, low in the back so the shoulders come over the table;
  a positive pitch bends this rig forward) + hands reaching to the patient's near side
  `TEND_HANDS`), facing `at` (Model yaw, only written while a pose is on),
  careful carry hands (`BASKET_GRIP`, `_reach` two-bone IK, `_aim_bone`), a bend on putting down,
  unhurried blend when getting up.
- `game/scripts/interaction/carry_feel.gd`: `BASKET_HOLD`, `BASKET_SHAPE`, peeking (`PEEK_*`),
  restores the basket and the animal's pose on exit.
- `game/scripts/interaction/carryable.gd`: `PUT_DOWN_TIME` 0.45 (animals), `DROP_TIME` 0.18.
- `game/scripts/interaction/interact_fx.gd`: `ease_visual_from` takes a transition and ease.
- Small edits in files other threads touch (keep when merging):
  - `game/scripts/creatures/creature.gd` `on_dropped`: the settle squash waits `PUT_DOWN_TIME` and
    is softer (1.06/0.93). Two lines.
  - `game/scripts/world/hud.gd` `_process`: feed `bottom_gap` also reads group `care_strip`. Four lines.

## Tests

- `tests/smoke_injuries.gd` section 6 (new): close shot takes over on this machine, the helper
  kneels (meta and clip), steps in, the animal fills 20-60% of the screen height above the strip,
  the card sits beside (not on) it, tense squash and flinch from the UI, the calm moment delays the
  pick-up, the camera and standing pose come back, deeper basket held up and out, table close shot
  and lean, bandage grows while wrapping, stays, and is back to its own size after, put down
  restores the basket.
- `tests/smoke_interactions.gd`: expects the basket hold offset and the slower lower (timer instead
  of 30 frames, then settles the animal).
- `tests/net_test.gd`: host has no close shot and sees the client kneel; client 1 gets the close shot
  for its own player and blends back; client 2 (holding it still) kneels too without a close shot.
- Screenshots: `tests/screenshot_closeup.gd -- <dir> [all|carry|field|table] [cases]`
  (p1b_carry_side/front/putdown, p1b_field_<game>, p1b_field_calm, p1b_table_bandage,
  p1b_table_after).

## CLAUDE.md lines to add (suggested)

Under "Hands-on care" / "Injury cases": "Close shot (push 1 part B, 2026-12-14): treatment_ui.gd
opens `CareCloseup` (`scripts/care/care_closeup.gd`, local camera, reactions on `Animal`, growing
`Bandage`); the old panel is a strip + a small card beside the animal; `react_state()` per game;
`begin_calm()` holds `CALM_HOLD` s before `finished`. Players doing/helping get meta `care_pose`
(field_aid.gd/treatment_table.gd, every machine) -> kneel/lean in character_anim.gd. Careful carry:
CarryFeel `BASKET_HOLD`/`BASKET_SHAPE`/peek + two-bone hands in character_anim.gd;
`Carryable.PUT_DOWN_TIME`. Test: smoke_injuries section 6; shots tests/screenshot_closeup.gd."
