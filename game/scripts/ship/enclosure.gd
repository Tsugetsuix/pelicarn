extends Node3D
## A care enclosure on the deck. Creatures put down inside it are in its care.
##
## Its settings decide which needs it meets. Each setting has a few options
## that the stations cycle through. Which option is right depends on the
## species (see species_db.gd).

const OPTIONS := {
	"food": ["fish", "insects", "berries", "whole_fish", "fresh_greens", "lichen"],
	"nook": ["none", "burrow", "leaves", "high_branch", "spare_shells", "rock_ledge", "rock_den"],
	"basin": ["empty", "fresh", "sea", "dust_bath", "shallow_dish", "snow_bank"],
	"lamp": ["bright", "dusk", "day", "early_nights", "shade_at_noon"],
}
const LABELS := {
	"fresh_greens": "fresh greens", "lichen": "rock lichen",
	"rock_ledge": "a high rock ledge", "rock_den": "a rocky den",
	"dust_bath": "a dust bath", "shallow_dish": "shallow water", "snow_bank": "a snow bank",
	"early_nights": "dim from 16:00 to 08:00", "shade_at_noon": "dim at midday and after midnight",
	"whole_fish": "whole oily fish", "high_branch": "a high branch", "spare_shells": "spare shells",
	"fish": "sand eels", "insects": "insects and worms", "berries": "berries",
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
		"early_nights":
			return t >= 16 or t < 8
		"shade_at_noon":
			return (t >= 11 and t < 16) or t < 4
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
	$Ledge.visible = settings.nook == "rock_ledge"
	$Den.visible = settings.nook == "rock_den"
	$Perch.visible = settings.nook == "high_branch"
	$ShellTray.visible = settings.nook == "spare_shells"
	burrow_visual.visible = settings.nook == "burrow"
	leaves_visual.visible = settings.nook == "leaves"
	water_visual.visible = settings.basin != "empty"
	var mat := water_visual.material_override as StandardMaterial3D
	if mat:
		match settings.basin:
			"dust_bath": mat.albedo_color = Color("d59950")
			"snow_bank": mat.albedo_color = Color("e1f7ff")
			"shallow_dish", "fresh": mat.albedo_color = Color("87d9ef")
			_: mat.albedo_color = Color("19619b")
	water_visual.scale = Vector3(0.65, 1, 0.65) if settings.basin == "shallow_dish" else Vector3.ONE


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
