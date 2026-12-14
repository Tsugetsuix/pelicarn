extends "res://scripts/care/treatment_ui.gd"
## First aid in the field (injury cases, see injury_db.gd and field_aid.gd):
## a short hands-on moment, about 10 seconds, before you can carry a hurt
## animal. Built on the treatment table's framework (treatment_ui.gd): the
## clock starts on your first input (or after AUTO_START), you can't fail,
## Esc stops early and still counts, and a helper (`table.ease_now()`) makes
## it easier. A clumsy try scores lower: the animal is more stressed (it
## wriggles more and is less calm at the treatment table).
##
##   "untangle" - fishing line: the loose end points one way; press that
##                direction (or flick the mouse that way) to unwind a loop.
##                The wrong way pulls it tighter.
##   "splint"   - hurt wing or leg: hold E to fold it in against the body.
##                Before each flinch it tenses up (amber, trembling, a squeak:
##                TENSE_LEN s); let go then. Still holding once the flinch is
##                FLINCH_GRACE s old pushes too hard (costs fold and score).
##   "soothe"   - thorns: breathe with it. Hold E while the circle grows,
##                let go while it shrinks. Its trust fills up.
##   "towel"    - oiled: it squirms from side to side; press E when it is
##                over the towel in the middle to wrap a fold. Three folds.
##   "warm"     - chilled: rub it warm in the blanket, left and right in
##                turn (A / D or the mouse), gently: too fast is too rough.
##   "lever"    - stuck: the lever swings; press E when the needle is in the
##                green at the top to heave. Three heaves.
##
## It happens on the real animal (push 1 part B): the close shot, the strip
## and the little card come from treatment_ui.gd; _game_react() says how the
## animal shows each game (tensing before a flinch, swaying over the towel,
## breathing with you, shivering until warm, rising out of the mud, the line's
## loops coming off).
##
## Tests: `simulate(score)`, `set_hold(v)`, `press_dir(i)`, `press_e()`.

const FIELD_TITLES := {
	"untangle": "Free it from the line", "splint": "Fold and splint", "soothe": "Calm it down",
	"towel": "Wrap it in the towel", "warm": "Warm it up", "lever": "Lever it out",
}
## Loops of line to unwind (fewer with a helper).
const LOOPS := 6
## Folding speed (per second, 1 = fully folded) and the flinch rhythm.
const FOLD_RATE := 0.2
const FLINCH_LEN := 0.7
## The tell before each flinch (s): time to see it and let go (guess).
const TENSE_LEN := 0.7
## Holding this far into a flinch (s) still counts as letting go in time.
const FLINCH_GRACE := 0.2
## A push through a flinch: fold lost at once, more for every second you
## keep pushing (PUSH_DRAIN), and score lost per flinch (up to PUSH_MAX).
const PUSH_FOLD := 0.15
const PUSH_DRAIN := 0.4
const PUSH_COST := 0.25
const PUSH_MAX := 0.6
## One breath (in and out) when soothing, in seconds.
const SOOTHE_BREATH := 3.0
const TOWEL_FOLDS := 3
const SWAY_SPEED := 2.6
## Seconds a rub needs to be gentle.
const RUB_PACE := 0.2
const RUB_WARMTH := 0.085
const HEAVES := 3
const LEVER_SPEED := 2.2

## The injury case id (for words only).
var case_id: String = ""

# untangle
var _loops: int = 0
var _knots: int = 0
var _end_dir: int = 0
var _flick: Vector2 = Vector2.ZERO
# splint
var _fold: float = 0.0
var _pushes: int = 0
var _flinch_t: float = 0.0
var _flinch_age: float = 0.0
var _tense_t: float = 0.0
var _next_flinch: float = 1.4
var _pushed_this_flinch: bool = false
# soothe
var _trust: float = 0.0
var _miss_t: float = 0.0
# towel
var _folds: int = 0
var _misses: int = 0
var _sway: float = 0.0
var _towel_cool: float = 0.0
# warm
var _warmth: float = 0.0
var _last_side: int = -1
var _last_rub_t: float = -1.0
var _rubs_rough: int = 0
var _mouse_x_acc: float = 0.0
var _warm_done: bool = false
# lever
var _heaves: Array = []
var _lever_cool: float = 0.0


