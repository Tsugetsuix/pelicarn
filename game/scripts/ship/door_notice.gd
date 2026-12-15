class_name DoorNotice
extends Node3D
## Round 7 (video 4:22-4:23): in flight the chest doors are shut and nothing
## said why. Three of these stand across the inside of the shut doors (made by
## gangway.gd, nodes `ChestDoors/Notice<n>`); while the doors are shut each is
## an interactable whose prompt says so, and E tells the player how to get off
## (dock at the helm near an island, or glide off the bow). This machine's
## player also gets the hint line once when walking up to the shut doors.
## interact() runs on the host like any other; its message goes to whoever
## pressed E (Events.notify is routed by Net).

## Said on E (and, shorter, as the hint line when walking up).
const TEXT := "The chest doors stay shut while Pelicarn flies. To get off, take the helm and dock near an island (the gangway comes down), or glide off the bow: hop onto the crates by the front rail, where the little umbrella signs are."
const HINT := "Doors shut while flying: dock at the helm near an island, or glide off the bow by the umbrella signs."
## Hint once per approach: within NEAR metres of the doors (ship-local z
## distance), again only after going further than FAR.
const NEAR := 3.2
const FAR := 6.0
## Ship-local z of the inside face of the shut doors.
const DOOR_Z := -19.85

var gangway: Node
var lead: bool = false
var _hinted: bool = false


func _ready() -> void:
	add_to_group("interactable")
	set_process(lead)


func shut() -> bool:
	return gangway != null and float(gangway.call("doors_open")) < 0.05


func get_prompt() -> String:
	return "E: Doors shut while flying"


func can_interact(_player: Node3D) -> bool:
	return shut()


func usable_while_carrying() -> bool:
	return true


func interact(_player: Node3D) -> void:
	if shut():
		Events.notify(TEXT)


## The lead notice shows this machine's player the hint line once per approach.
func _process(_delta: float) -> void:
	var ship := get_parent().get_parent() as Node3D if get_parent() else null
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	if ship == null or p == null:
		return
	var local := ship.to_local(p.global_position)
	var near := absf(local.x) < 5.6 and local.z > DOOR_Z and local.z - DOOR_Z < NEAR and absf(local.y - 8.0) < 2.0
	if not near or not shut():
		if not near and (local.z - DOOR_Z > FAR or absf(local.x) > 7.0 or not shut()):
			_hinted = false
		return
	if _hinted:
		return
	_hinted = true
	var hud := get_tree().get_first_node_in_group("hud")
	var obj: Variant = hud.get("objective") if hud else null
	if obj is Node and (obj as Node).has_method("show_hint") and String((obj as Node).call("hint_text")) == "":
		(obj as Node).call("show_hint", HINT, false, 8.0)
