extends Node
## Added under a carried thing by Carryable.on_picked_up. Eases the thing into
## the carrier's hands, then lets it sway and bob a little as they move.
## It only moves the thing relative to the hands; it removes itself as soon
## as the thing is put down.
##
## Careful carry (push 1 part B, concept 07): a small animal in its basket is
## held a little higher and further out (BASKET_HOLD; character_anim.gd puts
## both hands on the basket's sides), the basket is deeper (BASKET_SHAPE) so
## the animal sits in it and peeks out over the rim, breathing and looking
## about now and then (looks only, every machine).

const EASE_TIME := 0.15
const LIFT_TIME := 0.56  # guess, meet the hands as the back straightens
## Added to the carry point for a small animal's basket (metres: up, back).
const BASKET_HOLD := Vector3(0.0, 0.16, 0.05)
## The basket while carried: narrower and deeper (scale of its mesh).
const BASKET_SHAPE := Vector3(0.62, 1.7, 0.62)
## How far the animal sinks into the deeper basket, and how much it peeks up.
const PEEK_SINK := 0.02
const PEEK_UP := 0.035
## How far it looks left and right (radians), and how often (seconds).
const PEEK_TURN := 0.55
const PEEK_EVERY := 2.6
## Round 6 (video review): carried face-forward, a puffin showed the camera
## only its black back ("a featureless black snowman", "a bowling ball"). The
## animal turns this far (radians, ~110 degrees, its face to the carrier's
## left) inside its basket, so its face and side show from behind and in first
## person. A pose: every machine shows it.
const CARRY_TURN := 1.9
## Bigger animals in the crate turn less, so they stay inside it.
const CARRY_TURN_CRATE := 0.6

var item: Node3D
var carrier: Node3D
var _from_pos := Vector3.ZERO
var _from_rot := Quaternion.IDENTITY
var _t := 0.0
var _phase := 0.0
var _tilt := Vector3.ZERO
var _lift := 0.0
var _wiggle := 0.0
var _basket: Node3D = null
var _basket_pos := Vector3.ZERO
var _basket_scale := Vector3.ONE
var _hold := Vector3.ZERO
var grip := Vector3.ZERO
var _cart := false
var _model: Node
# Hold, grip, step damping and lift timing below are guesses.
var _peek_t := 0.0
var _peek_yaw := 0.0
var _peek_want := 0.0
var _peek_wait := 0.8
## The turn this carried animal gets (0 for things that aren't animals).
var _turn := 0.0


## Call right after the item was parented to the hands. `from` is where it
## was in the world just before.
func setup(the_item: Node3D, by: Node3D, from: Transform3D) -> void:
	item = the_item
	carrier = by
	var hands := item.get_parent() as Node3D
	if hands:
		var rel := hands.global_transform.affine_inverse() * from
		_from_pos = rel.origin
		_from_rot = rel.basis.orthonormalized().get_rotation_quaternion()
	_model = carrier.get_node_or_null("Visual/Model")
	if item.is_in_group("creature"):
		match item.call("size"):
			"small":
				grip = Vector3(0.22,0.07,0.04)
			"medium":
				_hold = Vector3(0,0.03,-0.09)
				grip = Vector3(0.405,0.17,0.21)
			"large":
				_cart = true
				_hold = Vector3(0,-hands.position.y,-0.84)
				grip = Vector3(0.27,0.96,0.63)
				_handles()
	_setup_basket()
	# A late snapshot can rebuild a held patient far from its old spawn.
	# Skip that impossible lift (3 m is a guess, beyond normal reach).
	if grip != Vector3.ZERO and _from_pos.length() > 3.0:
		_t = LIFT_TIME
	if item.is_in_group("creature") and item.get("body_visual") is Node3D:
		_turn = CARRY_TURN if _basket else CARRY_TURN_CRATE
	_apply(0.0)


## A small animal in its basket: hold it out, deepen the basket.
func _setup_basket() -> void:
	if item == null or not item.is_in_group("creature") or not item.has_method("size") \
			or str(item.call("size")) != "small":
		return
	_basket = item.get_node_or_null("Basket") as Node3D
	if _basket == null:
		return
	_hold = BASKET_HOLD
	_basket_pos = _basket.position
	_basket_scale = _basket.scale
	var height := 0.18
	var mi := _basket as MeshInstance3D
	if mi and mi.mesh:
		height = mi.mesh.get_aabb().size.y * _basket_scale.y
	_basket.scale = _basket_scale * BASKET_SHAPE
	# Its bottom stays where it was; the deeper sides come up round the animal.
	_basket.position = _basket_pos + Vector3(0.0, height * (BASKET_SHAPE.y - 1.0) * 0.5, 0.0)


func _exit_tree() -> void:
	if _basket and is_instance_valid(_basket):
		_basket.scale = _basket_scale
		_basket.position = _basket_pos
		_basket = null
		# The animal back on its resting spot (no peek left over).
		var body := item.get("body_visual") as Node3D if item and is_instance_valid(item) else null
		var rest: Variant = item.get("_rest_y") if body else null
		if body and rest != null:
			body.position.y = float(rest)
			body.rotation.y = 0.0
	elif _turn != 0.0 and item and is_instance_valid(item):
		var b := item.get("body_visual") as Node3D
		if b:
			b.rotation.y = 0.0