func _ready() -> void:
	_end_dir = randi() % 4
	_sway = randf() * TAU
	super._ready()


# --- Framework hooks ------------------------------------------------------------

func _duration() -> float:
	return InjuryDB.FIELD_DURATION


## The hurt animal itself (the FieldAid's creature).
func _subject() -> Node3D:
	if table and is_instance_valid(table):
		return table.get("creature") as Node3D
	return null


func _closeup_mode() -> String:
	return "field"


func _game_react() -> Dictionary:
	match game:
		"untangle":
			# Tugs at the line; the loops come off as you unwind them.
			return {"tense": 0.25, "cue_progress": float(_loops) / float(maxi(1, _target_loops()))}
		"splint":
			# The tell: it tenses and trembles; the flinch: it pulls away.
			var tense := 0.0
			if _tense_t > 0.0:
				tense = clampf(1.0 - _tense_t / TENSE_LEN, 0.35, 1.0)
			return {"tense": tense, "flinch": 1.0 if _flinch_t > 0.0 else 0.0, "straighten": _fold}
		"soothe":
			# It breathes with the circle; out of step it stiffens.
			var phase := fmod(_t, SOOTHE_BREATH) / SOOTHE_BREATH
			return {"breath": sin(phase * PI) * 2.0 - 1.0, "tense": 0.0 if _holding() == _inhaling() else 0.5}
		"towel":
			return {"sway": _sway_x()}
		"warm":
			return {"shiver": 1.0 - _warmth}
		"lever":
			var up := 0.0
			for q in _heaves:
				up += 0.4 + 0.6 * float(q)
			return {"rise": up / float(HEAVES), "tense": 0.2 + 0.3 * _lever_y()}
	return {}


func _is_hold_game() -> bool:
	return game == "splint" or game == "soothe"


func _mouse_starts() -> bool:
	return game == "untangle" or game == "warm"


func _title_text() -> String:
	return "%s: %s" % [FIELD_TITLES.get(game, "First aid"), creature_name]


func _footer_text() -> String:
	return HudStyle.keys_plain("You can't get this wrong: gentle hands just keep it calmer. {back}: do it quickly and move on.")


func _target_loops() -> int:
	return int(round(lerpf(float(LOOPS), float(LOOPS - 2), _ease())))


func score() -> float:
	match game:
		"untangle":
			var got := float(_loops) / float(_target_loops())
			return clampf(got * (1.0 - minf(0.5, 0.08 * _knots)), 0.0, 1.0)
		"splint":
			return clampf(_fold * (1.0 - minf(PUSH_MAX, PUSH_COST * _pushes)), 0.0, 1.0)
		"soothe":
			return clampf(_trust * (1.0 - minf(0.4, 0.06 * _miss_t)), 0.0, 1.0)
		"towel":
			return clampf(float(_folds) / float(TOWEL_FOLDS) * (1.0 - minf(0.5, 0.12 * _misses)) * _rush_mult(), 0.0, 1.0)
		"warm":
			return clampf(_warmth * (1.0 - minf(0.4, 0.05 * _rubs_rough)), 0.0, 1.0)
		"lever":
			var total := 0.0
			for q in _heaves:
				total += float(q)
			# Heaves not made in time: you yank it out somehow.
			total += 0.3 * float(HEAVES - _heaves.size())
			return clampf(total / float(HEAVES) * _rush_mult(), 0.0, 1.0)
	return 0.5


func _complete() -> bool:
	match game:
		"untangle":
			return _loops >= _target_loops()
		"splint":
			return _fold >= 1.0
		"soothe":
			return _trust >= 1.0
		"towel":
			return _folds >= TOWEL_FOLDS
		"warm":
			return _warm_done
		"lever":
			return _heaves.size() >= HEAVES
	return false


func _game_step(delta: float) -> void:
	match game:
		"splint":
			_splint_step(delta)
		"soothe":
			_soothe_step(delta)
		"towel":
			_towel_cool = maxf(0.0, _towel_cool - delta)
		"warm":
			# It cools a little while you don't rub.
			if not _warm_done:
				_warmth = maxf(0.0, _warmth - 0.025 * delta)
		"lever":
			_lever_cool = maxf(0.0, _lever_cool - delta)


