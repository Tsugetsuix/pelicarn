class_name ReleaseMoment
extends Node
## Setting a healed patient free, as a short moment (push 1, item 21; about
## 8 s): the basket is set down and tips open, the animal steps out, stops,
## looks back at whoever let it go, calls with a few hearts, stretches its
## wings and then trots off to its own kind.
##
## Who does what:
## - The host gives every reward at once in `Creature._release` (archive,
##   reputation, keepsakes, achievements: exactly once, as before) and hands
##   the animal to Wildlife as a healthy wild one. `CreatureBrain.start_release`
##   puts that wild animal in state RELEASE and walks it through the beats
##   below (`release_t` counts up; the brain's net_state carries it, the
##   releaser's peer id, the basket spot and the way out).
## - This node (child "ReleaseMoment" of the freed animal) is looks only and
##   runs on every machine from that synced state: the basket prop, the
##   animal climbing out of it, the head tilt, hearts and call, the wing
##   stretch, and on the releaser's own machine a gentle camera turn and a
##   farewell wave (an emote, so everyone sees it).
## - Skipping: nothing is ever frozen. The releaser's E or jump, or every
##   player walking off (SKIP_RANGE), ends it early (host decides; a client
##   asks with `Net.request_skip_release`). Moving or looking around only
##   hands the camera back.
##
## Numbers are guesses until a playtest (keep the total within 6-10 s).

## Seconds from the start: the basket tips over (start, end).
const TIP_AT := 0.5
const TIP_END := 1.2
## It climbs out (start), and has stepped OUT_DIST m out of the basket by OUT_END.
const OUT_AT := 1.5
const OUT_END := 3.4
const OUT_DIST := 1.6
## Walking pace stepping out (m/s): careful little steps.
const OUT_SPEED := 0.95
## It turns and looks back at its rescuer, then calls (hearts) at CALL_AT.
const LOOK_AT := 3.5
const CALL_AT := 4.1
## The releaser waves goodbye (their own machine sends the emote).
const WAVE_AT := 4.4
## It stretches its wings (or hops twice), then the moment ends.
const WINGS_AT := 5.9
const DONE_AT := 7.6
## Every player further than this (m) from the animal: it ends at once.
const SKIP_RANGE := 14.0
## The basket is set down this far behind the animal (m), so that once it
## has tipped forward the animal sits inside it, near the closed end.
const BASKET_BACK := 0.45
## How far it creeps towards the open end before stepping out (m).
const PEEK := 0.3
## E / jump presses in the first moment don't count (the press that released it).
const INPUT_GRACE := 0.6
## The basket stays on the grass this long, then shrinks away.
const BASKET_LINGER := 16.0
## Camera: how far the releaser's view turns towards the animal (per second rate).
const CAM_RATE := 2.2
const CAM_PITCH_DEG := -14.0
## Looks from the side a little (rad off the line to the animal), so the
## player isn't in front of it, and comes in closer (m) while it frames.
const CAM_SIDE := 0.75
const CAM_CLOSER := 1.5

var creature: Node3D
var brain: Node
var _basket: Node3D = null
var _basket_tilt: Node3D = null
var _born_ms: int = 0
var _called: bool = false
var _waved: bool = false
var _winged: bool = false
var _framing: bool = true
var _skip_sent: bool = false
var _hopped: int = 0


## Adds the moment to a freed animal (every machine; once).
static func attach(animal: Node3D) -> Node:
	var old := animal.get_node_or_null("ReleaseMoment")
	if old:
		return old
	var m: Node = load("res://scripts/creatures/release_moment.gd").new()
	m.name = "ReleaseMoment"
	animal.add_child(m)
	return m


func _ready() -> void:
	creature = get_parent() as Node3D
	brain = creature.get("brain")
	_born_ms = Time.get_ticks_msec()
	_build_basket()


func _exit_tree() -> void:
	_let_basket_go()


func _t() -> float:
	return float(brain.get("release_t")) if brain else DONE_AT


func _active() -> bool:
	return brain != null and is_instance_valid(creature) and creature.is_inside_tree() \
		and int(brain.get("state")) == CreatureBrain.S.RELEASE


func _process(delta: float) -> void:
	if not _active():
		_let_basket_go()
		queue_free()
		return
	var t := _t()
	_animate_basket(t)
	_pose_animal(t)
	if t >= CALL_AT and not _called:
		_called = true
		if brain.has_method("_hello_fx"):
			brain.call("_hello_fx")
	if t >= WINGS_AT and not _winged:
		_winged = true
		_stretch_wings()
	if _is_releaser():
		if t >= WAVE_AT and not _waved:
			_waved = true
			var social := get_node_or_null("/root/Social")
			if social and social.has_method("send_emote"):
				social.call("send_emote", "wave")
		_frame_camera(delta, t)


## True on the machine of the player who let it go.
func _is_releaser() -> bool:
	var net := get_node_or_null("/root/Net")
	var me: int = net.local_peer_id() if net else 1
	return int(brain.get("release_peer")) == me


# --- The basket -------------------------------------------------------------------

