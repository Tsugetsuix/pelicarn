extends Node3D
## A tossed treat (F). Flies in a little arc, lands, and waits for a hungry
## creature: burrowers, runners and climbers come running, hoppers only peck
## when it's close, and a creature that is eating can be picked up.
##
## Treats are free; each player can toss one every TOSS_COOLDOWN seconds.
##
## Co-op: the host tosses (clients ask through `Net.request_toss`) and lists
## the live treats in the "treats" section (`net_list` / `net_apply`), so
## everyone sees the same treats fly and get eaten.

const TOSS_COOLDOWN := 1.5
## How far ahead of the player the treat lands (m).
const TOSS_DISTANCE := 4.5
const FLIGHT_TIME := 0.6
## Uneaten treats crumble away after this many seconds.
const LIFETIME := 30.0
## Most treats lying around at once (oldest go first).
const MAX_TREATS := 6

static var _next_id: int = 1

var net_id: int = 0
var from_pos: Vector3
var land_pos: Vector3
var landed: bool = false
## The creature eating (or heading for) it, or null.
var eater: Node3D = null
var eating: bool = false
var _age: float = 0.0
var _eat_time: float = 1.0
var _eat_t: float = 0.0
var _mesh: Node3D


## Host: `player` tosses a treat ahead of them. Returns the treat, or null
## (cooldown, carrying something, or not on the host).
static func toss_for(player: Node3D) -> Node3D:
	if player == null or not player.is_inside_tree() or not player.multiplayer.is_server():
		return null
	var now := Time.get_ticks_msec() / 1000.0
	if float(player.get_meta("toss_ready_at", 0.0)) > now:
		return null
	if player.get("carried") != null:
		return null
	player.set_meta("toss_ready_at", now + TOSS_COOLDOWN)
	var visual := player.get_node_or_null("Visual") as Node3D
	var basis_src: Node3D = visual if visual else player
	var forward := -basis_src.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var start := player.global_position + Vector3.UP * 1.2 + forward * 0.4
	var ahead := player.global_position + forward * TOSS_DISTANCE
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 3.0, ahead + Vector3.DOWN * 8.0)
	var excl: Array[RID] = []
	for group in ["player", "creature"]:
		for n in player.get_tree().get_nodes_in_group(group):
			if n is CollisionObject3D:
				excl.append((n as CollisionObject3D).get_rid())
	q.exclude = excl
	var hit := space.intersect_ray(q)
	var land := Vector3(ahead.x, -0.4, ahead.z)
	if not hit.is_empty():
		land = hit.position
	var t: Node3D = (load("res://scripts/creatures/treat.gd") as GDScript).new()
	t.set("net_id", _next_id)
	_next_id += 1
	t.set_meta("tossed_by", player)
	var world: Node = player.get_tree().current_scene if player.get_tree().current_scene else player.get_parent()
	world.add_child(t)
	t.call("launch", start, land)
	var audio := player.get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("toss_whoosh", start)
	# Too many lying around: the oldest crumbles.
	var all := player.get_tree().get_nodes_in_group("treat")
	if all.size() > MAX_TREATS:
		(all[0] as Node).queue_free()
	return t


func _ready() -> void:
	add_to_group("treat")
	name = "Treat%d" % net_id
	_mesh = Node3D.new()
	add_child(_mesh)
	var biscuit := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.11
	cyl.height = 0.06
	biscuit.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.55, 0.28)
	mat.roughness = 0.9
	biscuit.material_override = mat
	biscuit.position.y = 0.03
	_mesh.add_child(biscuit)
	var crumb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.04
	sph.height = 0.07
	crumb.mesh = sph
	var berry := StandardMaterial3D.new()
	berry.albedo_color = Color(0.85, 0.2, 0.3)
	crumb.material_override = berry
	crumb.position = Vector3(0.02, 0.07, 0.0)
	_mesh.add_child(crumb)


## Flies from `start` to `land` in an arc (every machine runs the same arc).
func launch(start: Vector3, land: Vector3) -> void:
	from_pos = start
	land_pos = land
	global_position = start
	var tw := create_tween()
	tw.tween_method(_arc, 0.0, 1.0, FLIGHT_TIME)
	tw.tween_callback(_on_landed)


func _arc(k: float) -> void:
	var p := from_pos.lerp(land_pos, k)
	p.y += sin(PI * k) * 1.4
	global_position = p
	_mesh.rotation.x = k * TAU


func _on_landed() -> void:
	global_position = land_pos
	_mesh.rotation = Vector3.ZERO
	var audio := get_node_or_null("/root/Audio")
	if land_pos.y < 0.0:
		# Into the sea: plop.
		if audio:
			audio.play_sfx("splash_in", land_pos, -6.0)
		var tw := create_tween()
		tw.tween_property(self, "global_position", land_pos + Vector3.DOWN * 0.6, 0.8)
		tw.tween_callback(queue_free)
		return
	landed = true
	InteractFX.squash([_mesh] as Array[Node3D], Vector3(1.3, 0.6, 1.3), 0.25)
	if audio:
		audio.play_sfx("food_plop", global_position, -4.0)


## A creature starts eating (host; clients see it through the section).
func start_eating(seconds: float) -> void:
	eating = true
	_eat_time = maxf(seconds, 0.1)
	_eat_t = 0.0


func stop_eating() -> void:
	eating = false
	_mesh.scale = Vector3.ONE


func _process(delta: float) -> void:
	if eating:
		_eat_t += delta
		var k := clampf(1.0 - _eat_t / _eat_time, 0.15, 1.0)
		_mesh.scale = Vector3(k, 1.0, k)
		_mesh.position.y = absf(sin(_eat_t * 9.0)) * 0.02
	if not multiplayer.is_server():
		return
	_age += delta
	if _age > LIFETIME and not eating:
		queue_free()


# --- Co-op ------------------------------------------------------------------------

## Host: every live treat as [id, from, land, eating].
static func net_list(tree: SceneTree) -> Array:
	var out: Array = []
	for n in tree.get_nodes_in_group("treat"):
		if n.is_queued_for_deletion():
			continue
		var f: Vector3 = n.get("from_pos")
		var l: Vector3 = n.get("land_pos")
		out.append([int(n.get("net_id")), [snappedf(f.x, 0.01), snappedf(f.y, 0.01), snappedf(f.z, 0.01)],
			[snappedf(l.x, 0.01), snappedf(l.y, 0.01), snappedf(l.z, 0.01)], bool(n.get("eating"))])
	return out


## Client: make the treats here match the host's list.
static func net_apply(tree: SceneTree, world: Node, list: Array) -> void:
	var mine: Dictionary = {}
	for n in tree.get_nodes_in_group("treat"):
		mine[int(n.get("net_id"))] = n
	var keep: Dictionary = {}
	for r in list:
		var rec: Array = r
		var id := int(rec[0])
		keep[id] = true
		var t: Node3D = mine.get(id)
		if t == null:
			t = (load("res://scripts/creatures/treat.gd") as GDScript).new()
			t.set("net_id", id)
			world.add_child(t)
			var f: Array = rec[1]
			var l: Array = rec[2]
			t.call("launch", Vector3(float(f[0]), float(f[1]), float(f[2])), Vector3(float(l[0]), float(l[1]), float(l[2])))
		var eat := bool(rec[3])
		if eat and not bool(t.get("eating")):
			t.call("start_eating", 6.0)
		elif not eat and bool(t.get("eating")):
			t.call("stop_eating")
	for id in mine:
		if not keep.has(id) and is_instance_valid(mine[id]):
			(mine[id] as Node).queue_free()