func _game_input(event: InputEvent) -> void:
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var e_press := event.is_action_pressed("interact") or event.is_action_pressed("jump") or click
	match game:
		"untangle":
			var dir := _dirs.pressed(event)
			if dir >= 0:
				press_dir(dir)
			if event is InputEventMouseMotion:
				_flick += (event as InputEventMouseMotion).relative
				if _flick.length() > 80.0:
					var d := _flick
					_flick = Vector2.ZERO
					if absf(d.x) > absf(d.y):
						press_dir(1 if d.x > 0.0 else 3)
					else:
						press_dir(2 if d.y > 0.0 else 0)
		"towel", "lever":
			if e_press:
				press_e()
		"warm":
			var side := _dirs.pressed(event)
			if side == 3:
				rub(0)
			elif side == 1:
				rub(1)
			elif event is InputEventMouseMotion:
				var dx := (event as InputEventMouseMotion).relative.x
				if signf(dx) != signf(_mouse_x_acc):
					_mouse_x_acc = 0.0
				_mouse_x_acc += dx
				if absf(_mouse_x_acc) > 70.0:
					rub(1 if _mouse_x_acc > 0.0 else 0)
					_mouse_x_acc = 0.0


func _status_text() -> String:
	var helped := "   (held steady: easier!)" if table and is_instance_valid(table) and int(table.get("helper_peer")) != 0 else ""
	match game:
		"untangle":
			return "Loops: %d / %d%s" % [_loops, _target_loops(), helped]
		"splint":
			return "Folded: %d%%%s" % [int(_fold * 100.0), helped]
		"soothe":
			return "Trust: %d%%%s" % [int(_trust * 100.0), helped]
		"towel":
			return "Folds: %d / %d%s" % [_folds, TOWEL_FOLDS, helped]
		"warm":
			return "Warmth: %d%%%s" % [int(_warmth * 100.0), helped]
		"lever":
			return "Heaves: %d / %d%s" % [_heaves.size(), HEAVES, helped]
	return ""


func _instructions() -> String:
	match game:
		"untangle":
			if HudStyle.using_gamepad():
				return "Follow the loose end: push the stick (or d-pad) the way it points. The wrong way pulls it tighter."
			return "Follow the loose end: press the key it points to (or flick the mouse that way). The wrong way pulls it tighter."
		"splint":
			return HudStyle.keys_plain("Hold {interact} to fold it in gently. When it tenses up (amber, trembling), let go until it settles.")
		"soothe":
			return HudStyle.keys_plain("Breathe with it: hold {interact} while the circle grows, let go while it shrinks.")
		"towel":
			return HudStyle.keys_plain("It squirms side to side. Press {interact} when it's over the towel in the middle. Three folds.")
		"warm":
			if HudStyle.using_gamepad():
				return "Rub it warm: stick (or d-pad) left, right, left... Gently, not too fast."
			return HudStyle.keys_plain("Rub it warm: left, right, left... ({move_left} / {move_right} or the mouse). Gently, not too fast.")
		"lever":
			return HudStyle.keys_plain("Press {interact} when the swinging needle is in the green at the top. Three heaves.")
	return ""


# --- The games --------------------------------------------------------------------

## Untangle: unwind one loop towards `dir` (0 up, 1 right, 2 down, 3 left).
func press_dir(dir: int) -> bool:
	if game != "untangle" or _loops >= _target_loops():
		return false
	if dir != _end_dir:
		_knots += 1
		_say("Tighter! Other way.")
		_sfx("creature_eep")
		return false
	_loops += 1
	_sfx("thorn_pop")
	if _loops % 2 == 0:
		_say("A loop comes free!")
	# The end now points somewhere else (never straight back).
	_end_dir = (dir + 1 + randi() % 3) % 4
	if _end_dir == (dir + 2) % 4 and randf() < 0.5:
		_end_dir = (dir + 1) % 4
	return true


