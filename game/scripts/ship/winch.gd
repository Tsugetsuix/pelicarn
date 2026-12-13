extends StaticBody3D
## The salvage winch at the starboard rail (node "Winch" on the ship, made by
## pelicarn_ship.gd). Any player presses E to reel in the nearest floating
## salvage crate within SkyDB.WINCH_RANGE of the hull: it flies onto the deck
## over a couple of seconds and becomes supplies.
##
## Co-op: E on a client goes to the host through Net.request_interact like
## every interactable; the host reels and syncs the crates (Sky "salvage").

## Where reeled crates land (ship space).
const DECK_SPOT := Vector3(5.0, 9.5, 5.0)
## Who started reeling in (for their "Sky Scavenger" achievement count).
var _reeler: Node3D = null


func _ready() -> void:
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.4, 1.2)
	shape.shape = box
	shape.position = Vector3(0, 0.7, 0)
	add_child(shape)
	# Placeholder look: a drum on a stand with a crank (art pass: restyle "Model").
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.82, 0.62, 0.3)
	brass.metallic = 0.6
	brass.roughness = 0.4
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.33, 0.2)
	var stand := MeshInstance3D.new()
	stand.name = "Stand"
	var sm := BoxMesh.new()
	sm.size = Vector3(1.0, 0.8, 0.8)
	stand.mesh = sm
	stand.material_override = wood
	stand.position = Vector3(0, 0.4, 0)
	model.add_child(stand)
	var drum := MeshInstance3D.new()
	drum.name = "Drum"
	var dm := CylinderMesh.new()
	dm.top_radius = 0.38
	dm.bottom_radius = 0.38
	dm.height = 1.1
	drum.mesh = dm
	drum.material_override = brass
	drum.rotation = Vector3(0, 0, PI / 2.0)
	drum.position = Vector3(0, 1.1, 0)
	model.add_child(drum)
	var crank := MeshInstance3D.new()
	crank.name = "Crank"
	var cm := BoxMesh.new()
	cm.size = Vector3(0.1, 0.6, 0.1)
	crank.mesh = cm
	crank.material_override = brass
	crank.position = Vector3(-0.65, 1.1, 0.0)
	model.add_child(crank)
	FlightArt.swap(model, "winch")  # art: model from assets/flight when it exists
	var label := Label3D.new()
	label.text = "Salvage winch"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.outline_size = 8
	label.pixel_size = 0.004
	label.visibility_range_end = 10.0
	label.position = Vector3(0, 1.9, 0)
	add_child(label)


func _sky() -> Node:
	return get_tree().get_first_node_in_group("sky")


func _ship() -> Node3D:
	return get_parent() as Node3D


func get_prompt() -> String:
	var sky := _sky()
	if sky and sky.crate_near_ship(_ship(), SkyDB.WINCH_RANGE):
		return "E: Reel in the salvage"
	return "Salvage winch: fly close to a floating crate"


func can_interact(_player: Node3D) -> bool:
	return true


## Host: reel in the nearest crate (if any).
func interact(_player: Node3D) -> void:
	_reeler = _player
	InteractFX.press(self)
	var sky := _sky()
	var crate: Node3D = sky.crate_near_ship(_ship(), SkyDB.WINCH_RANGE) if sky else null
	if crate == null:
		Events.notify("Nothing to reel in. Fly within %d m of a floating crate first." % int(SkyDB.WINCH_RANGE))
		return
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("chain", global_position)
	var drum := get_node_or_null("Model/Drum") as Node3D
	if drum:
		var tw := create_tween()
		tw.tween_property(drum, "rotation:x", drum.rotation.x + TAU * 3.0, SkyDB.REEL_SECONDS)
	sky.reel_in(crate, _ship(), DECK_SPOT, _landed)


func _landed(_crate: Node3D) -> void:
	var amount := randi_range(int(SkyDB.SALVAGE_SUPPLIES[0]), int(SkyDB.SALVAGE_SUPPLIES[1]))
	Progress.add_supplies(amount)
	InteractFX.float_text(self, "+%d supplies" % amount, 1.9)
	Events.notify("Salvage reeled aboard: +%d supplies." % amount)
	var ach := get_node_or_null("/root/Achievements")
	if ach and _reeler != null and is_instance_valid(_reeler):
		ach.count("salvage", 1, _reeler)
	var net := get_node_or_null("/root/Net")
	if net and net.is_online() and net.is_host():
		net.push_now()
