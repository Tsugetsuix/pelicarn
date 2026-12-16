extends Node3D
## Local choreography from the existing voyage and free-flight state.
## All timings, angles, mooring points and sound levels are guesses.
const LIFT := 5.0
const SETTLE := 1.65
var ship: Node3D
var airborne := false
var elapsed := SETTLE
var drive := 0.0
var sway := 0.0
var lines: Array[MeshInstance3D] = []
var plumes: Array[GPUParticles3D] = []
var bag: Node3D
var wings: Array[Node3D] = []
var cruise: AnimationPlayer
var burner := AudioStreamPlayer3D.new()
var glow := OmniLight3D.new()
var jet := MeshInstance3D.new()

func _ready() -> void:
	ship = get_parent()
	cruise = ship.get_node("Model/AnimationPlayer")
	cruise.speed_scale = 0.14
	bag = ship.get_node("Model/Pelicarn/Envelope")
	for side: int in [-1,1]:
		var rope := MeshInstance3D.new()
		var cord := CylinderMesh.new()
		cord.radial_segments = 6
		cord.top_radius = 0.1
		cord.bottom_radius = 0.1
		cord.height = 1.0
		rope.mesh = cord
		var tar := StandardMaterial3D.new()
		tar.albedo_color = Color("855030")
		rope.material_override = tar
		add_child(rope)
		lines.append(rope)
		var wing := ship.find_child("WingL_mesh" if side < 0 else "WingR_mesh",true,false) as Node3D
		if wing:
			wings.append(wing)
		var smoke := FxKit.attach(self,"chimney_smoke",Vector3(side*10.8,6.6,46))
		var plume := smoke.find_child("Smoke",true,false) as GPUParticles3D
		if plume:
			plume.emitting = false
			plume.preprocess = 0
			plume.local_coords = true
			plume.visibility_aabb = AABB(Vector3(-12,-55,-12),Vector3(24,78,100))
			plume.amount = 24
			plume.speed_scale = 1.65
			plume.process_material.gravity = Vector3(0,0.3,1.8)
			plume.process_material.initial_velocity_min = 2.0
			plume.process_material.initial_velocity_max = 3.4
			plume.draw_pass_1 = plume.draw_pass_1.duplicate()
			plume.draw_pass_1.size *= 2.8
			plumes.append(plume)
	add_child(burner)
	burner.stream = preload("res://assets/audio/sfx/glide_wind_loop.ogg")
	burner.bus = "SFX"
	burner.unit_size = 34
	burner.position = Vector3(0,15,12)
	# Brass burner under the gasbag, flame tucked inside the throat.
	var cup := MeshInstance3D.new()
	var bell := CylinderMesh.new()
	bell.top_radius = 1.18
	bell.bottom_radius = 0.68
	bell.height = 1.12
	cup.mesh = bell
	cup.position = Vector3(0,20.3,10)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("ac652a")
	brass.metallic = 0.6
	cup.material_override = brass
	add_child(cup)
	for side: int in [-1,1]:
		var stay := MeshInstance3D.new()
		var rod := CylinderMesh.new()
		rod.top_radius = 0.095
		rod.bottom_radius = 0.095
		rod.height = 3.65
		stay.mesh = rod
		stay.position = Vector3(1.1*side,22.0,10)
		stay.material_override = brass
		add_child(stay)
	jet.mesh = SphereMesh.new()
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(4.0,1.25,0.12)
	jet.material_override = flame
	add_child(jet)
	jet.hide()
	add_child(glow)
	glow.position = Vector3(0,22,10)
	glow.light_color = Color("ff9c38")
	glow.omni_range = 19
	glow.light_energy = 0
	moor(1.0)

func moor(amount: float) -> void:
	for i in lines.size():
		var rope := lines[i]
		rope.visible = amount > 0.001
		if not rope.visible:
			continue
		var side := 2*i-1
		var top := Vector3(6.15*side,8.1,-15)
		var span := Vector3(side*(4.7+sin(PI*amount)), -8.3, -5.8)*amount
		rope.position = top + span*0.5
		rope.quaternion = Quaternion(Vector3.UP,span.normalized())
		rope.scale.y = span.length()

func _process(delta: float) -> void:
	var flying: bool = ship.traveling or ship.is_flying_free()
	if flying != airborne:
		airborne = flying
		elapsed = 0.0
		if flying:
			Audio.play_sfx("line_whirr",ship.global_position)
		else:
			burner.stop()
	var duration := LIFT if airborne else SETTLE
	if elapsed >= duration and is_equal_approx(drive,1.0 if airborne else 0.0):
		return
	var last := elapsed
	elapsed = minf(elapsed+delta,duration)
	var t := elapsed/duration
	var heat := 0.0
	var brace := 0.0
	if airborne:
		moor(1.0-smoothstep(0.38,1.45,elapsed))
		drive = smoothstep(0.8,3.8,elapsed)
		heat = smoothstep(0.48,1.45,elapsed)*(1.0-smoothstep(2.4,4.4,elapsed))
		sway = sin(t*TAU*1.35)*sin(t*PI)*0.065
		brace = heat*0.28
		if last < 0.65 and elapsed >= 0.65:
			burner.play()
			for i in plumes.size():
				plumes[i].get_parent().position.y = 10.3 if Progress.is_built("steam_boiler") else 6.6
				plumes[i].restart()
				plumes[i].emitting = true
		if elapsed >= 3.6:
			for plume in plumes:
				plume.emitting = false
		burner.pitch_scale = 0.48 + 0.33*heat
		burner.volume_db = linear_to_db(maxf(0.0001,heat)) - 2
		if elapsed >= 4.4:
			burner.stop()
	else:
		moor(smoothstep(0.15,1.4,elapsed))
		drive = 1.0-smoothstep(0.0,1.5,elapsed)
		sway = sin(t*TAU*1.5)*pow(1.0-t,2)*0.052
		brace = sin(t*PI)*0.18
		for plume in plumes:
			plume.emitting = false
	cruise.speed_scale = 0.14 + drive*0.86
	var pulse := heat*(1.0+sin(elapsed*18)*0.12)
	jet.visible = pulse > 0.01
	jet.position = Vector3(0,20.8+pulse*1.1,10)
	jet.scale = Vector3(1.3,1.5,1.3)*maxf(0.01,pulse)
	glow.light_energy = pulse*11.0
	bag.rotation.z = sway
	for i in wings.size():
		wings[i].rotation.z = sway + (1-2*i)*brace*0.42
	for person: Node in get_tree().get_nodes_in_group("npc_look"):
		if ship.is_ancestor_of(person):
			person.set_meta("brace",brace)
