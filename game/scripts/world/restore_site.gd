extends Node3D
## One damaged habitat patch (built by the Restoration autoload on every
## machine, from positions the host worked out). Looks only: it reads the
## shared state in Restoration and shows it. The things you press E on are
## RestoreSpot children ("Hole<n>", "Block"); wreckage pieces are care items.
##
## Nodes for the art pass: "Scar" (a Decal of bare ground), "Dead" (stumps or
## a dry bed), "Bloom" (flowers and bushes shown once mended), "Water" (the
## pool that fills when a block is moved).

const PROPS := "res://assets/props/%s.glb"
## Saplings that grow in planted holes, by plant.
const SAPLING := {"palm": "palm_b", "cactus": "cactus_round", "pine": "pine_snow_small", "reed": "reeds_clump",
	"cloudbloom": "flowers_b", "oak": "bush_a", "apple": "bush_berry", "hawthorn": "bush_b"}

@export var site_id: String = ""
## Global points from the host: pieces / holes / the block.
var spots: Array = []
var info: Dictionary = {}

var _scar: Decal
var _bloom: Node3D
var _water: MeshInstance3D
var _block: Node3D
var _block_home: Vector3
var _holes: Array = []
var _shown_done: int = -1
var _nudge: float = 0.0
var _tick: float = 0.0


func _ready() -> void:
	info = RestoreDB.site(site_id)
	add_to_group("restore_site")
	_build()
	_place_on_ground.call_deferred()


func _rest() -> Node:
	return get_node_or_null("/root/Restoration")


func _build() -> void:
	var kind := str(info.get("kind", "wreckage"))
	_scar = Decal.new()
	_scar.name = "Scar"
	_scar.size = Vector3(11, 6, 11)
	_scar.texture_albedo = _blotch(Color(0.36, 0.27, 0.18, 0.9) if kind != "blocked" else Color(0.5, 0.42, 0.3, 0.9))
	_scar.upper_fade = 0.3
	_scar.lower_fade = 0.3
	add_child(_scar)
	var dead := Node3D.new()
	dead.name = "Dead"
	add_child(dead)
	_bloom = Node3D.new()
	_bloom.name = "Bloom"
	add_child(_bloom)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(site_id)
	match kind:
		"trampled":
			for i in 2:
				_prop(dead, "stump", Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)), rng.randf() * TAU, 0.8)
			for i in spots.size():
				var hole := RestoreSpot.new()
				hole.name = "Hole%d" % i
				hole.role = "hole"
				hole.key = site_id
				hole.index = i
				add_child(hole)
				hole.global_position = spots[i]
				var mound := MeshInstance3D.new()
				mound.name = "Mound"
				var s := SphereMesh.new()
				s.radius = 0.55
				s.height = 0.4
				mound.mesh = s
				mound.material_override = _mat(Color(0.3, 0.2, 0.12))
				hole.add_child(mound)
				var stake := MeshInstance3D.new()
				stake.name = "Stake"
				var post := CylinderMesh.new()
				post.top_radius = 0.03
				post.bottom_radius = 0.04
				post.height = 0.9
				stake.mesh = post
				stake.material_override = _mat(Color(0.62, 0.46, 0.28))
				stake.position = Vector3(0.35, 0.45, 0)
				hole.add_child(stake)
				var sap := _prop(hole, str(SAPLING.get(str(info.get("plant", "oak")), "bush_a")), Vector3.ZERO, rng.randf() * TAU, 0.55)
				if sap:
					sap.name = "Sapling"
					sap.visible = false
				_holes.append(hole)
		"blocked":
			_water = MeshInstance3D.new()
			_water.name = "Water"
			var cyl := CylinderMesh.new()
			cyl.top_radius = 3.2
			cyl.bottom_radius = 3.0
			cyl.height = 0.1
			_water.mesh = cyl
			var wm := _mat(Color(0.3, 0.55, 0.7, 0.85))
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = 0.1
			_water.material_override = wm
			_water.position = Vector3(0, 0.05, 2.5)
			add_child(_water)
			var block := RestoreSpot.new()
			block.name = "Block"
			block.role = "block"
			block.key = site_id
			add_child(block)
			_block = block
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(4.0, 1.1, 1.3)
			shape.shape = box
			shape.position = Vector3(0, 0.55, 0)
			block.add_child(shape)
			if str(info.get("look", "log")) == "rocks":
				_prop(block, "rock_medium_a", Vector3(-1.1, 0, 0), 0.4, 0.7)
				_prop(block, "rock_medium_b", Vector3(0.9, 0, 0.1), 2.0, 0.7)
				_prop(block, "rock_small_b", Vector3(0.1, 0.5, -0.1), 1.0, 1.0)
			else:
				_prop(block, "log", Vector3.ZERO, 0.0, 1.0)
				_prop(block, "rock_small_a", Vector3(1.4, 0, 0.6), 0.5, 1.0)
		_:
			for i in 3:
				var plank := BoxMesh.new()
				plank.size = Vector3(1.2, 0.06, 0.2)
				var m := MeshInstance3D.new()
				m.mesh = plank
				m.material_override = _mat(Color(0.4, 0.3, 0.2))
				m.position = Vector3(rng.randf_range(-3, 3), 0.05, rng.randf_range(-3, 3))
				m.rotation = Vector3(0, rng.randf() * TAU, 0.15)
				dead.add_child(m)
	# The patch once mended: flowers, grass and a couple of bushes.
	var names := ["flowers_a", "flowers_b", "grass_tuft_a", "grass_tuft_b", "flowers_a", "grass_tuft_b", "bush_a", "fern"]
	if kind == "blocked":
		names = ["flowers_a", "flowers_b", "grass_tuft_a", "grass_tuft_b", "fern"]
	for i in 12:
		var ang := rng.randf() * TAU
		var d := rng.randf_range(3.8, 6.5) if kind == "blocked" else rng.randf_range(0.8, 5.0)
		_prop(_bloom, names[i % names.size()], Vector3(sin(ang) * d, 0, cos(ang) * d), rng.randf() * TAU, rng.randf_range(0.8, 1.3))
	_bloom.visible = false


