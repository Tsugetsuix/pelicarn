extends Node
## A creature in care shows what it needs by how it behaves, with a little
## picture bubble (child "CareMood" of every creature, added by creature.gd):
##
##   hungry        - waits by the bowl                         (bowl bubble)
##   wrong food    - sniffs the bowl and turns its back on it   ("yuck" bubble)
##   wrong nook    - paces up and down                          (house bubble)
##   wrong lamp    - shivers, huddled                           (snowflake bubble)
##   wrong basin   - scratches at the basin                     (drop bubble)
##   messy pen     - turns its nose up                          (stink bubble)
##   check-up due  - licks its bandage (treatment table)         (cross bubble)
##   a need met    - happy hop, hearts                          (heart bubble)
##   greedy, no treat yet today  - begs                         (treat bubble)
##   playful, no company yet     - mopes, flat on the floor      (ball bubble)
##
## Its nature (CreatureNatures) also shows when nothing is wrong, and some of
## it even then: a shy one shrinks back from anyone close, a greedy one begs,
## a playful one bounces, a sleepy one nods off, a grumpy one turns its back,
## a curious one watches the nearest player. See _nature_idle().
##
## It only reads state (creature, enclosure settings, clock), so it runs the
## same on every machine in co-op: the host's changes arrive through Net's
## sections and every player sees the same behaviour. It moves only the
## creature's `Animal` visual (offsets from its resting pose) and picks an
## animation through creature._wanted_animation(); models are never edited.
##
## To add a need behaviour: add an entry to ISSUES (icon, words, behaviour),
## return its id from _issues(), and add a case to _behave().

const CareIcons := preload("res://scripts/care/care_icons.gd")

## id -> [icon, words under the bubble]
const ISSUES := {
	"hungry": ["food", "hungry"],
	"wrong_food": ["yuck", "yuck!"],
	"nook": ["nook", "restless"],
	"lamp": ["cold", "brrr"],
	"basin": ["water", "scratch scratch"],
	"mess": ["mess", "stinky"],
	"sleep": ["sleep", ""],
	"checkup": ["medic", "check-up?"],
	"treat": ["treat", "treat?"],
	"lonely": ["play", "play?"],
}
## Seconds each issue shows before the next one (when there are several).
const CYCLE_TIME := 4.0
const HAPPY_TIME := 2.2

var creature: Node3D
## What it is showing now: an ISSUES id, "happy", or "".
var issue: String = ""
## Everything that is wrong right now (ids from ISSUES).
var issues: Array = []
## Animation the creature should play ("" = its normal choice).
var anim_name: String = ""
## Seconds left of the happy reaction, and what made it happy.
var happy_t: float = 0.0
var last_happy: String = ""

var _bubble: Sprite3D
var _words: Label3D
var _bubble_y: float = 1.3
var _icon_now: String = ""
var _check_t: float = 0.0
var _cycle_t: float = 0.0
var _cycle_i: int = 0
var _met: Dictionary = {}
var _met_for: Node = null
var _active: bool = false
var _rest_pos: Vector3
var _rest_rot: Vector3
var _yaw: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	creature = get_parent() as Node3D
	_bubble_y = {"small": 1.35, "medium": 1.65, "large": 2.2, "huge": 3.1}.get(str(creature.call("size")), 1.4)
	_bubble = Sprite3D.new()
	_bubble.name = "NeedBubble"
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.pixel_size = 0.005
	_bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bubble.visibility_range_end = 30.0
	_bubble.visible = false
	_bubble.position = Vector3(0, _bubble_y, 0)
	_words = Label3D.new()
	_words.name = "NeedWords"
	_words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_words.font = HudStyle.heading_font()
	_words.font_size = 40
	_words.outline_size = 10
	_words.pixel_size = 0.004
	_words.modulate = Color(1.0, 0.96, 0.86)
	_words.outline_modulate = Color(0.25, 0.16, 0.08)
	_words.position = Vector3(0, 0.34, 0)
	_words.visibility_range_end = 18.0
	_bubble.add_child(_words)
	creature.add_child.call_deferred(_bubble)


## True while it is in a pen, settled, and showing its needs.
func is_showing() -> bool:
	if creature == null or not creature.is_inside_tree():
		return false
	if int(creature.get("state")) != 1 or creature.get("enclosure") == null:
		return false
	if creature.get("carrier") != null or bool(creature.get("in_treatment")):
		return false
	return not creature.call("is_loose")


