extends StaticBody3D
## One personal touch in a crew cabin (blanket, pennant, rug, lamp, plant) or
## the keepsake shelf. E cycles the touch to the next option the owner has
## unlocked (Keepsakes.cycle); the shelf lists your keepsakes. Only the cabin's
## owner can change it. Built by scripts/ship/crew_cabins.gd.
##
## Co-op: interact() runs on the host (Net.request_interact), which changes
## Keepsakes; every machine redraws the cabin from the "keepsakes" section.

var cabin: int = 0
## A key of Keepsakes.TOUCHES, "shelf", or "photo" (the frame on the back wall:
## E pins your newest photo from the photo camera, see Livery).
var key: String = "blanket"


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 1


func _keepsakes() -> Node:
	return get_node_or_null("/root/Keepsakes")


func can_interact(player: Node3D) -> bool:
	var k := _keepsakes()
	return k != null and k.can_change(cabin, player)


func get_prompt() -> String:
	var k := _keepsakes()
	if k == null:
		return ""
	if key == "photo":
		return "E: Pin up your newest photo"
	if key == "shelf":
		var n: int = k.trophy_count(k.owner_of(cabin))
		return "E: Look at your keepsakes (%d)" % n if n > 0 else "E: Keepsake shelf"
	var label: String = k.TOUCHES[key][0]
	return "E: Change %s (%s)" % [label.to_lower(), k.option_name(key, k.touch(cabin, key)).to_lower()]


func interact(player: Node3D) -> void:
	var k := _keepsakes()
	if k == null:
		return
	InteractFX.press(self)
	if key == "photo":
		var lv := get_node_or_null("/root/Livery")
		if lv:
			lv.ask_photo(player)
		return
	if key == "shelf":
		var mine: Array = k.trophies_of(k.owner_of(cabin))
		if mine.is_empty():
			Events.notify("Your keepsake shelf is empty. Every animal you set free leaves you something.")
			return
		var names: Array = []
		for t in mine.slice(0, 4):
			names.append("%s (day %d)" % [k.keepsake_name(str(t.species)), int(t.day)])
		var more := "" if mine.size() <= 4 else ", and %d more" % (mine.size() - 4)
		Events.notify("Your keepsakes: %s%s." % [", ".join(names), more])
		return
	k.cycle(cabin, key, player)