func _splint_step(delta: float) -> void:
	var holding := _holding()
	var flinch_every := lerpf(1.6, 2.6, _ease())
	if _flinch_t > 0.0:
		_flinch_t -= delta
		_flinch_age += delta
		# A fair reaction window: the tell, then FLINCH_GRACE into the flinch.
		if holding and _flinch_age >= FLINCH_GRACE:
			if not _pushed_this_flinch:
				_pushed_this_flinch = true
				_pushes += 1
				_fold = maxf(0.0, _fold - PUSH_FOLD)
				_say("Ow! Wait for it to settle.")
				_sfx("creature_eep")
			else:
				_fold = maxf(0.0, _fold - PUSH_DRAIN * delta)
		if _flinch_t <= 0.0:
			_next_flinch = randf_range(flinch_every * 0.7, flinch_every * 1.3)
		return
	if _tense_t > 0.0:
		# The tell: it tenses and trembles. Folding still works, but it's time to let go.
		_tense_t -= delta
		if _tense_t <= 0.0:
			_flinch_t = FLINCH_LEN * lerpf(1.0, 0.7, _ease())
			_flinch_age = 0.0
			_pushed_this_flinch = false
			return
	else:
		_next_flinch -= delta
		if _next_flinch <= 0.0 and _fold < 0.95:
			_tense_t = TENSE_LEN * lerpf(1.0, 1.2, _ease())
			_say("It's tensing up...")
			_sfx("wriggle_squeak")
	if holding:
		_fold = minf(1.0, _fold + FOLD_RATE * (1.0 + 0.6 * _ease()) * delta)
		if _fold >= 1.0:
			_say("Snug!")
			_sfx("bandage_wrap")


## True while it breathes in (the circle grows).
func _inhaling() -> bool:
	return fmod(_t, SOOTHE_BREATH) < SOOTHE_BREATH * 0.5


func _soothe_step(delta: float) -> void:
	var matched := _holding() == _inhaling()
	if matched:
		_trust = minf(1.0, _trust + delta * (0.15 + 0.1 * _ease()))
	else:
		_miss_t += delta
		_trust = maxf(0.0, _trust - delta * 0.05)


## How far it has squirmed from the middle (-1 .. 1).
func _sway_x() -> float:
	return sin(_sway + _t * SWAY_SPEED * lerpf(1.0, 0.7, _ease()))


## Towel or lever: E pressed now. Returns the quality (0..1) or -1 if ignored.
func press_e() -> float:
	match game:
		"towel":
			if _folds >= TOWEL_FOLDS:
				return -1.0
			if _towel_cool > 0.0:
				_rush()
				return -1.0
			_towel_cool = 0.4
			var off := absf(_sway_x())
			if off < 0.3 + 0.15 * _ease():
				_folds += 1
				_say("Wrapped!" if _folds < TOWEL_FOLDS else "Snug as a parcel!")
				_sfx("bush_rustle")
				return 1.0
			_misses += 1
			_startle(0.6)
			_say("It wriggled out of the fold!")
			_sfx("wriggle_squeak")
			return 0.0
		"lever":
			if _heaves.size() >= HEAVES:
				return -1.0
			if _lever_cool > 0.0:
				_rush()
				return -1.0
			_lever_cool = 0.6
			var lift := _lever_y()
			# Green from the top down to `zone`.
			var zone := 0.78 - 0.12 * _ease()
			var q := clampf((lift - (zone - 0.35)) / 0.35, 0.0, 1.0) if lift < zone else 1.0
			_heaves.append(q)
			if q <= 0.3:
				_startle(0.5)
			else:
				_relief(q)
			_say("Heave! It budges." if q > 0.75 else ("A little..." if q > 0.3 else "Slipped! Still counts."))
			_sfx("ratchet")
			return q
	return -1.0


## The lever needle: 0 at the bottom, 1 at the top.
func _lever_y() -> float:
	return 0.5 + 0.5 * sin(_t * LEVER_SPEED * lerpf(1.0, 0.75, _ease()))


