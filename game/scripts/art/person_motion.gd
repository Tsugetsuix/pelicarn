extends RefCounted
## Additive player poses after the clip, before both hands lock to a load.
## Angles, timing, offsets and prop grips are playtest guesses.
const DURATION := 0.76
var model: Node3D
var body: CharacterBody3D
var previous_speed := 0.0
var pitch := 0.0
var aim := Vector3.ZERO
var use_time := DURATION
var gesture := ""
var serial := 0
var phase := 0.0

func _init(person: Node3D, actor: CharacterBody3D) -> void:
	model = person
	body = actor
	if body.has_signal("interacted"):
		body.connect("interacted", interact)
		body.connect("put_down", lower)

func interact(target: Node3D) -> void:
	if not is_instance_valid(target) or target.is_in_group("creature") or target == body.get("carried"):
		return
	var kind := str(target.get("kind"))
	var point := target.global_position
	if target.name == &"Winch":
		kind = "crank"
		point = target.to_global(Vector3(-0.65,1.1,0))
	elif kind in ["food","basin","nook"]:
		point.y += 0.23
	elif target is DoorNotice:
		kind = "door"
		point.y = body.global_position.y + 1.12
	elif kind in ["pump","helm","lamp","lever","crank","door"]:
		point.y = body.global_position.y + 1.12
	elif target.is_in_group("basket_stand"):
		point = target.top_point()
	else:
		return
	begin(kind, model.to_local(point))

func lower(item: Node3D) -> void:
	if is_instance_valid(item) and item.is_in_group("creature"):
		begin("lower", Vector3(0,0.12,-0.75))

func begin(kind: String, local: Vector3) -> void:
	serial += 1
	gesture = kind
	aim = local
	use_time = 0

func pose(delta: float) -> void:
	var speed := Vector2(body.velocity.x,body.velocity.z).length()
	var grounded: bool = model._was_on_floor and not model._is_swimming()
	var accel := (speed - previous_speed) / maxf(delta,0.001)
	previous_speed = speed
	var want := clampf(accel * 0.009,-0.29,0.29) if grounded else 0.0
	pitch = lerpf(pitch,want,1.0-exp(-delta*(13.0 if want != 0 else 6.0)))
	if not grounded or model._first_person:
		return
	var clip: String = model._clip
	var anim: AnimationPlayer = model._anim
	var t := anim.current_animation_position / maxf(0.001,anim.current_animation_length)
	if clip == "idle_tend":
		if not model._rising:
			var height := 0.22
			if body.get_meta("care_pose",{}).get("lever",false):
				height += sin(t*TAU*4.0)*0.14
			hand("r", model.to_local(model._care_at) + Vector3(0.1,height,0), smoothstep(0.04,0.16,t))
		return
	if model._care != "":
		return
	var carrying: bool = model._was_carrying
	if clip in model.GAIT_SPEED:
		phase = t * TAU
		var swing := cos(phase - 0.4) * clampf(speed/2.0,0,1)
		var twist := swing * (0.055 if carrying else 0.115)
		model._turn_bone("hips", -twist, 0)
		model._turn_bone("spine", twist*2.0, 0)
		if not carrying:
			model._turn_bone("upperarm_l", 0, swing*0.22)
			model._turn_bone("upperarm_r", 0, -swing*0.22)
		if clip in ["run","sprint"]:
			# The jog's low ankle is 7 cm higher than the standing ankle.
			var hips: int = model._bone.hips
			var skel: Skeleton3D = model._skel
			var drop := 0.064 if clip == "run" else 0.026
			skel.set_bone_pose_position(hips,skel.get_bone_pose_position(hips)-Vector3.UP*drop)
	var bend := pitch
	if carrying and clip in ["run","sprint"]:
		bend -= 0.19
	if clip == "pickup" and carrying:
		var lift := smoothstep(0.0,0.25,t)*(1.0-smoothstep(0.25,0.59,t))
		bend += 0.68*lift
		if speed < 0.3:
			dip(0.73*lift)
	model._turn_bone("spine",0,bend*0.6)
	model._turn_bone("chest",0,bend*0.4)
	if use_time < DURATION and not carrying:
		var u := use_time / DURATION
		var weight := smoothstep(0.0,0.38,u)*(1.0-smoothstep(0.62,1.0,u))
		if gesture == "lower":
			weight = smoothstep(0.12,0.59,u)*(1.0-smoothstep(0.65,1.0,u))
		var low := clampf(1.3-aim.y,0.0,1.0)
		var yaw := clampf(atan2(-aim.x,-aim.z),-1.15,1.15)
		var lowering := gesture == "lower"
		# Leave room between the carrier's chin and the rising basket.
		model._turn_bone("spine",yaw*weight,(0.62 if lowering else 0.2+1.12*low)*weight)
		if low > 0.5 and speed < 0.3:
			dip(low*weight*(0.78 if lowering else 1.0))
		var point := aim
		if gesture == "crank":
			point += Vector3(0,cos(u*TAU),sin(u*TAU))*0.16
		elif gesture == "pump":
			# The pump handle projects from the body toward the player.
			point.z += 0.39
			point.y += 0.23 + 0.085*cos(u*TAU-PI*0.6)
		elif gesture in ["lever","helm"]:
			point.y += 0.17*cos(u*PI)
		if gesture == "lower":
			point = Vector3(0,1.0,-0.41).lerp(aim,smoothstep(0,0.45,use_time))
			var grip := (1.0-smoothstep(0.58,0.92,u))
			hand("l",point+Vector3.LEFT*0.2,grip)
			point.x += 0.2
			weight = grip
		hand("r" if point.x >= 0 else "l",point,weight)

# Lower the pelvis for a floor-level reach and refold both legs around
# the planted boots. The character body and its collision stay untouched.
func dip(weight: float) -> void:
	var skel: Skeleton3D = model._skel
	var bones: Dictionary = model._bone
	if not bones.has("thigh_l") or not bones.has("thigh_r"):
		return
	var feet := [skel.get_bone_global_pose(bones.foot_l),skel.get_bone_global_pose(bones.foot_r)]
	var pose := skel.get_bone_global_pose(bones.hips)
	pose.origin += Vector3(0,-0.46,0.12)*weight
	skel.set_bone_global_pose(bones.hips,pose)
	for i in 2:
		var side := "l" if i == 0 else "r"
		var foot := "foot_"+side
		model._reach("thigh_"+side,"calf_"+side,foot,feet[i].origin)
		skel.set_bone_global_pose(bones[foot],feet[i])

func hand(side: String, point: Vector3, weight: float) -> void:
	if weight <= 0.0:
		return
	var skel: Skeleton3D = model._skel
	var wrist := "hand_" + side
	var start := skel.get_bone_global_pose(model._bone[wrist]).origin
	var end := skel.to_local(model.to_global(point))
	model._reach("upperarm_"+side,"lowerarm_"+side,wrist,start.lerp(end,weight))
