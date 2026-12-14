extends Node3D
## The winch line: a rope hanging from a davit on the ship's port side, down to
## the ground or sea below, with a hook at the end ("RopeEnd"). E at the hook
## hauls a player (and whatever they carry) up to the deck; E at the davit on
## deck ("DeckHandle") slides them down. The rope moves with the ship and its
## end trails smoothly behind when the ship moves fast.
##
## Child "WinchLine" of the ship, made by attach() (one line in
## pelicarn_ship.gd _ready), which also adds the world's "Updrafts" builder.
##
## Co-op: the ride moves the player's own body, so it runs on that player's
## machine (scripts/player/glider.gd start_line). interact() runs on the host;
## for someone else's player it asks their machine with _net_ride.
## Looks: "Davit", "Rope", "RopeEnd/Hook" are placeholders the art pass can restyle.

const HandleScript := preload("res://scripts/ship/winch_handle.gd")
const UpdraftsScript := preload("res://scripts/world/updrafts.gd")

## Where the rope hangs from, in ship space (outside the hull, port side).
const TOP := Vector3(-10.8, 10.2, 10.0)
## Where a hauled-up player is set down on the deck (ship space).
const DECK_SPOT := Vector3(-6.3, 8.05, 11.6)
## Longest the rope gets (m).
const MAX_LENGTH := 120.0
## The hook hangs this far above the ground or the sea.
const HOOK_UP := 1.3
const WATER_LEVEL := 0.0

var _end: Vector3
var _ground_y: float = 0.0
## False while the rope hangs its full length in open sky (nothing to land on).
var _reaches: bool = true
var _frame: int = 0
var _ship: Node3D
var _rope: MeshInstance3D
var _hook: Node3D
var _snap: bool = true


## Adds the winch line to the ship and the updrafts to the world.
static func attach(ship: Node3D) -> void:
	if ship.has_node("WinchLine"):
		return
	var line := Node3D.new()
	line.set_script(load("res://scripts/ship/winch_line.gd"))
	line.name = "WinchLine"
	line.position = TOP
	ship.add_child(line)
	var world := ship.get_parent()
	if world and not world.has_node("Updrafts"):
		var ups := Node3D.new()
		ups.set_script(UpdraftsScript)
		ups.name = "Updrafts"
		world.add_child.call_deferred(ups)


func _ready() -> void:
	_ship = get_parent() as Node3D
	_build_davit()
	_rope = MeshInstance3D.new()
	_rope.name = "Rope"
	_rope.top_level = true
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	_rope.mesh = cyl
	_rope.material_override = _mat(Color(0.78, 0.66, 0.45), 0.0)
	add_child(_rope)
	_hook = Node3D.new()
	_hook.set_script(HandleScript)
	_hook.name = "RopeEnd"
	_hook.set("line", self)
	_hook.set("up", true)
	_hook.top_level = true
	add_child(_hook)
	_build_hook(_hook)
	var top_handle := Node3D.new()
	top_handle.set_script(HandleScript)
	top_handle.name = "DeckHandle"
	top_handle.set("line", self)
	top_handle.set("up", false)
	top_handle.position = Vector3(3.9, -1.2, 0.9)
	add_child(top_handle)
	FlightArt.dress_winch_line(self)  # art: davit, braided rope, hook (scripts/art/flight_art.gd)
	_end = global_position + Vector3.DOWN * 5.0


func _physics_process(delta: float) -> void:
	var top := global_position
	_frame += 1
	if _frame % 3 == 1 or _snap:
		_ground_y = _find_ground(top)
	var target := Vector3(top.x, minf(_ground_y + HOOK_UP, top.y - 1.0), top.z)
	if _snap or _end.distance_to(target) > 40.0:
		_end = target
		_snap = false
	else:
		_end = _end.lerp(target, 1.0 - exp(-4.0 * delta))
	if _end.y > top.y - 1.0:
		_end.y = top.y - 1.0
	_update_rope(top)