## Warm: rub towards side 0 (left) or 1 (right). Returns true if it warmed.
func rub(side: int) -> bool:
	if game != "warm" or _warm_done or side == _last_side:
		return false
	_last_side = side
	if _last_rub_t >= 0.0 and _t - _last_rub_t < RUB_PACE:
		_last_rub_t = _t
		_rubs_rough += 1
		_startle(0.5)
		_say("Too rough! Slower.")
		return false
	_last_rub_t = _t
	_warmth = minf(1.0, _warmth + RUB_WARMTH * (1.0 + 0.5 * _ease()))
	_sfx("bush_rustle")
	if _warmth >= 1.0:
		_warm_done = true
		_say("Toasty!")
		_sfx("heart_chime")
	return true


# --- Drawing ------------------------------------------------------------------------

func _draw_board() -> void:
	var r := _board.get_rect()
	var c := r.size * 0.5
	var cream := Color(1.0, 0.96, 0.86)
	var green := Color(0.45, 0.85, 0.5)
	var red := Color(0.9, 0.35, 0.3)
	var fur := Color(0.85, 0.7, 0.5)
	var dark := Color(0.3, 0.22, 0.15)
	var font := HudStyle.heading_font()
	match game:
		"untangle":
			_board.draw_circle(c, 46.0, fur)
			var left := _target_loops() - _loops
			for i in left:
				var rad := 54.0 + i * 9.0
				_board.draw_arc(c, rad, 0.3 * i, 0.3 * i + TAU * 0.9, 40, Color(0.75, 0.85, 0.95), 3.0)
			if left > 0:
				var ang := -PI / 2.0 + _end_dir * PI / 2.0
				var from := c + Vector2(cos(ang), sin(ang)) * (54.0 + left * 9.0)
				var to := c + Vector2(cos(ang), sin(ang)) * 118.0
				_board.draw_line(from, to, Color(0.75, 0.85, 0.95), 4.0)
				var key := HudStyle.key_name(STEPS[_end_dir])
				if key.length() > 2:
					key = ARROWS[_end_dir]
				_board.draw_circle(to, 22.0, green)
				_board.draw_string(font, to + Vector2(-22, 9), key, HORIZONTAL_ALIGNMENT_CENTER, 44, 24, Color(0.1, 0.08, 0.05))
		"splint":
			var flinching := _flinch_t > 0.0
			var tense := _tense_t > 0.0
			var amber := Color(0.95, 0.68, 0.25)
			var shake := Vector2(sin(_t * 60.0) * 4.0, 0.0) if tense else Vector2.ZERO
			_board.draw_circle(c + shake, 46.0, red if flinching else (amber if tense else fur))
			# The wing (or leg) swings from sticking out (open) to snug against the body.
			var open_ang := lerpf(-PI * 0.75, -PI * 0.08, _fold)
			var tip := c + Vector2(cos(open_ang), sin(open_ang)) * 110.0
			_board.draw_line(c + Vector2(30, 0), tip, cream, 14.0)
			_board.draw_arc(c, 110.0, -PI * 0.75, -PI * 0.08, 32, Color(1, 1, 1, 0.2), 2.0)
			if flinching:
				_board.draw_string(font, c + Vector2(-60, -60), "Flinch!", HORIZONTAL_ALIGNMENT_CENTER, 120, 28, red)
			elif tense:
				_board.draw_string(font, c + Vector2(-100, 96), "Tensing... let go!", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, amber)
			elif _holding():
				_board.draw_string(font, c + Vector2(-60, 90), "gently...", HORIZONTAL_ALIGNMENT_CENTER, 120, 20, green)
		"soothe":
			var phase := fmod(_t, SOOTHE_BREATH) / SOOTHE_BREATH
			var rad := 40.0 + 50.0 * sin(phase * PI)
			var col := green if _holding() == _inhaling() else Color(0.9, 0.7, 0.3)
			_board.draw_circle(c, rad, Color(col.r, col.g, col.b, 0.5))
			_board.draw_arc(c, rad, 0, TAU, 48, cream, 3.0)
			_board.draw_string(font, c + Vector2(-80, 10), "in..." if _inhaling() else "...out", HORIZONTAL_ALIGNMENT_CENTER, 160, 26, cream)
			# Your hand comes closer as it trusts you.
			var hand := Vector2(r.size.x - 40.0 - (r.size.x * 0.5 - 140.0) * _trust, c.y)
			_board.draw_circle(hand, 16.0, Color(0.95, 0.8, 0.7))
			for i in 3:
				var tx := 40.0 + i * 22.0
				_board.draw_colored_polygon(PackedVector2Array([Vector2(tx - 6, c.y + 8), Vector2(tx + 6, c.y + 8), Vector2(tx, c.y - 18)]), Color(0.55, 0.35, 0.2))
		"towel":
			var tw := 150.0
			_board.draw_rect(Rect2(c.x - tw * 0.5, c.y - 10, tw, 90), Color(0.95, 0.92, 0.82))
			for i in _folds:
				_board.draw_rect(Rect2(c.x - tw * 0.5, c.y + 64 - i * 18.0, tw, 10), Color(0.55, 0.75, 0.7))
			var x := c.x + _sway_x() * 190.0
			var inside := absf(_sway_x()) < 0.3 + 0.15 * _ease()
			_board.draw_circle(Vector2(x, c.y + 20), 40.0, fur)
			_board.draw_circle(Vector2(x - 12, c.y + 10), 13.0, Color(0.12, 0.1, 0.12, 0.85))
			_board.draw_circle(Vector2(x + 14, c.y + 32), 10.0, Color(0.12, 0.1, 0.12, 0.85))
			_board.draw_arc(Vector2(c.x, c.y + 20), 52.0, 0, TAU, 40, green if inside else Color(1, 1, 1, 0.3), 3.0)
		"warm":
			var shiver := (1.0 - _warmth) * 6.0 * sin(_t * 50.0)
			_board.draw_circle(c + Vector2(shiver, 0), 50.0, fur.lerp(Color(0.7, 0.8, 1.0), 0.5 * (1.0 - _warmth)))
			_board.draw_arc(c, 64.0, PI * 0.15, PI * 0.85, 24, Color(0.8, 0.4, 0.35), 18.0)
			for side in 2:
				var at := Vector2(c.x + (-150.0 if side == 0 else 150.0), c.y)
				var next := side != _last_side
				var key := HudStyle.key_name("move_left" if side == 0 else "move_right")
				if key.length() > 2:
					key = "<" if side == 0 else ">"
				_board.draw_circle(at, 26.0, green if next else dark)
				_board.draw_string(font, at + Vector2(-26, 10), key, HORIZONTAL_ALIGNMENT_CENTER, 52, 28,
					Color(0.1, 0.08, 0.05) if next else cream)
			# Thermometer.
			var tx := r.size.x - 40.0
			_board.draw_rect(Rect2(tx - 8, 30, 16, r.size.y - 60), dark)
			var h := (r.size.y - 60) * _warmth
			_board.draw_rect(Rect2(tx - 8, r.size.y - 30 - h, 16, h), red)
		"lever":
			var x0 := c.x + 120.0
			var top := 30.0
			var height := r.size.y - 60.0
			var zone := 0.78 - 0.12 * _ease()
			_board.draw_rect(Rect2(x0 - 14, top, 28, height), dark)
			_board.draw_rect(Rect2(x0 - 14, top, 28, height * (1.0 - zone)), green)
			var ny := top + height * (1.0 - _lever_y())
			_board.draw_line(Vector2(x0 - 30, ny), Vector2(x0 + 30, ny), cream, 6.0)
			# The animal in the mud: it comes up a little with every heave.
			var up := 0.0
			for q in _heaves:
				up += 20.0 * (0.4 + 0.6 * float(q))
			_board.draw_circle(Vector2(c.x - 90, c.y + 40 - up), 44.0, fur)
			_board.draw_rect(Rect2(c.x - 190, c.y + 50, 200, 80), Color(0.35, 0.25, 0.15))
			_board.draw_line(Vector2(c.x - 40, c.y + 60), Vector2(x0 - 20, ny), Color(0.6, 0.45, 0.25), 8.0)
	_draw_flash()


# --- Test hooks ---------------------------------------------------------------------

## Starts the clock now (tests and screenshots).
func start_now() -> void:
	_started = true


## Advances the running game by `seconds` (tests).
func step(seconds: float) -> void:
	_started = true
	_t += seconds
	_game_step(seconds)