func _process(delta: float) -> void:
	_t += delta
	var show := is_showing()
	if show != _active:
		_set_active(show)
	if not show:
		if _bubble.is_inside_tree():
			_bubble.visible = false
		anim_name = ""
		return
	happy_t = maxf(0.0, happy_t - delta)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.4
		issues = _issues()
		_check_happy()
	_cycle_t -= delta
	if _cycle_t <= 0.0:
		_cycle_t = CYCLE_TIME
		_cycle_i += 1
	if happy_t > 0.0:
		issue = "happy"
	elif issues.is_empty():
		issue = ""
	else:
		issue = issues[_cycle_i % issues.size()]
	_show_bubble(issue)
	_behave(delta)


func _set_active(on: bool) -> void:
	_active = on
	var vis := creature.get("body_visual") as Node3D
	if on:
		if vis:
			_rest_pos = Vector3(vis.position.x, float(creature.get("_rest_y")), vis.position.z)
			_rest_rot = Vector3.ZERO
			_yaw = 0.0
		# A fresh look at the pen: no hearts for what was already right.
		_met = _met_now()
		_met_for = creature.get("enclosure")
		_check_t = 0.0
	elif vis:
		vis.position = _rest_pos
		vis.rotation = Vector3.ZERO
		vis.scale = Vector3.ONE
	issue = ""
	issues = []
	happy_t = 0.0


# --- What is wrong -----------------------------------------------------------------

func _issues() -> Array:
	var out: Array = []
	if creature.call("is_sleep_time", GameClock.time_of_day):
		return ["sleep"]
	var pen: Node = creature.get("enclosure")
	if not bool(creature.get("fed_today")):
		out.append("hungry")
	elif not bool(creature.get("ate_right_food")):
		out.append("wrong_food")
	var sid := str(creature.get("species_id"))
	for need_id in SpeciesDB.need_ids(sid):
		var n := SpeciesDB.need(sid, need_id)
		var setting := str(n.get("setting", ""))
		if setting in ["nook", "basin", "lamp"] and not pen.call("meets", setting, str(n.get("value", ""))):
			out.append(setting)
	if pen.has_method("mess_count") and int(pen.call("mess_count")) > 0:
		out.append("mess")
	if creature.has_method("treatment_due") and str(creature.call("treatment_due")) == "mid":
		out.append("checkup")
	# Nature wishes (only later in the day, so mornings aren't a list).
	if GameClock.time_of_day >= CreatureNatures.WISH_FROM_HOUR:
		var nature := str(creature.get("nature"))
		if nature == "greedy" and not bool(creature.get("treat_today")):
			out.append("treat")
		elif nature == "playful" and float(creature.get("company")) < CreatureNatures.COMPANY_GOAL:
			out.append("lonely")
	return out


## Needs met right now (plus "clean" when the pen is swept).
func _met_now() -> Dictionary:
	var d: Dictionary = {}
	for need_id in creature.call("needs_met"):
		d[need_id] = true
	var pen: Node = creature.get("enclosure")
	if pen and pen.has_method("mess_count") and int(pen.call("mess_count")) == 0 and bool(pen.get("settings").get("swept", false)):
		d["clean"] = true
	if bool(creature.get("treat_today")):
		d["treat"] = true
	if str(creature.get("nature")) == "playful" and float(creature.get("company")) >= CreatureNatures.COMPANY_GOAL:
		d["company"] = true
	return d


func _check_happy() -> void:
	var pen: Node = creature.get("enclosure")
	var now := _met_now()
	if pen != _met_for:
		_met_for = pen
		_met = now
		return
	for k in now:
		if not _met.has(k):
			_cheer(str(k))
			break
	_met = now


## Something just became right: a hop, hearts and a happy call.
func _cheer(what: String) -> void:
	happy_t = HAPPY_TIME
	last_happy = what
	var vis := creature.get("body_visual") as Node3D
	if vis:
		InteractFX.hop(vis, 0.3, 0.4)
	for i in 3:
		_float_heart(i)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_creature_call"):
		audio.play_creature_call(str(creature.get("species_id")), creature.global_position)
		audio.play_sfx("heart_chime", creature.global_position)


