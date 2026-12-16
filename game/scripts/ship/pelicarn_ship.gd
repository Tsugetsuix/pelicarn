extends Node3D
## The airship Pelicarn (placeholder slice).
##
## Tracks who is aboard (anyone inside the Aboard box), and flies between
## island anchors. During a voyage players aboard ride along and can look
## around but not walk (in co-op they can walk the deck while it flies).
##
## Co-op: the host flies (travel_to); the ship's position is synced to clients
## by Net, which also calls net_voyage() on clients at take-off and landing.

signal player_boarded(player: Node3D)
signal player_left(player: Node3D)
signal voyage_started(to_anchor: Node3D)
signal voyage_finished(anchor: Node3D)

@export var cruise_height: float = 45.0
@export var cruise_speed: float = 22.0

var players_aboard: Array[Node3D] = []
var current_anchor: Node3D = null
var traveling: bool = false

## Parts of the ship that only exist once their upgrade is built.
const BUILDABLE := {"EnclosureB": "enclosure_2", "Galley": "galley", "CrowsNest": "crows_nest", "FogLantern": "fog_lantern",
	"EnclosureC": "enclosure_3", "SickBay": "sick_bay", "MapRoom": "map_room"}

## How far the aft deck reaches behind the main deck (ship z 56 to 86).
const AFT_LENGTH := 30.0
## Where the third pen stands on the aft deck (ship z).
const PEN_C_Z := 64.0

const EnclosureScene := preload("res://scenes/ship/enclosure.tscn")
const NpcScene := preload("res://scenes/npc/npc.tscn")
const CrewScript := preload("res://scripts/npc/crew.gd")
const CareShip := preload("res://scripts/care/care_ship.gd")
const FlightScript := preload("res://scripts/ship/ship_flight.gd")
const HelmControlScript := preload("res://scripts/ship/helm_control.gd")
const WinchScript := preload("res://scripts/ship/winch.gd")
const SkyScript := preload("res://scripts/world/sky.gd")

## Flying by hand (design 2.1): the host's simulation and this machine's helm.
var flight: Node
var helm_control: Node
const WinchLine := preload("res://scripts/ship/winch_line.gd")
const Gangway := preload("res://scripts/ship/gangway.gd")
const BoardingLadder := preload("res://scripts/ship/boarding_ladder.gd")
const CrewCabins := preload("res://scripts/ship/crew_cabins.gd")
const ShipParts := preload("res://scripts/ship/ship_parts.gd")

@onready var _aboard_box: CollisionShape3D = $Aboard/CollisionShape3D


func _ready() -> void:
	add_to_group("ship")
	WinchLine.attach(self)  # glider and winch line: rope down the port side, island updrafts
	BoardingLadder.attach(self)  # rope ladders down both sides (E: Climb aboard)
	Gangway.attach(self)  # gangway slides into the bow and the chest doors close when not docked
	_build_extra_rooms()
	HullGuard.attach(self)  # round 7: rail guards and caps, glide-off gaps, camera kept out of the hull
	load("res://scripts/ship/glove_story.gd").attach(self)  # Biscuit and the missing glove (content plan, feature 3)
	load("res://scripts/ship/basket_stand.gd").attach(self)  # pass the patient: a stand to rest a basket on (feature 4)
	_cover_roofs.call_deferred()  # round 6: keeps the camera out of the cabin roofs
	CrewCabins.attach(self)  # one small cabin per player, with keepsakes (Keepsakes autoload)
	CareShip.build(self)  # hands-on care: pump, broom rack, nook store, treatment tables
	_build_flight()
	var daily: Node = load("res://scripts/ship/deck_jobs.gd").new()
	daily.name = "DeckJobs"
	add_child(daily)
	var visit: Node = load("res://scripts/ship/patient_visit.gd").new()
	visit.name = "PatientVisit"
	add_child(visit)
	var launch: Node = load("res://scripts/ship/launch_feel.gd").new()
	launch.name = "LaunchFeel"
	add_child(launch)
	ShipLook.attach(self)  # the crew's paint, balloon pattern, figurehead and deck lights (Livery autoload)
	PaintLocker.attach(self)  # E opens the "make the ship yours" picker
	ShipParts.attach(self)  # sea upgrades as real parts (boiler, plating, storm rig, lantern beam) + Nell's scaffolding
	Progress.changed.connect(_apply_upgrades)
	_apply_upgrades()
	await get_tree().process_frame
	if current_anchor == null:
		current_anchor = _nearest_anchor()


