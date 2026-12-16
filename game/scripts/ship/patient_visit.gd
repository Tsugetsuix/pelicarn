extends Node
## One greeter in the head room. The centre aisle, gangway, table (port)
## and pen gates never form part of Wren's walk. All tuning is a guess.
const SPEED := 1.65
const VISIT := 5.4
const PERSONAL := 1.15
var ship: Node3D
var wren: StaticBody3D
var home: Vector3
var layer: int
var active := false
var patient: Node3D
var age := 0.0
var leaving := false
var line := ""
var serial := 0
var seen := {}
var target: Vector3
var facing := 0.0
var walking := false
var speaking := false

func _ready() -> void:
	ship = get_parent()
	wren = ship.get_node("Archivist")
	home = wren.position
	target = home
	layer = wren.collision_layer
	add_to_group("patient_visit")
	var tree := get_tree()
	Net.register_section("patient_visit",func() -> Variant:
		var visit := tree.get_first_node_in_group("patient_visit")
		return visit.snapshot() if visit else {},
		func(data: Variant) -> void:
			var visit := tree.get_first_node_in_group("patient_visit")
			if visit and not data.is_empty():
				visit.apply(data))

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		scan()
		if active:
			step(delta)
	elif active:
		wren.position = wren.position.lerp(target,1.0-exp(-16.0*delta))
	if active:
		wren.set_meta("visit",{"yaw":facing,"walk":walking,"talk":speaking})

func scan() -> void:
	var present := {}
	var guided := Tutorial.guide_leading() or wren.has_meta("guide_hidden")
	if guided and active:
		finish()
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		var c: Node3D = p.get("carried")
		if not is_instance_valid(c) or not c.is_in_group("creature"):
			continue
		var point := ship.to_local(p.global_position)
		if not ship.is_aboard(p) or point.z < -19.2 or point.y < 7.8:
			continue
		var out: bool = c.state == Creature.State.READY
		if out and point.z > -9:
			continue
		var id := c.get_instance_id()
		if guided or (seen.has(id) and seen[id] == out) or (not out and c.registered):
			present[id] = out
			continue
		if active or busy():
			continue
		present[id] = out
		active = true
		patient = c
		age = 0.0
		leaving = out
		wren.collision_layer = 0
		facing = wren.rotation.y
		speaking = false
	seen = present

func busy() -> bool:
	if wren.get_node("Model")._talking:
		return true
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if p.get("busy") and p.global_position.distance_to(wren.global_position) < 3.5:
			return true
	return false

func clear(point: Vector3) -> bool:
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		var from := ship.to_local(p.global_position)
		if absf(from.y-point.y) > 2.0:
			continue
		from.y = point.y
		if point.distance_to(from) < PERSONAL:
			return false
		for dest: Vector3 in [ship.get_node("TreatTableHead").position,Vector3(0,8,9),Vector3(0,8,24)]:
			if from.distance_to(dest) < 9 and Geometry3D.get_closest_point_to_segment(point,from,dest).distance_to(point) < 0.8:
				return false
	return true

func step(delta: float) -> void:
	if busy():
		walking = false
		speaking = false
		return
	age += delta
	if not is_instance_valid(patient):
		age = VISIT
	var goal := home
	var look := home
	if age < VISIT:
		look = ship.to_local(patient.global_position)
		goal = Vector3(1.48,8,clampf(look.z + (0.9 if leaving else 1.4),-17.5,-10.0))
		if age >= 0.65 and not speaking and age < 0.65 + delta:
			var animal: String = patient.species_short_name()
			var options := ["Easy, little %s. You're safe here.", "A quiet spot for this %s, please."]
			if leaving:
				options = ["Off home, little %s!", "Look how strong that %s is now!"]
			line = options[1] % animal if line == options[0] % animal else options[0] % animal
			serial += 1
			say()
	speaking = age >= 0.65 and age < 3.4
	var next := wren.position.move_toward(goal,SPEED*delta)
	if not clear(next):
		# Slide along a clear axis around a stationary crewmate. If the desk
		# itself is occupied, wait off the centre aisle with collision off.
		var along := wren.position.move_toward(Vector3(wren.position.x,8,goal.z),SPEED*delta)
		var aside := wren.position.move_toward(Vector3(3.55,8,wren.position.z),SPEED*delta)
		if clear(along) and not along.is_equal_approx(wren.position):
			next = along
		elif clear(aside) or not clear(wren.position):
			next = aside
		else:
			next = wren.position
	walking = not next.is_equal_approx(wren.position)
	var direction := next-wren.position if walking else look-next
	if direction.length() > 0.005:
		facing = atan2(-direction.x,-direction.z)
	wren.position = next
	if age >= VISIT and next.is_equal_approx(home) and clear(home):
		finish()

func finish() -> void:
	active = false
	wren.position = home
	wren.remove_meta("visit")
	if wren.has_meta("guide_hidden"):
		# A guide spawned mid-visit must restore the original solid desk attendant.
		wren.set_meta("guide_hidden",layer)
	else:
		wren.collision_layer = layer
	patient = null

func say() -> void:
	var p := Net.local_player()
	if p and p.global_position.distance_to(wren.global_position) < 18.0 and not Tutorial.guide_leading():
		Tutorial.chatter.emit(wren.display_name,line)

func snapshot() -> Dictionary:
	return {"active":active,"at":wren.position,"yaw":facing,"walk":walking,"talk":speaking,"line":line,"id":serial}

func apply(data: Dictionary) -> void:
	var fresh: bool = data.id != serial
	serial = data.id
	line = data.line
	if not data.active:
		if active:
			finish()
		return
	active = true
	wren.collision_layer = 0
	target = data.at
	facing = data.yaw
	walking = data.walk
	speaking = data.talk
	if fresh and speaking:
		say()