## A quick side-to-side "no" shake, e.g. when there's no room to put it down.
func refuse() -> void:
	_wiggle = 0.45


func _process(delta: float) -> void:
	_apply(delta)


func _apply(delta: float) -> void:
	if item == null or not is_instance_valid(item) or carrier == null \
			or not is_instance_valid(carrier) or item.get("carrier") != carrier:
		queue_free()
		return
	_t += delta
	var k := clampf(_t / EASE_TIME, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	if grip != Vector3.ZERO:
		e = smoothstep(0.11,LIFT_TIME,_t)

	# Movement in the hands' frame: forward speed tips it back, turning and
	# strafing roll it, falling lifts it, walking bobs it.
	var vel := Vector3.ZERO
	if carrier is CharacterBody3D:
		vel = (carrier as CharacterBody3D).velocity
	var hands := item.get_parent() as Node3D
	var local_vel := hands.global_basis.inverse() * vel if hands else vel
	var flat_speed := Vector2(vel.x, vel.z).length()
	var walk := clampf(flat_speed / 5.0, 0.0, 1.5)
	if is_instance_valid(_model) and _model.get("motion"):
		_phase = _model.motion.phase
	else:
		_phase += delta * (5.0 + flat_speed * 1.4)
	var want_tilt := Vector3(
		clampf(local_vel.z * 0.025, -0.18, 0.18) + sin(_phase * 2.0) * 0.025 * walk,
		0.0,
		clampf(-local_vel.x * 0.03, -0.2, 0.2) + sin(_phase) * 0.05 * walk)
	var follow := 1.0 - exp(-10.0 * delta)
	_tilt = _tilt.lerp(want_tilt, follow)
	_lift = lerpf(_lift, clampf(-vel.y * 0.012, -0.08, 0.08), follow)
	var bob := -cos(2.0 * (_phase - 0.42)) * 0.045 * walk
	if grip != Vector3.ZERO:
		_tilt *= 0.68
	if _cart:
		bob *= 0.12
		_tilt *= 0.05
		_lift = 0.0
		if hands:
			_hold.y = -hands.position.y

	var shake := 0.0
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta)
		shake = sin(_wiggle * 40.0) * 0.22 * (_wiggle / 0.45)

	item.position = _from_pos * (1.0 - e) + _hold * e + Vector3(0.0, bob + _lift, 0.0)
	var sway := Quaternion.from_euler(Vector3(_tilt.x, shake, _tilt.z))
	item.quaternion = _from_rot.slerp(Quaternion.IDENTITY, e) * sway
	if _basket:
		_peek(delta)
	elif _turn != 0.0:
		_face_out()


## Turns the animal (not its crate) so its face shows, eased in with the lift.
## creature.gd rewrites the rotation each frame while it wriggles: add to it
## then; otherwise set it outright.
func _face_out() -> void:
	var body := item.get("body_visual") as Node3D
	if body == null:
		return
	var turn := _turn * clampf(_t / (EASE_TIME * 2.0), 0.0, 1.0)
	if float(item.get("wriggle")) > 0.12:
		body.rotation.y += turn
	else:
		body.rotation.y = turn


## The animal peeks out over the rim: breathes, pops up a little and looks
## about now and then (after its startled hop on being picked up).
func _peek(delta: float) -> void:
	_peek_t += delta
	if _peek_t < 0.5:
		_face_out()
		return
	var body := item.get("body_visual") as Node3D
	var rest: Variant = item.get("_rest_y")
	if body == null or rest == null:
		return
	_peek_wait -= delta
	if _peek_wait <= 0.0:
		_peek_wait = randf_range(PEEK_EVERY * 0.6, PEEK_EVERY * 1.4)
		_peek_want = 0.0 if absf(_peek_want) > 0.01 else randf_range(-PEEK_TURN, PEEK_TURN)
	_peek_yaw = lerpf(_peek_yaw, _peek_want, 1.0 - exp(-4.0 * delta))
	var up := absf(_peek_yaw) / PEEK_TURN
	body.position.y = float(rest) - PEEK_SINK + PEEK_UP * up + sin(_peek_t * 2.4) * 0.004
	# A wriggling animal sets its own turn (creature.gd); a calm one looks about.
	# Either way it sits turned (CARRY_TURN) so its face shows.
	var turn := _turn * clampf(_t / (EASE_TIME * 2.0), 0.0, 1.0)
	if float(item.get("wriggle")) <= 0.12:
		body.rotation.y = _peek_yaw + turn
	else:
		body.rotation.y += turn

## Removable push bar on the cart, never part of the animal or its collider.
func _handles() -> void:
	var bar := Node3D.new()
	bar.name = "PushBar"
	item.add_child(bar)
	tree_exiting.connect(bar.queue_free)
	for i in [-1,0,1]:
		var part := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.055,0.77,0.055) if i else Vector3(0.77,0.065,0.065)
		part.mesh = box
		part.position = Vector3(i*0.32,0.58,0.57) if i else Vector3(0,0.96,0.63)
		part.rotation.x = 0.16 if i else 0.0
		part.material_override = item.get_node("CarryGear").get_child(0).material_override
		bar.add_child(part)