var _voyage_tween: Tween = null


## Host: moves the autopilot voyage on by delta (called by Flight first thing
## in the physics frame) and puts the colliders there at once.
func step_voyage(delta: float) -> void:
	if _voyage_tween == null or not _voyage_tween.is_valid():
		return
	_voyage_tween.custom_step(delta)
	var flight := get_node_or_null("Flight")
	if flight and flight.has_method("_move_ship"):
		flight._move_ship(global_transform)


func _physics_process(_delta: float) -> void:
	for p in get_tree().get_nodes_in_group("player"):
		var inside := _inside(p.global_position)
		if inside and p not in players_aboard:
			players_aboard.append(p)
			player_boarded.emit(p)
		elif not inside and p in players_aboard:
			players_aboard.erase(p)
			player_left.emit(p)


func _apply_upgrades() -> void:
	for node_name in BUILDABLE:
		var node := get_node_or_null(node_name)
		if node:
			Progress.set_node_active(node, Progress.is_built(BUILDABLE[node_name]))
	# The aft deck appears with the first room built on it.
	var aft := Progress.is_built("enclosure_3") or Progress.is_built("sick_bay") or Progress.is_built("map_room")
	if has_node("AftDeck"):
		Progress.set_node_active($AftDeck, aft)
	if has_node("Deck/RailBack"):
		Progress.set_node_active($Deck/RailBack, not aft)
	# The art pass's visual rail across the back of the main deck.
	var rail_visual := get_node_or_null("Model/RailBackVisual") as Node3D
	if rail_visual:
		rail_visual.visible = not aft
	var box := _aboard_box.shape as BoxShape3D
	if not _aboard_box.has_meta("base_size"):
		_aboard_box.shape = box.duplicate()
		box = _aboard_box.shape
		_aboard_box.set_meta("base_size", box.size)
		_aboard_box.set_meta("base_z", _aboard_box.position.z)
	var base_size: Vector3 = _aboard_box.get_meta("base_size")
	var base_z: float = _aboard_box.get_meta("base_z")
	box.size = base_size + Vector3(0, 0, AFT_LENGTH) if aft else base_size
	_aboard_box.position.z = base_z + AFT_LENGTH / 2.0 if aft else base_z


# --- Flying by hand (design 2.1) --------------------------------------------------
# Flight (host simulation), HelmControl (this machine's pilot view), the
# salvage Winch at the starboard rail, and the Sky (barriers, wind streams,
# salvage) under the world root. See CLAUDE.md "Flying the ship".

func _build_flight() -> void:
	if not has_node("Flight"):
		flight = FlightScript.new()
		flight.name = "Flight"
		add_child(flight)
	flight = get_node("Flight")
	if not has_node("HelmControl"):
		helm_control = HelmControlScript.new()
		helm_control.name = "HelmControl"
		add_child(helm_control)
	helm_control = get_node("HelmControl")
	if not has_node("Winch"):
		var w: StaticBody3D = WinchScript.new()
		w.name = "Winch"
		w.position = Vector3(7.0, 8.0, 5.0)
		w.rotation.y = -PI / 2.0
		add_child(w)
	var world := get_parent()
	if world and not world.has_node("Sky"):
		var sky: Node3D = SkyScript.new()
		sky.name = "Sky"
		world.add_child.call_deferred(sky)


## True while Pelicarn is off her anchor and flown by hand (or hovering).
func is_flying_free() -> bool:
	return flight != null and bool(flight.free_flight)


