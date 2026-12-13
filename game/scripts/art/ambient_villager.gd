extends Node3D
## A decorative islander (made by ambient_island.gd): walks a loop of points,
## chats with a neighbour, fishes off a jetty or flies a kite. Not an NPC: no
## collision, no prompt, no name tag. Looks come from the shared NPC model and
## npc_look.gd, which reads the four fields below (as on a real NPC).
## Folk go indoors at night.

const NpcModel := preload("res://assets/characters/npc/npc.glb")
const Look := preload("res://scripts/art/ambient_villager_look.gd")

var display_name := "Villager"
var npc_id := ""
var coat_color := Color(0.3, 0.4, 0.6)
var hat_color := Color(0, 0, 0, 0)
var child := false

var life: Node3D
## Loop of [point (global), pause seconds, hidden while paused (indoors)].
var route: Array = []
## Seconds to wait before setting off the first time.
var wait := 0.0
## Stand facing this point and chat (Vector3) instead of walking.
var chat_with: Variant = null
var fishing := false
var kite := false
## Sitting on something (e.g. the jetty edge) instead of standing.
var sitting := false
## Clip the model should play (read by ambient_villager_look.gd).
var anim_request := "idle"
var anim_speed := 1.0

const WALK_SPEED := 1.15

var _model: Node3D
var _i := 0
var _pause := 0.0
var _t := 0.0
var _line: MeshInstance3D
var _bobber: Node3D
var _rod_tip: Node3D
var _kite: Node3D
var _hand: Node3D
var _bite := 0.0
var _started := false


func _ready() -> void:
	_model = NpcModel.instantiate()
	_model.name = "Model"
	_model.set_script(Look)
	_model.set("face_speaker", false)
	if child:
		_model.scale = Vector3.ONE * 0.72
	add_child(_model)
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 120.0
	_t = randf() * 10.0


func _play(clip: String, speed := 1.0) -> void:
	anim_request = clip
	anim_speed = speed


## Called on the first frame, after whoever made us has set the fields above.
func _start() -> void:
	_started = true
	_pause = wait
	if chat_with is Vector3:
		_face_point(chat_with)
	if fishing:
		_make_rod()
	if kite:
		_make_kite()


func _process(delta: float) -> void:
	if not _started:
		_start()
	_t += delta
	var h: float = life.hour if life else 12.0
	var indoors := h >= 21.5 or h < 6.5
	if fishing and (h >= 20.0 or h < 5.0):
		indoors = true
	if kite and (h >= 19.0 or h < 8.0):
		indoors = true
	if indoors:
		visible = false
		return
	if chat_with is Vector3:
		_do_chat(delta)
	elif fishing:
		_do_fish(delta)
	elif kite:
		_do_kite(delta)
	elif not route.is_empty():
		_do_route(delta)
	else:
		visible = true
		_play("sit" if sitting else "idle")


func _do_route(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		var leg: Array = route[(_i - 1 + route.size()) % route.size()]
		visible = not (leg[2] as bool)
		_play("idle")
		return
	visible = true
	var target: Vector3 = route[_i][0]
	var to := target - global_position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	if dist < 0.1:
		_pause = route[_i][1]
		_i = (_i + 1) % route.size()
		return
	var dir := flat / dist
	var step := minf(WALK_SPEED * delta, dist)
	var p := global_position + dir * step
	p.y = lerpf(global_position.y, target.y, minf(1.0, step / maxf(dist, 0.01)))
	global_position = p
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 7.0))
	_play("walk", WALK_SPEED / 1.15)


func _do_chat(delta: float) -> void:
	visible = true
	_pause -= delta
	if _pause <= 0.0:
		_pause = randf_range(1.5, 4.0)
		_play("talk" if randf() < 0.55 else "idle")


func _face_point(p: Vector3) -> void:
	var to := p - global_position if is_inside_tree() else p - position
	rotation.y = atan2(-to.x, -to.z)


# --- Fishing ---------------------------------------------------------------

