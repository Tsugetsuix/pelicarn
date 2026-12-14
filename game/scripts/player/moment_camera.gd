class_name MomentCamera
extends Node
## Short framed camera "moments" on this machine's camera: first aid close to
## the animal, the treatment table, a release, an arrival. Made with the
## Phantom Camera addon (addons/phantom_camera, MIT).
##
## Normal play never uses the addon: its PhantomCameraHost only exists while a
## moment runs and while the camera eases back. Then it is removed and the
## spring arm has the camera again, with no jump, because the "back" camera
## follows a Ghost node on the spring arm (exactly where the normal camera
## would be). Local only (looks): call it on the machine whose player it is,
## e.g. with Net.local_player(); nothing is synced.
##
##   MomentCamera.show_on(player, animal, Vector3(0.9, 0.55, 1.1))
##   ...
##   MomentCamera.release(player)

## The camera is back in normal play (after release()).
signal finished

const NODE_NAME := "MomentCamera"
## Seconds to ease in and out (guess, tune in play).
const EASE_SECONDS := 0.8

var player: Node3D
var _camera: Camera3D
var _ghost: Node3D
var _host: Node
var _back: Node3D
var _shot: Node3D
var _target_mark: Node3D
var _target: Node3D
var _offset := Vector3.ZERO
var _leaving := false
var _leave_left := 0.0


## Starts (or moves) a moment on this player's camera: the camera eases to
## target + offset (world axes) and looks at target + look_offset.
static func show_on(p: Node3D, target: Node3D, offset: Vector3, seconds := EASE_SECONDS,
		look_offset := Vector3(0, 0.15, 0)) -> MomentCamera:
	if p == null or target == null:
		return null
	var mc: MomentCamera = p.get_node_or_null(NODE_NAME)
	if mc == null:
		mc = MomentCamera.new()
		mc.name = NODE_NAME
		mc.player = p
		p.add_child(mc)
	mc._show(target, offset, seconds, look_offset)
	return mc


## Eases this player's camera back to normal play, then removes the moment.
static func release(p: Node3D, seconds := EASE_SECONDS) -> void:
	if p == null:
		return
	var mc: MomentCamera = p.get_node_or_null(NODE_NAME)
	if mc:
		mc._release(seconds)


## True while a moment runs or eases back on this player's camera.
static func active(p: Node3D) -> bool:
	return p != null and p.get_node_or_null(NODE_NAME) != null


func _show(target: Node3D, offset: Vector3, seconds: float, look_offset: Vector3) -> void:
	_camera = player.get("camera")
	if _camera == null:
		return
	_leaving = false
	_target = target
	_offset = offset
	if _ghost == null:
		var arm: Node = _camera.get_parent()
		_ghost = Node3D.new()
		_ghost.name = "MomentGhost"
		arm.add_child(_ghost)
		_ghost.transform = _camera.transform
		_target_mark = Node3D.new()
		_target_mark.name = "MomentTarget"
		add_child(_target_mark)
		_back = _make_pcam("MomentBack", 1, seconds)
		_back.follow_mode = 1  # GLUED: sits on the ghost
		_back.follow_target = _ghost
		_back.look_at_mode = 1  # MIMIC: faces where the ghost faces
		_back.look_at_target = _ghost
		_back.global_transform = _camera.global_transform
		_shot = _make_pcam("MomentShot", 0, seconds)
		_shot.follow_mode = 2  # SIMPLE: target + offset
		_shot.follow_target = _target_mark
		_shot.look_at_mode = 2  # SIMPLE: looks at the target
		_shot.look_at_target = _target_mark
		_host = PhantomCameraHost.new()
		_host.name = "MomentHost"
		_camera.add_child(_host)
	_target_mark.global_position = target.global_position
	_shot.follow_offset = offset
	_shot.look_at_offset = look_offset
	_shot.tween_resource.duration = seconds
	_shot.set_priority(10)


func _make_pcam(n: String, prio: int, seconds: float) -> Node3D:
	var pc := PhantomCamera3D.new()
	pc.name = n
	add_child(pc)
	pc.tween_resource.duration = seconds
	pc.tween_resource.transition = 1  # SINE
	pc.tween_resource.ease = 2  # EASE_IN_OUT
	pc.fov = _camera.fov
	pc.set_priority(prio)
	return pc


func _release(seconds: float) -> void:
	if _shot == null:
		queue_free()
		return
	_leaving = true
	_leave_left = seconds + 0.15
	_back.tween_resource.duration = seconds
	_back.fov = _camera.fov
	_shot.set_priority(0)


func _process(delta: float) -> void:
	if _target_mark and is_instance_valid(_target):
		_target_mark.global_position = _target.global_position
	if _ghost and _camera:
		# The spring arm places its children along the arm; keep the ghost's
		# turn in step with the real camera's parent so MIMIC looks the same way.
		_ghost.global_basis = _camera.get_parent().global_basis
	if _leaving:
		_leave_left -= delta
		if _leave_left <= 0.0:
			_end()


func _end() -> void:
	_leaving = false
	if _host:
		_host.queue_free()
	if _ghost:
		_ghost.queue_free()
	finished.emit()
	queue_free()


func _exit_tree() -> void:
	if _host and is_instance_valid(_host) and not _host.is_queued_for_deletion():
		_host.queue_free()
	if _ghost and is_instance_valid(_ghost) and not _ghost.is_queued_for_deletion():
		_ghost.queue_free()
