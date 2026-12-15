extends Node
## The gangway and chest doors (concept A, Romke 2026-12-13): docked, the chest
## doors stand open and the gangway reaches down to the landing; when the ship
## leaves a dock (autopilot or flying by hand) the gangway slides back into the
## bow and the doors close; docking opens them again.
##
## Child "Gangway" of the ship, added by `attach(ship)` from pelicarn_ship.gd.
## Every machine works it out from state it already has (`ship.traveling`,
## `ship.is_flying_free()`), so nothing extra is synced. It moves the collider
## `BeakRamp` and the visual `Model/.../RampFrame` together, and the door
## leaves `DoorL`/`DoorR`; a door collider closes the doorway while shut.

const SECONDS := 3.0          # whole open or close, doors then gangway
const DOOR_OPEN_DEG := 100.0
const FLAT_ANGLE := deg_to_rad(18.0)  # BeakRamp's tilt
const STOW_DROP := 0.85       # lower the flattened gangway under the head room floor
const STOW_SLIDE := 21.4      # then slide it this far back into the bow
## Round 7 (video 4:22-4:23): a camera-only slab (CameraKeepOut) this thick,
## just inside the door plane, is on whenever the doors aren't fully open
## (`DOOR_CAM_BELOW`), so the camera stays out of the gap between the leaves
## while they swing too (ChestDoorBlock only blocks once they're shut). When
## shut it sits inside ChestDoorBlock, so the camera rests where it did.
## DoorNotice interactables (`ChestDoors/Notice<n>`) at these ship-local x
## stand on the inside saying why they're shut.
const DOOR_CAM_THICK := 0.15
const DOOR_CAM_BELOW := 0.95  # doors_open() (eased) under this: slab on
const NOTICE_X: Array[float] = [-3.6, 0.0, 3.6]

var ship: Node3D
var deployed := 1.0           # 1 = doors open and gangway out, 0 = stowed and shut
var _ramp: CSGShape3D
var _ramp_rest: Transform3D   # ship-local
var _ramp_visual: Node3D
var _visual_rest: Transform3D # ship-local
var _hinge: Vector3           # ship-local, the gangway's top end
var _doors: Array = []        # [node, rest basis (ship-local transform), sign]
var _door_block: StaticBody3D
var _door_cam: StaticBody3D


static func attach(s: Node3D) -> Node:
	var g: Node = load("res://scripts/ship/gangway.gd").new()
	g.name = "Gangway"
	g.ship = s
	s.add_child(g)
	return g


func _ready() -> void:
	_ramp = ship.get_node_or_null("BeakRamp") as CSGShape3D
	if _ramp:
		_ramp_rest = _ramp.transform
		_hinge = _ramp_rest * Vector3(0, 0, _ramp_size_z() * 0.5)
	var model := ship.get_node_or_null("Model")
	if model:
		_ramp_visual = model.find_child("RampFrame", true, false) as Node3D
		for nm in ["DoorL", "DoorR"]:
			var d := model.find_child(nm, true, false) as Node3D
			if d:
				_doors.append([d, d.transform, 1.0 if nm == "DoorL" else -1.0])
	if _ramp_visual:
		_visual_rest = ship.global_transform.affine_inverse() * _ramp_visual.global_transform
	_make_door_block()
	deployed = 1.0 if is_docked() else 0.0
	_apply()


func _ramp_size_z() -> float:
	var b := _ramp as CSGBox3D
	return b.size.z if b else 21.6


func _make_door_block() -> void:
	_door_block = StaticBody3D.new()
	_door_block.name = "ChestDoorBlock"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(11.0, 6.5, 0.4)
	cs.shape = box
	_door_block.add_child(cs)
	_door_block.position = Vector3(0, 11.25, -20.2)
	ship.add_child.call_deferred(_door_block)
	# Camera-only slab in the door plane, ending at the block's inner face
	# (z -20.0).
	_door_cam = StaticBody3D.new()
	_door_cam.name = "ChestDoorCameraKeepOut"
	_door_cam.collision_layer = 0
	_door_cam.collision_mask = 0
	var ccs := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(11.0, 6.5, DOOR_CAM_THICK)
	ccs.shape = cbox
	_door_cam.add_child(ccs)
	_door_cam.position = Vector3(0, 11.25, -20.0 - DOOR_CAM_THICK * 0.5)
	ship.add_child.call_deferred(_door_cam)
	var notices := Node3D.new()
	notices.name = "ChestDoors"
	for i in NOTICE_X.size():
		var n := DoorNotice.new()
		n.name = "Notice%d" % i
		n.gangway = self
		n.lead = is_zero_approx(NOTICE_X[i])  # the middle one gives the hint line
		n.position = Vector3(NOTICE_X[i], 9.3, DoorNotice.DOOR_Z + 0.2)
		notices.add_child(n)
	ship.add_child.call_deferred(notices)


## Docked = at an anchor, not on the autopilot and not flown by hand.
func is_docked() -> bool:
	if ship.get("traveling"):
		return false
	if ship.has_method("is_flying_free") and ship.is_flying_free():
		return false
	return true


func _physics_process(delta: float) -> void:
	var target := 1.0 if is_docked() else 0.0
	if is_equal_approx(deployed, target):
		return
	deployed = move_toward(deployed, target, delta / SECONDS)
	_apply()


## 0..1 how far the doors are open, and how far the gangway is out.
func doors_open() -> float:
	return clampf(deployed * 2.0, 0.0, 1.0)


func gangway_out() -> float:
	return clampf(deployed * 2.0 - 1.0, 0.0, 1.0)


## The gangway's ship-local offset for `out` (1 = down to the landing).
func _ramp_delta(out: float) -> Transform3D:
	var stow := 1.0 - out
	var flat := clampf(stow / 0.45, 0.0, 1.0)      # first lift it level about the hinge
	var slide := clampf((stow - 0.45) / 0.55, 0.0, 1.0)  # then slide it into the bow
	flat = flat * flat * (3.0 - 2.0 * flat)
	slide = slide * slide * (3.0 - 2.0 * slide)
	var rot := Transform3D(Basis(Vector3.RIGHT, FLAT_ANGLE * flat), Vector3.ZERO)
	var about_hinge := Transform3D(Basis(), _hinge) * rot * Transform3D(Basis(), -_hinge)
	var move := Vector3(0, -STOW_DROP * flat, STOW_SLIDE * slide)
	return Transform3D(Basis(), move) * about_hinge


func _apply() -> void:
	var out := gangway_out()
	var delta := _ramp_delta(out)
	if _ramp:
		_ramp.transform = delta * _ramp_rest
		_ramp.use_collision = out >= 0.999
	if _ramp_visual:
		_ramp_visual.global_transform = ship.global_transform * delta * _visual_rest
		_ramp_visual.visible = out > 0.001
	var o := doors_open()
	o = o * o * (3.0 - 2.0 * o)
	for d in _doors:
		var node: Node3D = d[0]
		var rest: Transform3D = d[1]
		node.transform = Transform3D(rest.basis.rotated(Vector3.UP, deg_to_rad(DOOR_OPEN_DEG) * o * float(d[2])), rest.origin)
	if _door_block:
		_door_block.process_mode = Node.PROCESS_MODE_INHERIT
		for c in _door_block.get_children():
			(c as CollisionShape3D).disabled = o > 0.05
	if _door_cam:
		_door_cam.collision_layer = CameraKeepOut.LAYER if o < DOOR_CAM_BELOW else 0