func _float_heart(i: int) -> void:
	if not creature.is_inside_tree():
		return
	var h := Sprite3D.new()
	h.texture = CareIcons.texture("heart")
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.pixel_size = 0.0028
	h.position = Vector3(randf_range(-0.35, 0.35), _bubble_y * 0.6, randf_range(-0.2, 0.2))
	creature.add_child(h)
	var tw := h.create_tween()
	tw.tween_interval(0.15 * i)
	tw.tween_property(h, "position:y", _bubble_y + 0.7, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(h, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.tween_callback(h.queue_free)


# --- Bubble ----------------------------------------------------------------------------

func _show_bubble(id: String) -> void:
	if not _bubble.is_inside_tree():
		return
	var icon := "heart" if id == "happy" else str(ISSUES.get(id, ["", ""])[0])
	var words := "yay!" if id == "happy" else str(ISSUES.get(id, ["", ""])[1])
	if icon != _icon_now:
		_icon_now = icon
		if icon != "":
			_bubble.texture = CareIcons.texture(icon)
			_words.text = words
			InteractFX.pop(_bubble, 0.25, 0.25)
	_bubble.visible = icon != ""
	var small := id == "sleep"
	# UI overhaul: the picture says it and fades out with distance. Round 5
	# video review: no floating words (the animal's behaviour and sounds say
	# it), and the bubble never grows past MAX_SCREEN of the screen height
	# however close the camera gets; very close it fades.
	var near := _local_distance()
	_words.visible = false
	var fade := clampf((14.0 - near) / 6.0, 0.0, 1.0)
	var k := (0.7 if small else 0.9) * _screen_cap()
	_bubble.scale = Vector3.ONE * k
	var cam_d := _camera_distance()
	if cam_d > 0.0:
		fade *= clampf((cam_d - 0.8) / 0.8, 0.0, 1.0)
	_bubble.modulate.a = (0.75 if small else 1.0) * fade
	_bubble.position.y = _bubble_y


## Largest share of the screen height a need bubble may take (about 56 px at 1080p).
const MAX_SCREEN := 0.052


## Scale factor (<= 1) that keeps the bubble within MAX_SCREEN on this machine's camera.
func _screen_cap() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or _bubble.texture == null:
		return 1.0
	var d := cam.global_position.distance_to(_bubble.global_position)
	var world_h := float(_bubble.texture.get_height()) * _bubble.pixel_size
	var view_h := 2.0 * maxf(d, 0.05) * tan(deg_to_rad(cam.fov) * 0.5)
	var share := world_h / view_h
	return minf(1.0, MAX_SCREEN / maxf(share, 0.0001))


## Metres from this machine's camera to the bubble (0 when there is none).
func _camera_distance() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or not _bubble.is_inside_tree():
		return 0.0
	return cam.global_position.distance_to(_bubble.global_position)


## Metres from this machine's player (0 when there is none, e.g. tests).
func _local_distance() -> float:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	if p == null or not p.is_inside_tree():
		return 0.0
	return p.global_position.distance_to(creature.global_position)


# --- Behaviour (moves only the Animal visual) ---------------------------------------

func _behave(delta: float) -> void:
	var vis := creature.get("body_visual") as Node3D
	if vis == null:
		return
	var pos := _rest_pos
	var rot := Vector3.ZERO
	var sc := Vector3.ONE
	var want_yaw := 0.0
	anim_name = ""
	var pen := creature.get("enclosure") as Node3D
	match issue:
		"happy":
			want_yaw = _yaw + delta * 6.0  # a happy little spin
		"hungry":
			want_yaw = _yaw_to(_station(pen, "food"))
			rot.x = 0.12 * maxf(0.0, sin(_t * 1.5))  # hopeful glances at the bowl
		"wrong_food":
			# Sniff the bowl for a moment, then turn its back on it.
			var bowl_yaw := _yaw_to(_station(pen, "food"))
			var phase := fmod(_t, 3.0)
			if phase < 1.2:
				want_yaw = bowl_yaw
				rot.x = 0.22 + sin(_t * 18.0) * 0.06
			else:
				want_yaw = bowl_yaw + PI
				rot.z = sin(_t * 9.0) * 0.05 if phase < 1.6 else 0.0
		"nook":
			# Pacing up and down.
			var k := sin(_t * 1.1)
			pos.x += k * 0.7
			want_yaw = -PI / 2.0 if cos(_t * 1.1) > 0.0 else PI / 2.0
			anim_name = "walk"
		"lamp":
			# Shivering, huddled small.
			rot.z = sin(_t * 47.0) * 0.07
			pos.x += sin(_t * 61.0) * 0.012
			sc = Vector3(1.06, 0.9, 1.06)
			want_yaw = _yaw
		"basin":
			want_yaw = _yaw_to(_station(pen, "basin"))
			var scratching := fmod(_t, 2.0) < 1.3
			rot.x = (0.2 + sin(_t * 26.0) * 0.1) if scratching else 0.0
		"checkup":
			want_yaw = _yaw
			rot.x = 0.25 + sin(_t * 8.0) * 0.08  # fussing at its bandage
			rot.y = 0.0
		"mess":
			want_yaw = _yaw
			rot.x = -0.15 + sin(_t * 2.0) * 0.03  # nose in the air
		"treat":
			# Begging: sits up tall towards whoever is closest, bobbing.
			want_yaw = _yaw_to(_nearest_player(8.0))
			rot.x = -0.2 + sin(_t * 7.0) * 0.08
			pos.y += absf(sin(_t * 3.5)) * 0.05
		"lonely":
			# Moping: flat on the floor, the odd sigh.
			want_yaw = _yaw
			sc = Vector3(1.08, 0.85, 1.08)
			rot.x = 0.1 + sin(_t * 0.8) * 0.04
		"sleep":
			want_yaw = _yaw
		"":
			want_yaw = _yaw
			var idle := _nature_idle(pos, rot, sc)
			pos = idle[0]
			rot = idle[1]
			sc = idle[2]
			if idle[3] != null:
				want_yaw = float(idle[3])
	# A shy one shrinks back from anyone close, whatever else is going on.
	if issue not in ["happy", "sleep"] and str(creature.get("nature")) == "shy":
		var near := _nearest_player(2.4)
		if near:
			want_yaw = _yaw_to(near) + PI
			sc = Vector3(1.05, 0.82, 1.05)
			var away := creature.to_local(near.global_position)
			away.y = 0.0
			if away.length() > 0.05:
				pos -= away.normalized() * 0.25
	_yaw = lerp_angle(_yaw, want_yaw, 1.0 - exp(-6.0 * delta))
	rot.y = _yaw
	# The happy hop (InteractFX.hop) moves the visual itself; leave y alone then.
	if happy_t <= HAPPY_TIME - 0.45:
		vis.position = pos
	else:
		vis.position.x = pos.x
		vis.position.z = pos.z
	vis.rotation = rot
	vis.scale = sc


## When nothing is wrong, its nature shows. Returns [position, rotation,
## scale, yaw or null] (offsets from its resting pose; every machine alike).
func _nature_idle(pos: Vector3, rot: Vector3, sc: Vector3) -> Array:
	var yaw: Variant = null
	match str(creature.get("nature")):
		"greedy":
			var pl := _nearest_player(5.0)
			if pl:
				yaw = _yaw_to(pl)
				rot.x = -0.18 + sin(_t * 7.0) * 0.07
		"playful":
			if _nearest_player(5.0):
				# Bouncing about, with a spin now and then.
				pos.y += absf(sin(_t * 5.0)) * 0.12
				if fmod(_t, 5.0) < 0.6:
					yaw = _yaw + 0.5
		"sleepy":
			# Nods off, slowly, then jerks awake.
			var k := fmod(_t, 7.0)
			if k > 3.0:
				rot.x = minf(0.35, (k - 3.0) * 0.12)
				sc = Vector3(1.03, 0.94, 1.03)
		"grumpy":
			var pl := _nearest_player(3.5)
			if pl:
				yaw = _yaw_to(pl) + PI
				# A huffy little stamp.
				if fmod(_t, 2.4) < 0.25:
					pos.y += 0.04
		"brave":
			var pl := _nearest_player(9.0)
			if pl:
				yaw = _yaw_to(pl)
				rot.z = sin(_t * 1.3) * 0.12  # head tilt
	return [pos, rot, sc, yaw]


## The player closest to this creature within `within` m (any machine's
## copy; players are synced), or null.
func _nearest_player(within: float) -> Node3D:
	var best: Node3D = null
	var best_d := within
	for n in creature.get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		var d := pl.global_position.distance_to(creature.global_position)
		if d < best_d:
			best = pl
			best_d = d
	return best


func _station(pen: Node3D, kind: String) -> Node3D:
	if pen == null:
		return null
	for c in pen.get_children():
		if c.get("kind") == kind:
			return c
	return null


## The visual's yaw that faces `target` (models face -Z).
func _yaw_to(target: Node3D) -> float:
	if target == null:
		return _yaw
	var d := creature.to_local(target.global_position)
	if Vector2(d.x, d.z).length() < 0.05:
		return _yaw
	return atan2(-d.x, -d.z)