## Where to say the ship is when saving: her anchor, or while flying free the
## nearest island she can reach (the save puts her there).
func save_anchor() -> Node3D:
	if current_anchor:
		return current_anchor
	return flight.nearest_anchor(true) if flight else _nearest_anchor()


# --- Rooms added in code (milestone 5) -----------------------------------------
# Built here rather than in the scene so the art pass can restyle the scene
# freely. The aft deck runs behind the workshop and galley (ship z 56 to 86).

func _build_extra_rooms() -> void:
	if not has_node("EnclosureC"):
		var pen: Node3D = EnclosureScene.instantiate()
		pen.name = "EnclosureC"
		# Ship z 64 (round 6): the aft deck's corner props end at z 57.6, so
		# the pen's front glass (z 58.7) leaves a walkway round both sides to
		# the sick bay and map room (tests/smoke_deck_paths.gd).
		pen.position = Vector3(0, 8, PEN_C_Z)
		add_child(pen)
	var aft := Node3D.new()
	aft.name = "AftDeck"
	add_child(aft)
	_box(aft, "Floor", Vector3(0, 7.5, 71), Vector3(16, 1, 30), _mat("Deck", Color(0.7, 0.55, 0.38)), true)
	_box(aft, "Keel", Vector3(0, 5.2, 70), Vector3(12, 3.6, 28), _mat("Hull", Color(0.5, 0.33, 0.2)), false)
	var brass := _mat("Deck/RailBack", Color(0.8, 0.62, 0.3))
	_box(aft, "RailL", Vector3(-7.85, 8.6, 71), Vector3(0.3, 1.2, 30), brass, true)
	_box(aft, "RailR", Vector3(7.85, 8.6, 71), Vector3(0.3, 1.2, 30), brass, true)
	_box(aft, "RailBack", Vector3(0, 8.6, 85.85), Vector3(16, 1.2, 0.3), brass, true)
	_cabin("SickBay", Vector3(-4, 8, 78), "Sick bay", Color(0.92, 0.92, 0.9), "ada", "Dr. Ada, vet",
		Color(0.85, 0.9, 0.95), Color(0.8, 0.2, 0.25), ["Every patient heals a little faster with proper treatment.", "I'll look after them while you're out searching."])
	_box(get_node("SickBay"), "TreatmentTable", Vector3(1.5, 0.45, 1.5), Vector3(1.2, 0.9, 2.0), _plain(Color(0.85, 0.85, 0.8)), true)
	_cabin("MapRoom", Vector3(4, 8, 78), "Map room", Color(0.45, 0.35, 0.55), "juno", "Juno, cartographer",
		Color(0.35, 0.45, 0.3), Color(0.2, 0.25, 0.45), ["Look at the helm's map: I've marked which islands still hide species missing from the archive."])
	_box(get_node("MapRoom"), "ChartTable", Vector3(-1.5, 0.45, 1.5), Vector3(1.6, 0.9, 1.2), _plain(Color(0.9, 0.85, 0.65)), true)
	_dress(aft, "aft_deck", aft.get_children())
	for room in ["SickBay", "MapRoom"]:
		var r := get_node(room) as Node3D
		_dress(r, "sick_bay" if room == "SickBay" else "map_room", [r])


## Round 6 (video review): the workshop and galley roofs stand above their
## 4 m colliders, and the camera went into them; a camera-only box
## (CameraKeepOut) over each roof keeps it out. Players walk as before.
func _cover_roofs() -> void:
	for room in ["Workshop", "Galley"]:
		var r := get_node_or_null(room) as Node3D
		var model := r.get_node_or_null("Model") as Node3D if r else null
		if model and not r.has_node("CameraKeepOut"):
			CameraKeepOut.cover_above(r, model, 3.9)


## Swaps a room's placeholder look for the art pass model when it exists
## (res://assets/ship/<file>.glb, origin at the room's origin). The CSG stays
## for collision but is hidden.
func _dress(room: Node3D, file: String, csg: Array) -> void:
	var path := "res://assets/ship/%s.glb" % file
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var model := scene.instantiate() as Node3D
	model.name = "Model"
	room.add_child(model)
	for n in csg:
		var g := n as GeometryInstance3D
		if g:
			g.layers = 0


