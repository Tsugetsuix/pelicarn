extends Node3D
## A rope ladder hanging over the ship's side (round 6, item 7 "quick way back
## aboard"): from a bracket on the deck rail straight down to the sea or the
## ground. E at its foot ("E: Climb aboard", from the water or standing) takes
## the player up and over the rail onto the deck. Two of them, port and
## starboard, made by attach() (one line in pelicarn_ship.gd _ready), which
## also adds the invisible side guards (RailGuards) beside the pens and cabins.
## While the ship is not docked the ladders are pulled up (hidden, not usable).
##
## The climb is the winch line's scripted ride (glider.gd start_line/line_step):
## this node offers the same small API (length, point_at, outward, deck_spot).
## Co-op: interact() runs on the host; the ride moves the player's own body, so
## the host asks that player's machine with _net_climb (like WinchLine._net_ride).
## Every machine works out the rope's length and visibility itself.
##
## For the art thread: nodes LadderPort/LadderStarboard with "Bracket" (on the
## rail), "Ladder" (RopeL, RopeR, Rungs multimesh) and "Foot" (the E target).

const FootScript := preload("res://scripts/ship/ladder_foot.gd")
const WinchLineScript := preload("res://scripts/ship/winch_line.gd")

## Ship-local z of both ladders (open deck forward of the pens, clear of the
## hammock and the salvage winch).
const Z := 2.0
## Ship-local x where the ladder hangs (outside the hull, which is ~8.4 wide here).
const X_OUT := 9.0
## Ship-local height of the ladder's top (just above the rail top at 9.2).
const TOP_Y := 9.5
## Where a climber is set down on the deck (ship-local x; same z).
const DECK_X := 6.2
const DECK_Y := 8.05
## The climb's "hook" point sits this far above the ground or the sea
## (glider.gd HOOK_UP: the feet end up at the bottom).
const HOOK_UP := 1.3
const WATER_LEVEL := 0.0
## Longest the ladder gets (m below the top).
const MAX_LENGTH := 40.0
## Rung spacing and ladder width (m).
const RUNG_STEP := 0.4
const HALF_WIDTH := 0.32

## Invisible guards along the rails (ship-local z range) where crates, the pump,
## the broom rack and cabin bunks are steps a player could hop the rail from
## (the round 6 video: over the side behind the pens). Height above the deck.
const GUARD_Z := Vector2(9.5, 42.5)
const GUARD_H := 2.8

## +1 starboard, -1 port.
var side: float = 1.0
## Tells glider.gd this is a ladder, not the winch line.
var is_ladder: bool = true

var _ship: Node3D
var _bracket: Node3D
var _ladder: Node3D
var _rope_l: MeshInstance3D
var _rope_r: MeshInstance3D
var _rungs: MultiMeshInstance3D
var _foot: Node3D
## Ground (or sea) height under the ladder, world y.
var _ground_y: float = 0.0
var _frame: int = 0
var _shown_len: float = -1.0
var _down: bool = true


## Adds both ladders and the rail guards to the ship.
static func attach(ship: Node3D) -> void:
	for s in [-1.0, 1.0]:
		var n := "LadderPort" if s < 0.0 else "LadderStarboard"
		if ship.has_node(n):
			continue
		var l := Node3D.new()
		l.set_script(load("res://scripts/ship/boarding_ladder.gd"))
		l.name = n
		l.set("side", s)
		l.position = Vector3(s * X_OUT, TOP_Y, Z)
		l.rotation.y = 0.0
		ship.add_child(l)
	_add_guards(ship)


static func _add_guards(ship: Node3D) -> void:
	if ship.has_node("RailGuards"):
		return
	var body := StaticBody3D.new()
	body.name = "RailGuards"
	ship.add_child(body)
	for s in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		cs.name = "Guard" + ("L" if s < 0.0 else "R")
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, GUARD_H, GUARD_Z.y - GUARD_Z.x)
		cs.shape = box
		cs.position = Vector3(s * 7.85, 8.0 + GUARD_H * 0.5, (GUARD_Z.x + GUARD_Z.y) * 0.5)
		body.add_child(cs)


func _ready() -> void:
	_ship = get_parent() as Node3D
	_build_looks()
	_foot = Node3D.new()
	_foot.set_script(FootScript)
	_foot.name = "Foot"
	_foot.set("ladder", self)
	_foot.top_level = true
	add_child(_foot)
	_build_foot_look(_foot)
	_ground_y = _find_ground()
	_update_ladder()


func _physics_process(_delta: float) -> void:
	var down := is_down()
	if down != _down:
		_down = down
		visible = down
	if not down:
		return
	_frame += 1
	if _frame % 6 == 1:
		_ground_y = _find_ground()
	_update_ladder()


## True while the ladder hangs down (the ship is docked).
func is_down() -> bool:
	if _ship == null:
		return false
	if bool(_ship.get("traveling")):
		return false
	if _ship.has_method("is_flying_free") and _ship.is_flying_free():
		return false
	return true


func _find_ground() -> float:
	var top := global_position
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(top + Vector3.DOWN * 0.3, top + Vector3.DOWN * MAX_LENGTH)
	var hit := space.intersect_ray(ray)
	for i in 8:
		if hit.is_empty() or not WinchLineScript._skip(hit.collider as Node):
			break
		ray.exclude = ray.exclude + [hit.rid]
		hit = space.intersect_ray(ray)
	if not hit.is_empty():
		return maxf((hit.position as Vector3).y, WATER_LEVEL)
	return maxf(top.y - MAX_LENGTH, WATER_LEVEL)