func _make_rod() -> void:
	_hand = Node3D.new()
	_hand.position = Vector3(0.28, 1.05, -0.35)
	_hand.rotation = Vector3(deg_to_rad(-55), 0, 0)
	add_child(_hand)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.012
	rod.bottom_radius = 0.03
	rod.height = 2.6
	rod.radial_segments = 6
	rod.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = rod
	mi.material_override = ArtKit.material(Color("6b4426"), "wood")
	# Cylinder along Y; tilt it forward (towards -Z) from the hand.
	mi.position = Vector3(0, 1.3, 0)
	_hand.add_child(mi)
	_rod_tip = Node3D.new()
	_rod_tip.position = Vector3(0, 2.6, 0)
	_hand.add_child(_rod_tip)
	_bobber = Node3D.new()
	add_child(_bobber)
	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	ball.radial_segments = 10
	ball.rings = 5
	var red := MeshInstance3D.new()
	red.mesh = ball
	red.material_override = ArtKit.material(Color("e8402a"), "matte")
	_bobber.add_child(red)
	var cap := MeshInstance3D.new()
	cap.mesh = ball
	cap.scale = Vector3(0.8, 0.6, 0.8)
	cap.position.y = 0.07
	cap.material_override = ArtKit.material(Color("f6f1e4"), "matte")
	_bobber.add_child(cap)
	_line = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, 1.0)
	_line.mesh = box
	_line.material_override = ArtKit.material(Color("f6f1e4"), "canvas")
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_bite = randf_range(6, 14)


func _do_fish(delta: float) -> void:
	visible = true
	_bite -= delta
	var dip := 0.0
	if _bite < 0.0:
		# A nibble: the float jerks under and the fisher gets excited.
		dip = -0.12 * absf(sin(_t * 14.0))
		_play("talk", 1.3)
		if _bite < -1.6:
			_bite = randf_range(7, 16)
	else:
		_play("idle")
	var tip := _rod_tip.global_position
	var fwd := -global_transform.basis.z
	var bob := tip + fwd * 1.2
	bob.y = 0.02 + sin(_t * 1.6) * 0.04 + dip
	_bobber.global_position = bob
	_stretch(_line, tip, bob + Vector3.UP * 0.08)


func _stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(d, up).scaled_local(Vector3(1, 1, d.length())), (a + b) / 2.0)


# --- Kite ------------------------------------------------------------------

func _make_kite() -> void:
	_hand = Node3D.new()
	_hand.position = Vector3(0.25, 1.0 * (0.72 if child else 1.0), -0.25)
	add_child(_hand)
	_kite = Node3D.new()
	add_child(_kite)
	var diamond := PrismMesh.new()
	diamond.size = Vector3(1.1, 0.8, 0.05)
	var top := MeshInstance3D.new()
	top.mesh = diamond
	top.material_override = ArtKit.material(Color("ffd23a"), "canvas")
	top.position.y = 0.4
	_kite.add_child(top)
	var bottom := MeshInstance3D.new()
	var d2 := PrismMesh.new()
	d2.size = Vector3(1.1, 1.2, 0.05)
	bottom.mesh = d2
	bottom.material_override = ArtKit.material(Color("e8402a"), "canvas")
	bottom.position.y = -0.6
	bottom.rotation.z = PI
	_kite.add_child(bottom)
	# A tail of little bows.
	for i in 5:
		var bow := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.28, 0.12, 0.03)
		bow.mesh = bm
		bow.material_override = ArtKit.material([Color("2f9fb0"), Color("f27ab0"), Color("f6f1e4")][i % 3], "canvas")
		bow.position = Vector3(0, -1.4 - i * 0.45, 0)
		bow.name = "Bow%d" % i
		_kite.add_child(bow)
	_line = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, 1.0)
	_line.mesh = box
	_line.material_override = ArtKit.material(Color("f6f1e4"), "canvas")
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)


func _do_kite(_delta: float) -> void:
	visible = true
	_play("idle")
	var fwd := -global_transform.basis.z
	var side := global_transform.basis.x
	var k := global_position + fwd * 11.0 + Vector3.UP * (13.0 + sin(_t * 0.7) * 1.2) + side * sin(_t * 0.45) * 3.0
	_kite.global_position = k
	_kite.global_rotation = Vector3(0, rotation.y, sin(_t * 0.9) * 0.35)
	for i in 5:
		var bow := _kite.get_node("Bow%d" % i) as Node3D
		bow.position.x = sin(_t * 3.0 - i * 0.8) * 0.18 * i
	_stretch(_line, _hand.global_position, k + Vector3.DOWN * 0.3)