func _cabin(node_name: String, at: Vector3, sign_text: String, wall: Color, crew_id: String,
		crew_name: String, coat: Color, hat: Color, crew_lines: Array) -> void:
	var cabin := CSGCombiner3D.new()
	cabin.name = node_name
	cabin.position = at
	cabin.use_collision = true
	add_child(cabin)
	var outer := CSGBox3D.new()
	outer.size = Vector3(7, 4, 7)
	outer.position = Vector3(0, 2, 0)
	outer.material = _plain(wall)
	cabin.add_child(outer)
	var inner := CSGBox3D.new()
	inner.operation = CSGShape3D.OPERATION_SUBTRACTION
	inner.size = Vector3(6.4, 3.7, 6.8)
	inner.position = Vector3(0, 1.85, -0.5)
	inner.material = _mat("Deck", Color(0.7, 0.55, 0.38))
	cabin.add_child(inner)
	var label := Label3D.new()
	label.name = "Sign"
	label.text = sign_text
	label.pixel_size = 0.012
	label.font_size = 72
	label.outline_size = 14
	label.modulate = Color(1, 0.85, 0.5)
	label.position = Vector3(0, 3.4, -3.6)
	label.rotation.y = PI
	cabin.add_child(label)
	var crew: Node3D = NpcScene.instantiate()
	crew.set_script(CrewScript)
	crew.name = crew_id.capitalize()
	crew.npc_id = crew_id
	crew.display_name = crew_name
	crew.coat_color = coat
	crew.hat_color = hat
	crew.lines.assign(crew_lines)
	crew.position = Vector3(-1 if crew_id == "ada" else 1, 0, 2)
	cabin.add_child(crew)


func _box(parent: Node, node_name: String, at: Vector3, box_size: Vector3, mat: Material, collide: bool) -> void:
	var b := CSGBox3D.new()
	b.name = node_name
	b.position = at
	b.size = box_size
	b.material = mat
	b.use_collision = collide
	parent.add_child(b)


## The material of an existing ship part, so new rooms match the art pass.
func _mat(path: String, fallback: Color) -> Material:
	var n := get_node_or_null(path)
	if n is CSGShape3D and n.get("material"):
		return n.material
	return _plain(fallback)


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func is_aboard(player: Node3D) -> bool:
	return _inside(player.global_position)


func is_aboard_point(point: Vector3) -> bool:
	return _inside(point)


func _inside(point: Vector3) -> bool:
	var half: Vector3 = (_aboard_box.shape as BoxShape3D).size * 0.5
	var p := _aboard_box.global_transform.affine_inverse() * point
	# A character resting on the deck may settle a few millimetres below its surface.
	return absf(p.x) <= half.x and absf(p.y) <= half.y + 0.05 and absf(p.z) <= half.z


func anchors() -> Array:
	return get_tree().get_nodes_in_group("anchor")


func find_anchor(island_id: String) -> Node3D:
	for a in anchors():
		if a.island_id == island_id:
			return a
	return null


func _nearest_anchor() -> Node3D:
	var best: Node3D = null
	for a in anchors():
		if best == null or a.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
			best = a
	return best


## Places the ship at an anchor straight away (used when loading a save).
func place_at(anchor: Node3D) -> void:
	if flight and flight.free_flight:
		flight.on_autopilot()
	current_anchor = anchor
	global_transform = anchor.global_transform


