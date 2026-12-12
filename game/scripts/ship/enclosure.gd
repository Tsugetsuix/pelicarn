extends Node3D
## A care enclosure on the deck. Creatures put down inside it are in its care.
##
## Its settings decide which needs it meets. Each setting has a few options
## that the stations cycle through. Which option is right depends on the
## species (see species_db.gd).

const OPTIONS := {
	"food": ["fish", "insects", "berries", "whole_fish", "fresh_greens", "lichen",
		"shellfish", "sea_greens", "scraps", "grain", "nuts", "worms_grubs", "small_prey",
		"milk_bottle", "night_nectar", "cloud_moss", "sky_plankton"],
	"nook": ["none", "burrow", "leaves", "high_branch", "spare_shells", "rock_ledge", "rock_den",
		"tree_hollow", "tall_cover", "ground_nest", "sand_haulout", "roof_eaves", "basking_rock",
		"boiler_nook", "cloud_canopy"],
	"basin": ["empty", "fresh", "sea", "dust_bath", "shallow_dish", "snow_bank",
		"pool_sea", "mud_wallow", "mist_spray"],
	"lamp": ["bright", "dusk", "day", "early_nights", "shade_at_noon", "late_dark", "early_dawn"],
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
	"bright": "always bright",
	"shellfish": "mussels and small crabs", "sea_greens": "seagrass and seaweed",
	"scraps": "shore scraps", "grain": "grain and seeds", "nuts": "nuts and acorns",
	"worms_grubs": "worms, grubs and snails", "small_prey": "mice and voles",
	"milk_bottle": "a warm milk bottle", "night_nectar": "night-flower nectar",
	"cloud_moss": "silvery cloud moss", "sky_plankton": "sky plankton",
	"tree_hollow": "a snug tree hollow", "tall_cover": "tall reeds and bracken",
	"ground_nest": "a down-lined ground nest", "sand_haulout": "a sandbar to rest on",
	"roof_eaves": "a spot under the eaves", "basking_rock": "a warm basking rock",
	"boiler_nook": "a nook by the boiler pipes", "cloud_canopy": "a misty cloud canopy",
	"pool_sea": "a deep seawater pool", "mud_wallow": "a mud wallow", "mist_spray": "a fine mist",
	"late_dark": "fully dark late at night", "early_dawn": "light from 04:00, quiet from 15:00", "dusk": "dim at dusk", "day": "dim by day",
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
		"late_dark":
			return t >= 22 or t < 4 or (t >= 9 and t < 17)
		"early_dawn":
			return t >= 15 or t < 4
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
	# Placeholder looks: newer nooks borrow the closest existing prop.
	var n: String = settings.nook
	$Ledge.visible = n in ["rock_ledge", "roof_eaves", "sand_haulout"]
	$Den.visible = n in ["rock_den", "basking_rock", "boiler_nook"]
	$Perch.visible = n in ["high_branch", "tree_hollow", "cloud_canopy"]
	$ShellTray.visible = n == "spare_shells"
	burrow_visual.visible = n == "burrow"
	leaves_visual.visible = n in ["leaves", "tall_cover", "ground_nest"]
	water_visual.visible = settings.basin != "empty"
	var mat := water_visual.material_override as StandardMaterial3D
	if mat:
		match settings.basin:
			"dust_bath": mat.albedo_color = Color("d59950")
			"snow_bank": mat.albedo_color = Color("e1f7ff")
			"mud_wallow": mat.albedo_color = Color("6b4a2e")
			"mist_spray": mat.albedo_color = Color("d4eef7")
			"shallow_dish", "fresh": mat.albedo_color = Color("87d9ef")
			_: mat.albedo_color = Color("19619b")
	water_visual.scale = Vector3(0.65, 1, 0.65) if settings.basin == "shallow_dish" else Vector3.ONE


## Sets one setting directly (used by the option picker).
func set_option(setting: String, value: String) -> void:
	if value not in OPTIONS.get(setting, []):
		return
	if not multiplayer.is_server():
		get_node("/root/Net").request_set_option(self, setting, value)  # co-op: the host decides
		return
	settings[setting] = value
	if setting == "food":
		Events.notify("The bowl will get %s." % LABELS[value])
	else:
		Events.notify({"nook": "The nook is now: %s.", "basin": "The basin now holds: %s.", "lamp": "The lamp is now: %s."}[setting] % LABELS[value])
	_update_visuals()
	_show_change(setting)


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
			return "E: Choose food (now: %s)" % LABELS[settings.food]
		"nook", "basin", "lamp":
			return "E: Choose %s (now: %s)" % [{"nook": "a nook", "basin": "what goes in the basin", "lamp": "the lamp times"}[kind], LABELS[settings[kind]]]
	return ""


func use_station(kind: String) -> void:
	match kind:
		"food":
			var p := patient()
			if p and p.feed(settings.food):
				_float_at("food", "Fed: " + LABELS[settings.food])
		"food_type":
			settings.food = _next("food")
			Events.notify("The bowl will get %s." % LABELS[settings.food])
		"nook", "basin", "lamp":
			settings[kind] = _next(kind)
			Events.notify({"nook": "The nook is now: %s.", "basin": "The basin now holds: %s.", "lamp": "The lamp is now: %s."}[kind] % LABELS[settings[kind]])
	_update_visuals()
	if kind != "food":
		_show_change("food" if kind == "food_type" else kind)


# --- Feedback when a setting changes ---------------------------------------

const SETTING_NAMES := {"food": "Food", "nook": "Nook", "basin": "Basin", "lamp": "Lamp"}
## Which station shows each setting.
const SETTING_STATION := {"food": "food_type", "nook": "nook", "basin": "basin", "lamp": "lamp"}


## Floats "Nook: a dark burrow nook" up from the station that changed.
func _show_change(setting: String) -> void:
	if not SETTING_NAMES.has(setting):
		return
	_float_at(SETTING_STATION[setting], "%s: %s" % [SETTING_NAMES[setting], LABELS.get(settings[setting], settings[setting])])


func _float_at(station_kind: String, text: String) -> void:
	var at: Node3D = self
	for c in get_children():
		if c.get("kind") == station_kind and c.get("enclosure") == self:
			at = c
			break
	if at != self:
		InteractFX.press(at)
	InteractFX.float_text(at, text, 3.0 if station_kind == "lamp" else 1.7)