## A wicker carrier lying where the animal was let go (small animals); a crate
## with a front flap for medium ones; nothing for the biggest (cart, halter).
func _build_basket() -> void:
	var kind := str(creature.call("size")) if creature.has_method("size") else "small"
	if kind != "small" and kind != "medium":
		return
	var world := creature.get_parent()
	if world == null:
		return
	_basket = Node3D.new()
	_basket.name = "ReleaseBasket"
	_basket.add_to_group("no_toon")
	world.add_child(_basket)
	var spot: Vector3 = brain.get("release_spot")
	var dir := float(brain.get("release_dir"))
	var out := Vector3(-sin(dir), 0.0, -cos(dir))
	_basket.global_position = spot - out * BASKET_BACK
	_basket.global_rotation = Vector3(0.0, dir, 0.0)
	# Tilts about its front bottom edge (the mouth faces -Z, the way out).
	var pivot := Node3D.new()
	pivot.name = "Tilt"
	pivot.position = Vector3(0, 0, -0.3)
	_basket.add_child(pivot)
	_basket_tilt = pivot
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0, 0.3)
	pivot.add_child(body)
	if kind == "small":
		_wicker_basket(body)
	else:
		_open_crate(body)


func _mat(c: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## An upright wicker tub with a fleece lining, woven bands and leather straps.
func _wicker_basket(body: Node3D) -> void:
	var wicker := _mat(Color(0.78, 0.58, 0.32))
	var band := _mat(Color(0.6, 0.41, 0.2))
	var leather := _mat(Color(0.45, 0.25, 0.12), 0.7)
	var brass := _mat(Color(0.86, 0.66, 0.3), 0.35)
	brass.metallic = 0.6
	var fleece := _mat(Color(0.96, 0.92, 0.84), 1.0)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.36
	tube.bottom_radius = 0.31
	tube.height = 0.5
	tube.cap_top = false
	tube.radial_segments = 20
	_mesh(body, "Wicker", tube, wicker, Vector3(0, 0.25, 0))
	# The inside, a touch smaller, in fleece (seen once it lies on its side).
	var lining := CylinderMesh.new()
	lining.top_radius = 0.33
	lining.bottom_radius = 0.28
	lining.height = 0.47
	lining.cap_top = false
	lining.flip_faces = true
	lining.radial_segments = 20
	_mesh(body, "Fleece", lining, fleece, Vector3(0, 0.26, 0))
	for y: float in [0.08, 0.25, 0.42]:
		var ring := TorusMesh.new()
		var r := lerpf(0.315, 0.362, y / 0.5)
		ring.inner_radius = r - 0.012
		ring.outer_radius = r + 0.022
		ring.rings = 20
		_mesh(body, "Band", ring, band, Vector3(0, y, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.34
	rim.outer_radius = 0.39
	rim.rings = 20
	_mesh(body, "Rim", rim, band, Vector3(0, 0.5, 0))
	for sx: float in [-1.0, 1.0]:
		var strap := BoxMesh.new()
		strap.size = Vector3(0.07, 0.52, 0.03)
		var s := _mesh(body, "Strap", strap, leather, Vector3(sx * 0.33, 0.26, 0))
		s.rotation.y = PI * 0.5
		var stud := SphereMesh.new()
		stud.radius = 0.028
		stud.height = 0.056
		_mesh(body, "Stud", stud, brass, Vector3(sx * 0.35, 0.4, 0))


## An open wooden crate; its front wall falls open as it tips.
func _open_crate(body: Node3D) -> void:
	var wood := _mat(Color(0.62, 0.43, 0.24))
	for part: Array in [[Vector3(0, 0.05, 0), Vector3(0.8, 0.1, 0.8)], [Vector3(0, 0.25, 0.38), Vector3(0.8, 0.4, 0.05)],
			[Vector3(0.38, 0.25, 0), Vector3(0.05, 0.4, 0.8)], [Vector3(-0.38, 0.25, 0), Vector3(0.05, 0.4, 0.8)]]:
		var b := BoxMesh.new()
		b.size = part[1]
		_mesh(body, "Board", b, wood, part[0])


func _mesh(parent: Node3D, n: String, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## Set down with a little bounce, then tipped forward onto its side so the
## mouth faces the way out (rotation about its front bottom edge).
func _animate_basket(t: float) -> void:
	if _basket_tilt == null or not is_instance_valid(_basket_tilt):
		return
	var e := _tip(t)
	var settle := sin(clampf((t - TIP_END) / 0.35, 0.0, 1.0) * PI) * 0.08
	_basket_tilt.rotation.x = -(PI * 0.5) * e + settle
	# Before tipping: lowered the last few centimetres onto the grass.
	var drop := clampf(t / TIP_AT, 0.0, 1.0)
	_basket_tilt.position.y = (1.0 - drop) * 0.12


## 0..1 how far the basket has tipped over (eased).
func _tip(t: float) -> float:
	var k := clampf((t - TIP_AT) / (TIP_END - TIP_AT), 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


## Leaves the basket behind for a while, then lets it shrink away.
func _let_basket_go() -> void:
	if _basket == null or not is_instance_valid(_basket):
		return
	var b := _basket
	_basket = null
	if not b.is_inside_tree():
		b.queue_free()
		return
	var left := maxf(0.5, BASKET_LINGER - float(Time.get_ticks_msec() - _born_ms) / 1000.0)
	var tw := b.create_tween()
	tw.tween_interval(left)
	tw.tween_property(b, "scale", Vector3.ONE * 0.01, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.queue_free)


# --- The animal (offsets on its Animal visual) -------------------------------------

func _pose_animal(t: float) -> void:
	var vis := creature.get("body_visual") as Node3D
	if vis == null:
		return
	if t < OUT_AT:
		# Still inside: tucked low and a little small, peeking over the rim.
		# Upright: sunk in the basket (it sits behind us); it tips forward
		# with the basket and ends up lying in it, by the open end.
		var e := _tip(t) if _basket else 1.0
		vis.position.y -= 0.16 * (1.0 - e)
		# Once on its side, it creeps to the open end and peeks out.
		var peek := clampf((t - TIP_END) / (OUT_AT - TIP_END), 0.0, 1.0) * PEEK
		vis.position.z = _rest_z() + (BASKET_BACK * (1.0 - e) - peek if _basket else 0.0)
		vis.scale = Vector3.ONE * 0.86
		vis.rotation.x = -0.5 * sin(e * PI) * 0.5
	elif t < OUT_AT + 0.6:
		# Clambering out: a careful stretch upwards.
		var k := (t - OUT_AT) / 0.6
		vis.position.z = _rest_z() - (PEEK * (1.0 - k) if _basket else 0.0)
		vis.scale = Vector3(0.86 + 0.14 * k, 0.86 + 0.18 * sin(k * PI) * 0.6 + 0.14 * k, 0.86 + 0.14 * k)
		vis.rotation.x = -0.15 * sin(k * PI)
	elif t >= LOOK_AT and t < WINGS_AT:
		# Looking back: a curious head tilt.
		var k := t - LOOK_AT
		vis.rotation.z = sin(k * 2.4) * 0.16 * minf(1.0, k * 2.0)
		vis.rotation.x = -0.06
	elif t >= WINGS_AT:
		var k := clampf((t - WINGS_AT) / (DONE_AT - WINGS_AT), 0.0, 1.0)
		if not _has_anim("fly"):
			# Wings out: a wide, proud stretch (no flying clip).
			var s := sin(clampf(k * 1.6, 0.0, 1.0) * PI)
			vis.scale = Vector3(1.0 + 0.22 * s, 1.0 + 0.08 * s, 1.0)
			vis.rotation.x = -0.18 * s


func _rest_z() -> float:
	var rest: Variant = creature.get("_rest_pos")
	return (rest as Vector3).z if rest is Vector3 else 0.0


func _stretch_wings() -> void:
	var vis := creature.get("body_visual") as Node3D
	if vis:
		InteractFX.hop(vis, 0.22, 0.4)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("heart_chime", creature.global_position, -6.0)


func _has_anim(n: String) -> bool:
	var a: Variant = creature.get("anim")
	return a != null and (a as AnimationPlayer).has_animation(n)


# --- The releaser's view and skipping ------------------------------------------------

## Turns this machine's camera gently so the animal and the player are both
## in view (from behind the player's shoulder), until the player moves or
## looks around themselves.
func _frame_camera(delta: float, t: float) -> void:
	if not _framing or t > WINGS_AT + 1.0:
		return
	var net := get_node_or_null("/root/Net")
	var pl: Node3D = net.local_player() if net else null
	if pl == null or not pl.is_inside_tree() or bool(pl.get("first_person")):
		return
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mv.length() > 0.3:
		_framing = false  # walking away hands the camera back
		return
	var pivot := pl.get("camera_pivot") as Node3D
	if pivot == null:
		return
	var to := creature.global_position - pl.global_position
	to.y = 0.0
	if to.length() < 0.3:
		return
	var want_yaw := atan2(-to.x, -to.z) + CAM_SIDE
	var rot := pivot.global_rotation
	var k := 1.0 - exp(-CAM_RATE * delta)
	rot.y = lerp_angle(rot.y, want_yaw, k)
	rot.x = lerpf(rot.x, deg_to_rad(CAM_PITCH_DEG), k)
	pivot.global_rotation = rot
	# Closer in (CameraFeel sets this every frame; we run after it, and it
	# goes back by itself once we stop).
	pl.set("cam_distance_extra", minf(float(pl.get("cam_distance_extra")), -CAM_CLOSER))


func _input(event: InputEvent) -> void:
	if not _active() or not _is_releaser():
		return
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 4.0:
		_framing = false
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5 \
			and (event as InputEventJoypadMotion).axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		_framing = false
	if float(Time.get_ticks_msec() - _born_ms) / 1000.0 < INPUT_GRACE:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		_framing = false
		skip()


## Ends the moment early (the animal trots off at once). Host decides.
func skip() -> void:
	if _skip_sent:
		return
	_skip_sent = true
	if multiplayer.is_server():
		brain.call("skip_release")
		return
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("request_skip_release"):
		net.request_skip_release(creature)
