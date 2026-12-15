extends StaticBody3D
## The basket stand (content plan after round 7, feature 4, 2026-12-15): a
## padded stand on the deck beside the head room door where you can rest a
## small patient in its basket to free your hands. It is just a safe place to
## put it down: it travels with the ship (a child of it), never counts as a pen
## and never moves treatment on. One at a time; pick it up again with E on the
## animal as usual. Works the same alone and in co-op (interact runs on the
## host; the creature's place is synced like any creature put down aboard).
##
## `BasketStand.attach(ship)`; nodes for the art pass: Legs, Top, Cushion, Rim.

## Ship-local spot (deck top is y = 8) and the height of the cushion.
const SPOT := Vector3(-2.8, 8, -7.0)
const TOP := 0.78
const RADIUS := 0.42
const WOOD := Color(0.5, 0.36, 0.22)
const CLOTH := Color(0.62, 0.22, 0.2)


static func attach(ship: Node3D) -> StaticBody3D:
	var s: StaticBody3D = load("res://scripts/ship/basket_stand.gd").new()
	s.name = "BasketStand"
	s.position = SPOT
	ship.add_child(s)
	return s


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("basket_stand")
	_build()


## The animal resting on it, or null.
func occupant() -> Node3D:
	for c in get_tree().get_nodes_in_group("creature"):
		var n := c as Node3D
		if n.get("carrier") == null and n.get_parent() == get_parent():
			var lp: Vector3 = to_local(n.global_position)
			if Vector2(lp.x, lp.z).length() < RADIUS + 0.15 and lp.y > TOP - 0.3 and lp.y < TOP + 0.6:
				return n
	return null


func top_point() -> Vector3:
	return to_global(Vector3(0, TOP, 0))


func get_prompt() -> String:
	var net := get_node_or_null("/root/Net")
	var me: Node = net.local_player() if net and net.has_method("local_player") else null
	var c: Variant = me.get("carried") if me else null
	if c is Node and (c as Node).has_method("species_short_name"):
		return "E: Rest the %s on the stand" % c.species_short_name()
	return "E: Rest a patient on the stand"


func usable_while_carrying() -> bool:
	return true


func can_interact(player: Node3D) -> bool:
	if player == null:
		return false
	var c: Variant = player.get("carried")
	if not (c is Node3D) or not (c as Node).is_in_group("creature"):
		return false
	if (c as Node).has_method("size") and str(c.size()) != "small":
		return false
	return occupant() == null


func interact(player: Node3D) -> void:
	if not can_interact(player):
		return
	var c: Node3D = player.carried
	player.carried = null
	var ship := get_parent()
	var facing: float = player.get_node("Visual").global_rotation.y if player.has_node("Visual") else 0.0
	c.on_dropped(ship, top_point(), facing)
	player.put_down.emit(c)
	Events.notify("The %s settles on the cushion." % c.species_short_name())


func _part(mesh: Mesh, n: String, at: Vector3, color: Color, kind := "wood") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	m.mesh = mesh
	m.material_override = ArtKit.material(color, kind)
	m.position = at
	add_child(m)
	return m


func _build() -> void:
	var legs := Node3D.new()
	legs.name = "Legs"
	add_child(legs)
	for i in 3:
		var a := TAU * i / 3.0
		var leg := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.035
		cy.bottom_radius = 0.045
		cy.height = TOP
		leg.mesh = cy
		leg.material_override = ArtKit.material(WOOD.darkened(0.15), "wood")
		leg.position = Vector3(sin(a) * 0.28, TOP * 0.5 - 0.04, cos(a) * 0.28)
		leg.rotation = Vector3(cos(a) * 0.12, 0, -sin(a) * 0.12)
		legs.add_child(leg)
	var top := CylinderMesh.new()
	top.top_radius = RADIUS
	top.bottom_radius = RADIUS
	top.height = 0.06
	_part(top, "Top", Vector3(0, TOP - 0.06, 0), WOOD)
	var cush := CylinderMesh.new()
	cush.top_radius = RADIUS - 0.05
	cush.bottom_radius = RADIUS - 0.03
	cush.height = 0.06
	_part(cush, "Cushion", Vector3(0, TOP - 0.01, 0), CLOTH, "canvas")
	var rim := TorusMesh.new()
	rim.inner_radius = RADIUS - 0.03
	rim.outer_radius = RADIUS + 0.02
	_part(rim, "Rim", Vector3(0, TOP - 0.02, 0), WOOD.darkened(0.1))
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = RADIUS
	sh.height = TOP
	cs.shape = sh
	cs.position = Vector3(0, TOP * 0.5, 0)
	add_child(cs)