func travel_to(anchor: Node3D) -> void:
	if traveling or anchor == null or (anchor == current_anchor and not is_flying_free()):
		return
	# Co-op: only the host flies the ship; a client at the helm asks the host.
	if not multiplayer.is_server():
		get_node("/root/Net").request_travel(anchor.island_id)
		return
	if not anchor.is_reachable():
		Events.notify(anchor.locked_reason())
		return
	var was_free := is_flying_free()
	if flight:
		flight.on_autopilot()  # the autopilot takes the wheel
	traveling = true
	voyage_started.emit(anchor)
	var riders := _start_local_riders()
	get_node("/root/Net").broadcast_voyage(true, anchor.island_id)
	Events.notify("Pelicarn lifts off for %s. Enjoy the view!" % anchor.island_name)

	var start := global_position
	var target := anchor.global_position
	var up := start + Vector3.UP * cruise_height
	if was_free:
		# Already in the air (flown by hand): climb only if below cruise height.
		up = Vector3(start.x, maxf(start.y, target.y + cruise_height), start.z)
	var over := target + Vector3.UP * cruise_height
	var flight_time := maxf(6.0, up.distance_to(over) / cruise_speed)
	var tween := create_tween()
	# Stepped by Flight in the physics step, before the players, with the
	# colliders moved at once (step_voyage), so the deck carries walkers
	# (riders are no longer parented to the ship) without sinking into it.
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if has_node("Flight"):
		tween.pause()
		_voyage_tween = tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The head points where she flies: level out and turn onto the course
	# while climbing (starting a moment after lift-off so the tail doesn't
	# swing through the dock), cruise nose first, then turn to the anchor's
	# heading while coming down so the beak meets the landing as before.
	var course := course_rotation(up, over, quaternion)
	var dock_rot := anchor.global_basis.get_rotation_quaternion()
	if was_free:
		tween.tween_property(self, "global_position", up, 5.0)
	else:
		# Same five seconds. Let the bow ramp fold before taking the weight.
		tween.tween_method(func(t: float) -> void:
			global_position = start.lerp(up,smoothstep(0.17,0.96,t)),0.0,1.0,5.0).set_trans(Tween.TRANS_LINEAR)
	tween.parallel().tween_property(self, "quaternion", course, TURN_SECONDS).set_delay(0.0 if was_free else TURN_DELAY)
	tween.tween_property(self, "global_position", over, flight_time)
	tween.tween_property(self, "global_position", target, 5.0)
	tween.parallel().tween_property(self, "quaternion", dock_rot, TURN_SECONDS)
	await tween.finished

	current_anchor = anchor
	traveling = false
	for p in riders:
		p.stop_riding()
	get_node("/root/Net").broadcast_voyage(false, anchor.island_id)
	Events.notify("Welcome to %s. The beak is down." % anchor.island_name)
	voyage_finished.emit(anchor)


## Autopilot turns: seconds to swing onto the course (while climbing) and onto
## the anchor's heading (while coming down), and how long after lift-off the
## first turn starts. Guesses.
const TURN_SECONDS := 3.5
const TURN_DELAY := 1.5


## The level rotation that points the head (-z) from `from` towards `to`, or
## `keep` levelled out when `to` is straight above or below.
static func course_rotation(from: Vector3, to: Vector3, keep: Quaternion) -> Quaternion:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length() < 1.0:
		var f := Basis(keep) * Vector3.FORWARD
		flat = Vector3(f.x, 0.0, f.z)
		if flat.length() < 0.01:
			return Quaternion.IDENTITY
	return Basis.looking_at(flat.normalized(), Vector3.UP).get_rotation_quaternion()


## Players this machine controls who are aboard start riding. In co-op every
## machine does this for its own player; the others are shown it.
func _start_local_riders() -> Array:
	var riders: Array = []
	for p in get_tree().get_nodes_in_group("player"):
		if is_aboard(p) and p.is_multiplayer_authority():
			riders.append(p)
			p.start_riding(self)
	return riders


var _net_riders: Array = []


## Co-op clients: the host's voyage started (true) or ended (false). The ship
## itself follows the host's position; here our own player rides along.
func net_voyage(started: bool, anchor: Node3D) -> void:
	if started:
		traveling = true
		_net_riders = _start_local_riders()
		voyage_started.emit(anchor)
	else:
		traveling = false
		if anchor:
			current_anchor = anchor
		for p in _net_riders:
			if is_instance_valid(p):
				p.stop_riding()
		_net_riders = []
		voyage_finished.emit(anchor)