## A block was pushed (host): wobble it at once (the state follows).
func nudge() -> void:
	_nudge = 0.35


func _process(delta: float) -> void:
	_nudge = maxf(0.0, _nudge - delta)
	var r := _rest()
	if r == null:
		return
	if _block:
		var amount: float = r.heave_amount(site_id)
		var wobble := sin(Time.get_ticks_msec() * 0.03) * 0.04 * (_nudge / 0.35)
		if r.is_mended(site_id):
			_block.position = _block.position.lerp(_block_home + Vector3(-3.2, 0, -1.2), minf(1.0, delta * 2.0))
			_block.rotation.y = lerp_angle(_block.rotation.y, 0.9, minf(1.0, delta * 2.0))
		else:
			_block.position = _block_home + Vector3(-0.6 * amount, 0, 0)
			_block.rotation = Vector3(0, 0.12 * amount, wobble + 0.05 * amount)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.3
	var done: int = 1 if r.is_mended(site_id) else 0
	for hole in _holes:
		var sap := (hole as Node3D).get_node_or_null("Sapling") as Node3D
		var planted: bool = r.hole_planted(site_id, int(hole.index))
		if sap:
			sap.visible = planted
		var mound := (hole as Node3D).get_node_or_null("Mound") as Node3D
		if mound:
			mound.visible = not planted
	if done != _shown_done:
		_shown_done = done
		_bloom.visible = done == 1
		_scar.visible = done == 0
		var dead := get_node_or_null("Dead") as Node3D
		if dead:
			dead.visible = done == 0
		if _water:
			_water.visible = done == 1


## Props sit on the ground (the site centre is on the ground; slopes differ).
func _place_on_ground() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	for group in [get_node_or_null("Dead"), _bloom]:
		if group == null:
			continue
		for c in (group as Node3D).get_children():
			var n := c as Node3D
			# Round 9 (B16): a piece that would land on a rock prop's collider
			# (bigger than the rock) floated in the air; slide it off the rock.
			var start := n.global_position
			for attempt in 5:
				var g: Variant = _ground_below(space, n.global_position + Vector3.UP * 4.0)
				if g == null:
					break
				n.global_position.y = float(g)
				if not _on_prop(space, n.global_position):
					break
				var ang := float(attempt) * 2.4
				n.global_position = start + Vector3(sin(ang), 0.0, cos(ang)) * (1.2 + 0.6 * attempt)
	if _block:
		_block_home = _block.position


## True when the ground found just under `at` is a placed prop (a rock), not
## the island itself.
func _on_prop(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5)
	var excl: Array[RID] = []
	for i in 4:
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		var col := hit.collider as Node
		if col and is_ancestor_of(col):
			excl.append(hit.rid)
			continue
		return col != null and (col.name == "Solid" or col.has_meta("surface") and str(col.get_meta("surface")) == "stone" and not col.name.begins_with("Ground"))
	return false


## Height of the ground under a point, skipping this patch's own props and
## anything carried or walking about.
func _ground_below(space: PhysicsDirectSpaceState3D, from: Vector3) -> Variant:
	var excl: Array[RID] = []
	for i in 6:
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0)
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return null
		var col := hit.collider as Node
		if col and (is_ancestor_of(col) or col.is_in_group("player") or col.is_in_group("care_item") \
				or col.is_in_group("creature") or col.is_in_group("wildlife")):
			excl.append(hit.rid)
			continue
		return (hit.position as Vector3).y
	return null


func _prop(parent: Node3D, prop_name: String, at: Vector3, yaw: float, s: float) -> Node3D:
	var path := PROPS % prop_name
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	return n


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


## A soft round blotch for the bare-ground decal.
static func _blotch(c: Color) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, c)
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	g.add_point(0.6, Color(c.r, c.g, c.b, c.a * 0.8))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t
