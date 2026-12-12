extends Node3D
## A care enclosure on the deck. Creatures put down inside it are in its care.
##
## Its settings decide which needs it meets. Each setting has a few options
## that the stations cycle through. Which option is right depends on the
## species (see species_db.gd).

const OPTIONS := {
	"food": ["fish", "insects", "berries"],
	"nook": ["none", "burrow", "leaves"],
	"basin": ["empty", "fresh", "sea"],
	"lamp": ["bright", "dusk", "day"],
}
const LABELS := {
	"fish": "sand eels", "insects": "beetles and worms", "berries": "berries",
	"none": "no nook", "burrow": "a dark burrow nook", "leaves": "a pile of dry leaves",
	"empty": "empty", "fresh": "fresh water", "sea": "seawater",
	"bright": "always bright", "dusk": "dim at dusk", "day": "dim by day",
}

## Size of the area on the floor, centred on this node.
@export var size: Vector2 = Vector2(10, 10)

var settings := {"food": "fish", "nook": "none", "basin": "empty", "lamp": "bright"}

@onready var burrow_visual: Node3D = $Burrow
@onready var leaves_visual: Node3D = $Leaves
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


func meets(setting: String, value: String) -> bool:
	return settings.get(setting, "") == value


func is_dimmed() -> bool:
	var t := GameClock.time_of_day
	var night := t >= 18.0 or t < 6.0
	match settings.lamp:
		"dusk":
			return night
		"day":
			return not night
	return false


func _process(_delta: float) -> void:
	lamp.light_energy = 0.25 if is_dimmed() else 2.0


## Re-applies the visuals after settings were changed from outside (loading).
func refresh() -> void:
	_update_visuals()


func _update_visuals() -> void:
	burrow_visual.visible = settings.nook == "burrow"
	leaves_visual.visible = settings.nook == "leaves"
	water_visual.visible = settings.basin != "empty"
	var mat := water_visual.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = Color(0.55, 0.85, 0.95) if settings.basin == "fresh" else Color(0.1, 0.45, 0.6)


func _next(setting: String) -> String:
	var opts: Array = OPTIONS[setting]
	return opts[(opts.find(settings[setting]) + 1) % opts.size()]


# --- Called by the care stations ------------------------------------------

func station_prompt(kind: String) -> String:
	match kind:
		"food":
			var p := patient()
			if p == null:
				return "Feeding bowl (no patient here)"
			if p.fed_today:
				return "Already fed today"
			return "E: Feed %s" % LABELS[settings.food]
		"food_type":
			return "E: Switch food (now: %s)" % LABELS[settings.food]
		"nook", "basin", "lamp":
			return "E: Change to %s (now: %s)" % [LABELS[_next(kind)], LABELS[settings[kind]]]
	return ""


func use_station(kind: String) -> void:
	match kind:
		"food":
			var p := patient()
			if p:
				p.feed(settings.food)
		"food_type":
			settings.food = _next("food")
			Events.notify("The bowl will get %s." % LABELS[settings.food])
		"nook", "basin", "lamp":
			settings[kind] = _next(kind)
			Events.notify({"nook": "The nook is now: %s.", "basin": "The basin now holds: %s.", "lamp": "The lamp is now: %s."}[kind] % LABELS[settings[kind]])
	_update_visuals()
