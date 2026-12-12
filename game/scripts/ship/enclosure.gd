extends Node3D
## A care enclosure on the deck. Creatures put down inside it are in its care.
##
## Its settings (nook, basin, evening lamp) decide which needs it meets.

## Size of the area on the floor, centred on this node.
@export var size: Vector2 = Vector2(10, 12)

var has_nook: bool = false
## "empty", "fresh" or "sea".
var basin: String = "empty"
var evening_dimming: bool = false

@onready var nook_visual: Node3D = $Nook
@onready var water_visual: GeometryInstance3D = $Basin/Water
@onready var lamp: OmniLight3D = $LampPost/Light


func _ready() -> void:
	add_to_group("enclosure")
	_update_visuals()


func contains(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.y * 0.5 and p.y > -1.0 and p.y < 3.0


func patient() -> Node3D:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.enclosure == self:
			return c
	return null


## Whether this enclosure meets a need (food is handled by the creature).
func meets(need_id: String) -> bool:
	match need_id:
		"shelter":
			return has_nook
		"bath":
			return basin == "sea"
		"bedtime":
			return evening_dimming
	return false


func is_evening() -> bool:
	return GameClock.time_of_day >= 18.0 or GameClock.time_of_day < 6.0


func _process(_delta: float) -> void:
	var bright := not (evening_dimming and is_evening())
	lamp.light_energy = 2.0 if bright else 0.25


## Re-applies the visuals after settings were changed from outside (loading).
func refresh() -> void:
	_update_visuals()


func _update_visuals() -> void:
	nook_visual.visible = has_nook
	water_visual.visible = basin != "empty"
	var mat := water_visual.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = Color(0.55, 0.85, 0.95) if basin == "fresh" else Color(0.1, 0.45, 0.6)


# --- Called by the care stations ------------------------------------------

func station_prompt(kind: String) -> String:
	match kind:
		"food":
			var p := patient()
			if p == null:
				return "Feeding bowl (no patient yet)"
			return "Already fed today" if p.fed_today else "E: Feed sand eels"
		"nook":
			return "E: Remove the burrow nook" if has_nook else "E: Build a burrow nook"
		"basin":
			match basin:
				"empty":
					return "E: Fill basin with fresh water"
				"fresh":
					return "E: Refill basin with seawater"
				_:
					return "E: Empty the basin"
		"lamp":
			return "E: Stop dimming the lamp in the evening" if evening_dimming else "E: Dim the lamp in the evening"
	return ""


func use_station(kind: String) -> void:
	match kind:
		"food":
			var p := patient()
			if p and p.feed():
				Events.notify("You feed the %s some sand eels." % p.species_short_name())
		"nook":
			has_nook = not has_nook
			Events.notify("You build a dark, cosy burrow nook." if has_nook else "You take the nook apart.")
		"basin":
			basin = {"empty": "fresh", "fresh": "sea", "sea": "empty"}[basin]
			Events.notify({"fresh": "The basin is full of fresh water.", "sea": "The basin is full of seawater.", "empty": "The basin is empty."}[basin])
		"lamp":
			evening_dimming = not evening_dimming
			Events.notify("The lamp will dim at dusk." if evening_dimming else "The lamp will stay bright in the evening.")
	_update_visuals()