## Height of the ground or sea under the rope (or the rope's full length).
func _find_ground(top: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(top + Vector3.DOWN * 0.3, top + Vector3.DOWN * MAX_LENGTH)
	var hit := space.intersect_ray(ray)
	for i in 8:
		if hit.is_empty() or not _skip(hit.collider as Node):
			break
		ray.exclude = ray.exclude + [hit.rid]
		hit = space.intersect_ray(ray)
	if not hit.is_empty():
		_reaches = true
		return maxf((hit.position as Vector3).y, WATER_LEVEL)
	# Nothing below: the sea, or (high in the sky) the rope's full length.
	_reaches = top.y - MAX_LENGTH <= WATER_LEVEL
	return maxf(top.y - MAX_LENGTH, WATER_LEVEL)


## True when the hook hangs on ground or the sea (not mid-air at full length).
func reaches_ground() -> bool:
	return _reaches


## The rope looks past the ship itself, players and animals.
static func _skip(n: Node) -> bool:
	while n:
		if n.is_in_group("ship") or n.is_in_group("player") or n.is_in_group("creature") \
				or n.is_in_group("wildlife") or n.is_in_group("interactable"):
			return true
		n = n.get_parent()
	return false


func _update_rope(top: Vector3) -> void:
	var d := top - _end
	var l := maxf(d.length(), 0.05)
	var y := d / l
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.1:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	_rope.global_transform = Transform3D(Basis(x, y * l, z), (top + _end) * 0.5)
	_hook.global_position = _end
	_hook.global_rotation = Vector3(0.0, _ship.global_rotation.y if _ship else 0.0, 0.0)


# --- Used by the player's ride (glider.gd) ----------------------------------------

func length() -> float:
	return global_position.distance_to(_end)


## A point on the rope, s metres down from the top.
func point_at(s: float) -> Vector3:
	var l := length()
	if l < 0.01:
		return global_position
	return global_position.lerp(_end, clampf(s / l, 0.0, 1.0))


## Away from the ship, flat (the side the rope hangs on).
func outward() -> Vector3:
	var o := -global_basis.x
	o.y = 0.0
	return o.normalized()


func deck_spot() -> Vector3:
	return _ship.to_global(DECK_SPOT) if _ship else global_position


func end_position() -> Vector3:
	return _end


## Whether this player can use the hook (up) or the deck handle (down).
func can_ride(player: Node3D, up: bool) -> bool:
	if player == null or bool(player.get("riding")):
		return false
	var g := player.get_node_or_null("Glider")
	if g and g.has_method("on_line") and g.on_line():
		return false
	var aboard: bool = _ship != null and _ship.has_method("is_aboard") and _ship.is_aboard(player)
	if up:
		return not aboard and length() > 2.0 and absf(player.global_position.y - _end.y) < 3.5
	return aboard and length() > 4.0 and _reaches


## Aboard by the davit while the rope dangles in open sky: E says why not.
func too_high(player: Node3D) -> bool:
	if player == null or _reaches or bool(player.get("riding")):
		return false
	return _ship != null and _ship.has_method("is_aboard") and _ship.is_aboard(player)


## Runs on the host (interact). Starts the ride on the player's own machine.
func ride(player: Node3D, up: bool) -> void:
	if player.is_multiplayer_authority():
		_start_local(player, up)
	else:
		_net_ride.rpc_id(player.get_multiplayer_authority(), get_path_to(player), up)


@rpc("authority", "call_remote", "reliable")
func _net_ride(player_path: NodePath, up: bool) -> void:
	var player := get_node_or_null(player_path) as Node3D
	if player and player.is_multiplayer_authority():
		_start_local(player, up)


func _start_local(player: Node3D, up: bool) -> void:
	var g := player.get_node_or_null("Glider")
	if g and g.has_method("start_line"):
		g.start_line(self, up)


# --- Placeholder looks ------------------------------------------------------------

func _build_davit() -> void:
	var davit := Node3D.new()
	davit.name = "Davit"
	add_child(davit)
	var brass := _mat(Color(0.85, 0.62, 0.28), 0.6)
	var wood := _mat(Color(0.45, 0.3, 0.18), 0.0)
	# Post on the deck (deck top is 2.2 m below the rope top), arm out over the rail.
	_mesh(davit, "Post", _cyl(0.14, 2.6), wood, Vector3(3.6, -0.95, 0))
	_mesh(davit, "Arm", _box(Vector3(3.9, 0.18, 0.22)), wood, Vector3(1.75, 0.28, 0))
	var pulley := _mesh(davit, "Pulley", _torus(0.14, 0.24), brass, Vector3(0, 0.1, 0))
	pulley.rotation.x = PI / 2.0
	var drum := _mesh(davit, "Drum", _cyl(0.28, 0.6), brass, Vector3(3.6, -1.3, 0))
	drum.rotation.x = PI / 2.0
	var crank := _mesh(davit, "Crank", _torus(0.25, 0.32), brass, Vector3(3.6, -1.3, 0.38))
	crank.rotation.x = PI / 2.0


func _build_hook(hook: Node3D) -> void:
	var brass := _mat(Color(0.85, 0.62, 0.28), 0.6)
	var root := Node3D.new()
	root.name = "Hook"
	hook.add_child(root)
	_mesh(root, "Bar", _cyl(0.05, 0.7), brass, Vector3(0, 0, 0)).rotation.z = PI / 2.0
	_mesh(root, "Ring", _torus(0.16, 0.22), brass, Vector3(0, -0.25, 0))
	_mesh(root, "Weight", _cyl(0.12, 0.25), brass, Vector3(0, 0.2, 0))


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
	c.radial_segments = 10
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
