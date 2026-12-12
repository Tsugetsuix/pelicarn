extends Node
## Added under a carried thing by Carryable.on_picked_up. Eases the thing into
## the carrier's hands, then lets it sway and bob a little as they move.
## It only moves the thing relative to the hands; it removes itself as soon
## as the thing is put down.

const EASE_TIME := 0.15

var item: Node3D
var carrier: Node3D
var _from_pos := Vector3.ZERO
var _from_rot := Quaternion.IDENTITY
var _t := 0.0
var _phase := 0.0
var _tilt := Vector3.ZERO
var _lift := 0.0
var _wiggle := 0.0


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
	_apply(0.0)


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

	# Movement in the hands' frame: forward speed tips it back, turning and
	# strafing roll it, falling lifts it, walking bobs it.
	var vel := Vector3.ZERO
	if carrier is CharacterBody3D:
		vel = (carrier as CharacterBody3D).velocity
	var hands := item.get_parent() as Node3D
	var local_vel := hands.global_basis.inverse() * vel if hands else vel
	var flat_speed := Vector2(vel.x, vel.z).length()
	var walk := clampf(flat_speed / 5.0, 0.0, 1.5)
	_phase += delta * (5.0 + flat_speed * 1.4)
	var want_tilt := Vector3(
		clampf(local_vel.z * 0.025, -0.18, 0.18) + sin(_phase * 2.0) * 0.025 * walk,
		0.0,
		clampf(-local_vel.x * 0.03, -0.2, 0.2) + sin(_phase) * 0.05 * walk)
	var follow := 1.0 - exp(-10.0 * delta)
	_tilt = _tilt.lerp(want_tilt, follow)
	_lift = lerpf(_lift, clampf(-vel.y * 0.012, -0.08, 0.08), follow)
	var bob := absf(sin(_phase)) * 0.035 * walk

	var shake := 0.0
	if _wiggle > 0.0:
		_wiggle = maxf(0.0, _wiggle - delta)
		shake = sin(_wiggle * 40.0) * 0.22 * (_wiggle / 0.45)

	item.position = _from_pos * (1.0 - e) + Vector3(0.0, bob + _lift, 0.0)
	var sway := Quaternion.from_euler(Vector3(_tilt.x, shake, _tilt.z))
	item.quaternion = _from_rot.slerp(Quaternion.IDENTITY, e) * sway