## Bottom of the visible ladder (dips a little into the sea), world space.
func bottom() -> Vector3:
	var top := global_position
	var y := _ground_y - (0.3 if _ground_y <= WATER_LEVEL + 0.01 else 0.0)
	return Vector3(top.x, minf(y, top.y - 1.0), top.z)


func _update_ladder() -> void:
	var hang := global_position.y - bottom().y
	_foot.global_position = end_position() + outward() * 0.35 + Vector3.DOWN * 0.6
	_foot.global_rotation = Vector3(0.0, global_rotation.y, 0.0)
	if absf(hang - _shown_len) < 0.05:
		return
	_shown_len = hang
	for r in [_rope_l, _rope_r]:
		(r as MeshInstance3D).scale = Vector3(1.0, hang, 1.0)
		(r as MeshInstance3D).position.y = -hang * 0.5
	var count := maxi(int(hang / RUNG_STEP), 1)
	_rungs.multimesh.instance_count = count
	for i in count:
		var t := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, -0.25 - i * RUNG_STEP, 0.0))
		_rungs.multimesh.set_instance_transform(i, t)


# --- The climb's API (same as winch_line.gd, used by glider.gd) --------------------

## Where the climb starts: HOOK_UP above the ground or sea (world).
func end_position() -> Vector3:
	var top := global_position
	return Vector3(top.x, minf(_ground_y + HOOK_UP, top.y - 1.0), top.z)


func length() -> float:
	return global_position.distance_to(end_position())


func point_at(s: float) -> Vector3:
	var l := length()
	if l < 0.01:
		return global_position
	return global_position.lerp(end_position(), clampf(s / l, 0.0, 1.0))


## Away from the ship, flat.
func outward() -> Vector3:
	var o := global_basis.x * side
	o.y = 0.0
	return o.normalized()


func deck_spot() -> Vector3:
	return _ship.to_global(Vector3(side * DECK_X, DECK_Y, Z)) if _ship else global_position


## Whether this player can climb it now.
func can_climb(player: Node3D) -> bool:
	if player == null or not is_down() or bool(player.get("riding")):
		return false
	var g := player.get_node_or_null("Glider")
	if g and g.has_method("on_line") and g.on_line():
		return false
	if _ship and _ship.has_method("is_aboard") and _ship.is_aboard(player):
		return false
	return absf(player.global_position.y - end_position().y) < 4.0


## Runs on the host (interact). Starts the climb on the player's own machine.
func climb(player: Node3D) -> void:
	if not can_climb(player):
		return
	if player.is_multiplayer_authority():
		_start_local(player)
	else:
		_net_climb.rpc_id(player.get_multiplayer_authority(), get_path_to(player))


@rpc("authority", "call_remote", "reliable")
func _net_climb(player_path: NodePath) -> void:
	var player := get_node_or_null(player_path) as Node3D
	if player and player.is_multiplayer_authority():
		_start_local(player)


func _start_local(player: Node3D) -> void:
	var g := player.get_node_or_null("Glider")
	if g and g.has_method("start_line"):
		g.start_line(self, true)


# --- Placeholder looks ---------------------------------------------------------------

func _build_looks() -> void:
	var rope_mat := _mat(Color(0.78, 0.66, 0.45), 0.0)
	var wood := _mat(Color(0.52, 0.34, 0.2), 0.0)
	var brass := _mat(Color(0.85, 0.62, 0.28), 0.6)
	# Bracket: an arm from the rail top out to the ladder, two hooks.
	_bracket = Node3D.new()
	_bracket.name = "Bracket"
	add_child(_bracket)
	var arm_len := X_OUT - 7.85
	_mesh(_bracket, "Arm", _box(Vector3(arm_len + 0.2, 0.12, HALF_WIDTH * 2.0 + 0.2)), wood,
			Vector3(-side * arm_len * 0.5, -0.25, 0.0))
	for zz in [-HALF_WIDTH, HALF_WIDTH]:
		_mesh(_bracket, "Hook", _box(Vector3(0.08, 0.3, 0.08)), brass, Vector3(0.0, -0.1, zz))
	# Ladder: two ropes and the rungs.
	_ladder = Node3D.new()
	_ladder.name = "Ladder"
	add_child(_ladder)
	_rope_l = _mesh(_ladder, "RopeL", _cyl(0.035, 1.0), rope_mat, Vector3(0.0, -0.5, -HALF_WIDTH))
	_rope_r = _mesh(_ladder, "RopeR", _cyl(0.035, 1.0), rope_mat, Vector3(0.0, -0.5, HALF_WIDTH))
	_rungs = MultiMeshInstance3D.new()
	_rungs.name = "Rungs"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _cyl(0.045, HALF_WIDTH * 2.0 + 0.1)
	_rungs.multimesh = mm
	_rungs.material_override = wood
	_ladder.add_child(_rungs)  # each rung is turned to lie along z in _update_ladder


func _build_foot_look(foot: Node3D) -> void:
	# A brass ring on a float at the bottom, easy to spot from the water.
	var float_mat := _mat(Color(0.86, 0.3, 0.22), 0.0)
	var f := _mesh(foot, "Float", _torus(0.16, 0.3), float_mat, Vector3(0.0, 0.35, 0.0))
	f.rotation.x = PI / 2.0


func _mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 16
	t.ring_segments = 8
	return t


func _mat(c: Color, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.45 if metal > 0.0 else 0.85
	return m
