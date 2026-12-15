extends Node3D
## Biscuit, the ship's cat (decorative). Lives under AmbientLife but follows
## the ship node (group "ship") every frame, so it rides along on voyages.
## Pads between spots on the deck, naps in the sun, sleeps at night and turns
## to watch anyone who walks past. No collision, never in the way.
## Model: res://assets/life/ship_cat.glb (tools/art/life/ship_cat.py).

const MODEL := "res://assets/life/ship_cat.glb"
## Deck spots in ship space (deck top is y = 8). Clear of stations and crew.
const SPOTS := [Vector3(-3, 8, 2), Vector3(2.6, 8, 6.5), Vector3(-4.2, 8, 8.5), Vector3(3.2, 8, 10),
	Vector3(-2.2, 8, -6.5), Vector3(0.8, 8, -9.5), Vector3(-5, 8, 21.5), Vector3(5, 8, 23.5),
	Vector3(-5.2, 8, 35), Vector3(4.6, 8, 37.5)]
const NAP_SPOT := Vector3(-4.4, 8, 0.8)
const SPEED := 0.9
## Where the glove sits at his mouth (cat-local; the model faces -z). A guess.
const GLOVE_AT := Vector3(0, 0.36, -0.42)

var ship: Node3D
var hour := 12.0
var viewers: Array = []

var _model: Node3D
var _anim: AnimationPlayer
var _clip := ""
var _local := Vector3(-3, 8, 2)
var _yaw := 0.0
var _target := Vector3.ZERO
var _state := "idle"
var _timer := 2.0
var _ray := PhysicsRayQueryParameters3D.new()
## Nell's glove in his mouth while the glove story needs him (glove_story.gd).
var _glove: Node3D
var _story_was := false


func _ready() -> void:
	if not ResourceLoader.exists(MODEL):
		queue_free()
		return
	_model = (load(MODEL) as PackedScene).instantiate()
	_model.name = "Model"
	_model.scale = Vector3.ONE * 1.6
	add_child(_model)
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 90.0
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for clip in _anim.get_animation_list():
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_local = SPOTS[randi() % SPOTS.size()]
	_play("idle")
	_glove = load("res://scripts/ship/glove_story.gd").glove_mesh()
	_glove.position = GLOVE_AT
	_glove.rotation = Vector3(0.3, PI / 2, 0.2)
	_glove.scale = Vector3.ONE * 0.75
	_glove.visible = false
	add_child(_glove)


func _play(clip: String, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_anim.speed_scale = speed
	if _clip != clip:
		_clip = clip
		_anim.play(clip, 0.35)


func _process(delta: float) -> void:
	if ship == null or not is_instance_valid(ship):
		ship = get_tree().get_first_node_in_group("ship") as Node3D
		if ship == null:
			return
	# Biscuit and the missing glove: the story (host-decided, synced) moves him.
	var story := ship.get_node_or_null("GloveStory")
	var pose: Dictionary = story.cat_pose() if story and story.has_method("cat_pose") else {}
	if not pose.is_empty():
		var to: Vector3 = pose.pos
		if not _story_was:
			_local = to
		_story_was = true
		_local = _local.move_toward(to, maxf(2.5 * delta, _local.distance_to(to) * minf(1.0, delta * 6.0)))
		_yaw = lerp_angle(_yaw, float(pose.yaw), minf(1.0, delta * 6.0))
		_play(str(pose.clip), 1.5 if pose.clip == "walk" else 1.0)
		_glove.visible = bool(pose.get("glove", false))
		global_transform = ship.global_transform * Transform3D(Basis(Vector3.UP, _yaw), _local)
		return
	if _story_was:
		_story_was = false
		_glove.visible = false
		_state = "idle"
		_timer = 3.0
		_play("idle")
	var night := hour >= 21.0 or hour < 6.0
	match _state:
		"walk":
			var to := _target - _local
			to.y = 0
			var d := to.length()
			if d < 0.1:
				_arrive()
			else:
				var dir := to / d
				_local += dir * minf(SPEED * delta, d)
				_yaw = lerp_angle(_yaw, atan2(-dir.x, -dir.z), minf(1.0, delta * 6.0))
		"nap":
			if not night:
				_timer -= delta
				if _timer <= 0.0:
					_state = "idle"
					_timer = 2.0
					_play("idle")
		_:
			_timer -= delta
			var watcher: Variant = _nearest_viewer(3.5)
			if watcher != null:
				var lp: Vector3 = ship.to_local(watcher)
				var to := lp - _local
				_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), minf(1.0, delta * 3.0))
			if night:
				_go(NAP_SPOT)
			elif _timer <= 0.0:
				_go(SPOTS[randi() % SPOTS.size()])
	global_transform = ship.global_transform * Transform3D(Basis(Vector3.UP, _yaw), _local)


func _go(spot: Vector3) -> void:
	if spot.distance_to(_local) < 0.2:
		if spot == NAP_SPOT:
			_state = "nap"
			_timer = 9999.0
			_play("sleep")
		else:
			_timer = randf_range(2, 5)
		return
	if not _clear(_local, spot):
		_timer = 1.0
		return
	_target = spot
	_state = "walk"
	_play("walk")


func _arrive() -> void:
	if _target == NAP_SPOT or randf() < 0.3:
		_state = "nap"
		_timer = randf_range(20, 45)
		_play("sleep")
	else:
		_state = "idle"
		_timer = randf_range(4, 12)
		_play("idle")


func _clear(a: Vector3, b: Vector3) -> bool:
	_ray.from = ship.to_global(a + Vector3.UP * 0.35)
	_ray.to = ship.to_global(b + Vector3.UP * 0.35)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.is_empty() or (hit.collider is Node and (hit.collider as Node).is_in_group("player"))


func _nearest_viewer(r: float) -> Variant:
	for v in viewers:
		if (v as Vector3).distance_to(global_position) < r:
			return v
	return null
