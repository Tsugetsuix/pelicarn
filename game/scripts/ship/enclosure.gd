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

## "bowl": food put out before a patient arrived, still waiting to be eaten.
var settings := {"food": "fish", "nook": "none", "basin": "empty", "lamp": "bright", "mess": 0, "swept": false, "bowl": false}

@onready var burrow_visual: Node3D = $Burrow
@onready var leaves_visual: Node3D = $Leaves
@onready var water_visual: GeometryInstance3D = $Basin/Water
@onready var lamp: OmniLight3D = $LampPost/Light


const MessScript := preload("res://scripts/care/care_mess.gd")
## Where droppings can appear (pen-local x, z); `settings.mess` is a bitmask.
const MESS_SPOTS := [Vector2(-1.3, -1.4), Vector2(1.6, 0.7), Vector2(-0.6, 2.1), Vector2(2.0, -1.9)]
## The hour each morning when a patient's pen gets a little messy.
const MESS_HOUR := 5

var _dial: Node3D = null
var _food_heap: MeshInstance3D = null
var _dial_index: int = -1

# --- The pen answers your care (push 1; looks only, every machine) ------------
## Lamp brightness (0..1) when the lamp is dimmed by its setting; a "fully
## dark" setting goes all the way off. 1 = on.
const LAMP_DIM := 0.28
const LAMP_OFF := 0.0
## The lamp's OmniLight energy when fully on.
const LAMP_ENERGY := 2.2
## How fast the lamp brightens or dims (share of the way per second).
const LAMP_FADE := 1.4
## Size of the warm pool of light on the floor under the lamp (m), and how
## strong it reads by day (shaders/pen_lamp_pool.gdshader `strength`).
const LAMP_POOL_SIZE := 4.6
const LAMP_POOL_STRENGTH := 0.42
## Basin fills that are water (ripple and shine); the rest are dry or muddy.
const WET_FILLS := {"fresh": 1.0, "sea": 1.0, "pool_sea": 1.0, "shallow_dish": 1.0, "mist_spray": 0.8, "mud_wallow": 0.35}
## How fast stirred water calms down again (per second).
const STIR_CALM := 0.7
## The food heap at its fullest (scale of the food_bowl.glb heap in the bowl).
const FOOD_SCALE := 1.8

var _lamp_shown: float = -1.0
var _lamp_pool: MeshInstance3D = null
var _globe: MeshInstance3D = null
var _globe_mat: StandardMaterial3D = null
var _water_mat: ShaderMaterial = null
var _stir: float = 0.0
var _meal_shown: float = 0.0


func _ready() -> void:
	add_to_group("enclosure")
	_build_glass_walls()
	_build_care_bits()
	PenDressing.attach(self)  # habitat looks from the patient and settings (round 7)
	PenSign.attach(self)  # name board by the doorway (round 9)
	GameClock.hour_changed.connect(_on_hour)
	_update_visuals()


# --- Greenhouse walls (round 5 video review: you could walk through the glass) ---

## Size of the glass house in `assets/ship/greenhouse.glb` (tools/art/ship/greenhouse.py):
## half width, wall height, arch rise, half length, doorway half width and height.
const GLASS_W := 5.4
const GLASS_WALL := 2.1
const GLASS_RISE := 2.5
const GLASS_L := 5.3
const GLASS_DOOR_W := 1.9
const GLASS_DOOR_H := 3.15
const GLASS_THICK := 0.16


## Invisible colliders that follow the glass: both long sides and the arched
## roof, the closed back gable, and the front gable around the doorway (the
## gate stays open). The camera's spring arm hits them too, so the camera
## never ends up on the other side of the glass from its player.
func _build_glass_walls() -> void:
	if has_node("GlassWalls"):
		return
	var body := StaticBody3D.new()
	body.name = "GlassWalls"
	body.set_meta("surface", "wood")
	add_child(body)
	var length := GLASS_L * 2.0
	# Long sides: a straight wall, then the arch in segments up to the ridge.
	for sx: float in [-1.0, 1.0]:
		_glass_box(body, Vector3(sx * GLASS_W, GLASS_WALL * 0.5, 0.0), Vector3(GLASS_THICK, GLASS_WALL, length), 0.0)
		var steps := 6
		for i in steps:
			var a0 := PI * 0.5 * float(i) / steps
			var a1 := PI * 0.5 * float(i + 1) / steps
			var p0 := Vector2(GLASS_W * cos(a0), GLASS_WALL + GLASS_RISE * sin(a0))
			var p1 := Vector2(GLASS_W * cos(a1), GLASS_WALL + GLASS_RISE * sin(a1))
			var mid := (p0 + p1) * 0.5
			var seg := p1 - p0
			# Box lies along the segment in the x/y plane (roll about z).
			var roll := atan2(seg.y, seg.x)
			_glass_box(body, Vector3(sx * mid.x, mid.y, 0.0), Vector3(seg.length() + 0.08, GLASS_THICK, length), roll * sx)
	# Gables: horizontal bands that follow the arch.
	for sz: float in [-1.0, 1.0]:
		var z := sz * GLASS_L
		var front := sz < 0.0
		var y := 0.0
		while y < GLASS_WALL + GLASS_RISE - 0.05:
			var band := 0.5
			var top := minf(y + band, GLASS_WALL + GLASS_RISE)
			if front and y < GLASS_DOOR_H:
				top = minf(top, GLASS_DOOR_H)  # the glass above the doorway starts right at its top
			var half := _glass_half_width(top)
			if front and y < GLASS_DOOR_H:
				# Panels either side of the doorway.
				var w := half - GLASS_DOOR_W
				if w > 0.05:
					for sx: float in [-1.0, 1.0]:
						_glass_box(body, Vector3(sx * (GLASS_DOOR_W + w * 0.5), (y + top) * 0.5, z), Vector3(w, top - y, GLASS_THICK), 0.0)
			elif half > 0.05:
				_glass_box(body, Vector3(0.0, (y + top) * 0.5, z), Vector3(half * 2.0, top - y, GLASS_THICK), 0.0)
			y = top


## Half width of the glass at height y (straight walls, then the arch).
func _glass_half_width(y: float) -> float:
	if y <= GLASS_WALL:
		return GLASS_W
	return GLASS_W * cos(asin(minf(1.0, (y - GLASS_WALL) / GLASS_RISE)))


func _glass_box(body: StaticBody3D, pos: Vector3, box_size: Vector3, roll: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	shape.position = pos
	shape.rotation = Vector3(0.0, 0.0, roll)
	body.add_child(shape)


func contains(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) <= size.x * 0.5 and absf(p.z) <= size.y * 0.5 and p.y > -1.0 and p.y < 3.0


func patient() -> Node3D:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.enclosure == self:
			return c
	return null


## True while another patient that lived here is carried or being treated:
## the pen is kept for it, so nobody settles a new patient in meanwhile.
func held_for_other(other: Node = null) -> bool:
	for c in get_tree().get_nodes_in_group("creature"):
		if c == other or c.get("pen_home") != self or c.enclosure != null:
			continue
		if c.carrier != null or c.in_treatment:
			return true
	return false


## Free for a new patient: nobody in it and nobody it is kept for.
func is_free() -> bool:
	return patient() == null and not held_for_other()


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


## How bright the lamp is now by its setting and the clock (0 off .. 1 on).
func lamp_level() -> float:
	if not is_dimmed():
		return 1.0
	return LAMP_OFF if settings.lamp == "late_dark" else LAMP_DIM


## Share of a meal left in the bowl (0..1): today's meal going down bite by
## bite as the patient eats (care_mood.gd), or food waiting for a patient.
func meal_left() -> float:
	var p := patient()
	if p and bool(p.get("fed_today")):
		var mood: Node = p.get("care_mood")
		return float(mood.call("meal_left")) if mood and mood.has_method("meal_left") else 1.0
	return 1.0 if bool(settings.get("bowl", false)) else 0.0


## Looks only: rings spread across the basin (an animal drinks or splashes in).
func stir_water(amount: float) -> void:
	_stir = clampf(maxf(_stir, amount), 0.0, 1.0)


func _process(delta: float) -> void:
	# The lamp eases between on, dim and off (every machine, from the setting).
	var want := lamp_level()
	_lamp_shown = want if _lamp_shown < 0.0 else move_toward(_lamp_shown, want, delta * LAMP_FADE)
	lamp.light_energy = LAMP_ENERGY * _lamp_shown
	lamp.visible = _lamp_shown > 0.01
	if _lamp_pool:
		(_lamp_pool.material_override as ShaderMaterial).set_shader_parameter("level", _lamp_shown)
		_lamp_pool.visible = _lamp_shown > 0.01
	if _globe_mat:
		_globe_mat.emission_energy_multiplier = 0.15 + 2.6 * _lamp_shown
		_globe_mat.albedo_color = Color(0.42, 0.36, 0.28).lerp(Color(1.0, 0.88, 0.6), _lamp_shown)
	# Food shows in the bowl and goes down as it is eaten (every machine).
	if _food_heap:
		var left := meal_left()
		_meal_shown = move_toward(_meal_shown, left, delta * 1.6) if left < _meal_shown else left
		_food_heap.visible = _meal_shown > 0.02
		var food_art := _food_heap.get_node_or_null("FoodModel") as Node3D
		var k := _meal_shown
		var sc := Vector3(lerpf(0.5, 1.0, k), lerpf(0.3, 1.0, k), lerpf(0.5, 1.0, k))
		if food_art:
			food_art.scale = sc * FOOD_SCALE
		else:
			_food_heap.scale = sc
	if _water_mat:
		_stir = move_toward(_stir, 0.0, delta * STIR_CALM)
		_water_mat.set_shader_parameter("stir", _stir)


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
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load("res://shaders/pen_water.gdshader")
		water_visual.material_override = _water_mat
	_water_mat.set_shader_parameter("tint", CareItem.fill_color(str(settings.basin)))
	_water_mat.set_shader_parameter("wet", float(WET_FILLS.get(str(settings.basin), 0.0)))
	water_visual.scale = Vector3(0.65, 1, 0.65) if settings.basin == "shallow_dish" else Vector3.ONE
	_update_care_bits()


## Sets one setting directly. The single place a care setting changes: the
## hands-on actions (bowl, bucket, nook kit, lamp dial) all end up here.
func set_option(setting: String, value: String, quiet: bool = false) -> void:
	if value not in OPTIONS.get(setting, []):
		return
	if not multiplayer.is_server():
		get_node("/root/Net").request_set_option(self, setting, value)  # co-op: the host decides
		return
	settings[setting] = value
	if quiet:
		pass
	elif setting == "food":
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


func _float_at(station_kind: String, _text: String) -> void:
	var at: Node3D = self
	for c in get_children():
		if c.get("kind") == station_kind and c.get("enclosure") == self:
			at = c
			break
	# Round 6 video review: floating words cut off at the screen top and
	# competed with the toasts; the station's press is the feedback now
	# (`_text` is kept for callers and tests).
	if at != self:
		InteractFX.press(at)


# --- Hands-on care (see CLAUDE.md "Hands-on care") ----------------------------
# Every action runs on the host (stations call these from interact()) and ends
# in set_option(), so the settings stay the one record of the pen.

## Host: `item` (food) goes into the bowl. Returns true if it was used.
func put_food(item: CareItem) -> bool:
	var p := patient()
	var bowl := _station_node("food")
	if p and p.fed_today and p.ate_right_food:
		Events.notify("The %s is full and happy. Save the food for tomorrow." % p.species_short_name())
		return false
	var food := item.value
	var fresh := item.fresh
	item.consume()
	set_option("food", food, true)
	InteractFX.press(bowl)
	if p:
		if not p.feed(food, fresh):
			Events.notify("The %s already had a nibble today. It sniffs the new food and turns away." % p.species_short_name())
	else:
		# Waits in the bowl: the next patient put in this pen eats it (Creature.on_dropped).
		settings["bowl"] = true
		Events.notify("%s is in the bowl, ready for a patient." % str(LABELS.get(food, food)).capitalize())
	return true


## Host: a patient just moved in. Food that was waiting in the bowl counts as
## today's meal (so a teammate can get the pen ready while another catches).
func serve_waiting_food(p: Node) -> void:
	if not multiplayer.is_server() or not bool(settings.get("bowl", false)):
		return
	if p.feed(settings.food):
		settings["bowl"] = false


## Host: pour a full bucket into the basin, or scoop the basin out with an
## empty one (so a wrong fill is easy to undo).
func pour(bucket: CareItem) -> void:
	var basin := _station_node("basin")
	if bucket.value == "":
		if settings.basin == "empty":
			Events.notify("The bucket is empty. Fill it at the water pump.")
			return
		bucket.set_value(str(settings.basin))
		set_option("basin", "empty", true)
		InteractFX.float_text(basin, "Scooped out", 1.2)
		Events.notify("You scoop the basin out into the bucket.")
		return
	var fill := bucket.value
	bucket.set_value("")
	set_option("basin", fill)
	InteractFX.float_text(basin, "Splash!", 1.0)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("splash_in", basin.global_position)


## Host: set a nook kit down at the nook spot (replaces the old nook).
func place_nook(item: CareItem) -> void:
	var nook := item.value
	item.consume()
	set_option("nook", nook)
	InteractFX.press(_station_node("nook"))


## Host: sweep droppings spot `index`. Returns true if there was mess there.
func sweep(index: int) -> bool:
	var mask := int(settings.get("mess", 0))
	if mask & (1 << index) == 0:
		return false
	settings.mess = mask & ~(1 << index)
	if int(settings.mess) == 0:
		settings.swept = true
		Events.notify("Spotless! A clean pen helps a patient heal a little faster.")
	_update_visuals()
	return true


## True when the pen was swept clean since its last mess (daily care bonus).
func is_clean() -> bool:
	return int(settings.get("mess", 0)) == 0 and bool(settings.get("swept", false))


func mess_count() -> int:
	var n := 0
	var mask := int(settings.get("mess", 0))
	for i in MESS_SPOTS.size():
		if mask & (1 << i):
			n += 1
	return n


## Host: a patient makes a little mess each morning (1-2 spots).
func add_mess() -> void:
	var p := patient()
	if p == null:
		return
	var mask := int(settings.get("mess", 0))
	var adds := 1 + (randi() % 2)
	for i in adds:
		mask |= 1 << (randi() % MESS_SPOTS.size())
	settings.mess = mask
	settings.swept = false
	_update_visuals()


func _on_hour(hour: int) -> void:
	if hour == MESS_HOUR and multiplayer.is_server():
		add_mess()


# --- Readout: the old picker, read-only ---------------------------------------

const HOW_TO := {
	"food": "To change it: take food from the pantry crate beside the pen and put it in the bowl.",
	"nook": "To change it: take a nook kit from Nell's store (workshop) and set it down at the nook spot.",
	"basin": "To change it: fill a bucket at the water pump and pour it in. An empty bucket scoops it out.",
	"lamp": "To change it: turn the dial on the lamp post (press {interact} on it).",
}


## For the HUD picker. "view:<setting>" is the read-only readout.
func picker_spec(setting: String) -> Dictionary:
	var read_only := setting.begins_with("view:")
	var s := setting.trim_prefix("view:")
	var hint := HudStyle.keys_plain("Not sure? Press {open_archive} to read the archive and your field notes.")
	var p := patient()
	if p:
		var need_id := SpeciesDB.need_for_setting(p.species_id, s)
		if need_id != "" and Archive.knows(p.species_id, need_id):
			hint = "The archive says: " + SpeciesDB.need(p.species_id, need_id).archive
		elif need_id != "" and Archive.has_note(p.species_id, need_id):
			hint = "Your field note: " + SpeciesDB.need(p.species_id, need_id).clue
		# Its nature, in a word or two (only on this record, never a popup).
		var seems := CreatureNatures.seems(str(p.get("nature")))
		if seems != "" and read_only:
			hint += "\n" + seems
	var titles := {"food": "Food: what goes in the bowl?", "nook": "Nook: where does it rest?",
		"basin": "Basin: what goes in it?", "lamp": "Lamp: when is the space dim?"}
	return {"title": titles.get(s, s), "options": OPTIONS.get(s, []), "labels": LABELS, "current": settings.get(s, ""),
		"hint": hint, "read_only": read_only,
		"footer": HudStyle.keys_plain(HOW_TO.get(s, "") + " Esc to close.") if read_only else "Click an option. Esc to close."}


func picker_choose(setting: String, value: String) -> void:
	if not setting.begins_with("view:"):
		set_option(setting, value)


# --- Looks: lamp dial, droppings, food in the bowl -----------------------------

func _station_node(kind: String) -> Node3D:
	for c in get_children():
		if c.get("kind") == kind:
			return c
	return self


func _build_care_bits() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.65, 0.28)
	brass.metallic = 0.6
	brass.roughness = 0.35
	var post := get_node_or_null("LampPost") as Node3D
	if post:
		# A round dial on the post, facing the middle of the pen.
		var holder := Node3D.new()
		holder.name = "DialHolder"
		holder.position = Vector3(0, 1.15, 0)
		post.add_child(holder)
		holder.rotation = Vector3(0, atan2(-post.position.x, -post.position.z), 0)
		var face := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.2
		disc.bottom_radius = 0.2
		disc.height = 0.04
		face.mesh = disc
		face.material_override = brass
		face.rotation.x = PI / 2
		face.position = Vector3(0, 0, 0.2)
		holder.add_child(face)
		_dial = Node3D.new()
		_dial.name = "Dial"
		_dial.position = Vector3(0, 0, 0.23)
		holder.add_child(_dial)
		var needle := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.04, 0.17, 0.02)
		needle.mesh = bar
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.25, 0.15, 0.1)
		needle.material_override = dark
		needle.position = Vector3(0, 0.08, 0)
		_dial.add_child(needle)
		# Art: assets/care/lamp_dial.glb (its front is -Z, so turn it to face
		# the pen); its Needle node becomes the part that turns.
		var dial_art: Node3D = load("res://scripts/art/care_art.gd").model("lamp_dial")
		if dial_art and dial_art.has_node("Needle"):
			face.visible = false
			needle.visible = false
			dial_art.name = "DialModel"
			dial_art.position = Vector3(0, 0, 0.17)
			dial_art.rotation.y = PI
			holder.add_child(dial_art)
			_dial = dial_art.get_node("Needle")
	var bowl := get_node_or_null("FeedingBowl") as Node3D
	if bowl:
		_food_heap = MeshInstance3D.new()
		_food_heap.name = "FoodHeap"
		var heap := SphereMesh.new()
		heap.radius = 0.24
		heap.height = 0.16
		_food_heap.mesh = heap
		_food_heap.material_override = StandardMaterial3D.new()
		_food_heap.position = Vector3(0, 0.17, 0)
		_food_heap.visible = false
		bowl.add_child(_food_heap)
		# Art: the food heaps from assets/care/food_bowl.glb (bowl part hidden).
		var food_art: Node3D = load("res://scripts/art/care_art.gd").model("food_bowl")
		if food_art:
			_food_heap.mesh = null
			food_art.name = "FoodModel"
			food_art.scale = Vector3.ONE * FOOD_SCALE
			food_art.position = Vector3(0, -0.05, 0)
			var bowl_part := food_art.get_node_or_null("Bowl") as Node3D
			if bowl_part:
				bowl_part.visible = false
			_food_heap.add_child(food_art)
		# The station bowl's own kibble always showed: an empty bowl now looks empty.
		var station_model := bowl.get_node_or_null("Model")
		if station_model:
			for c in station_model.get_children():
				if str(c.name).begins_with("food_"):
					(c as Node3D).visible = false
	_build_lamp_looks()
	for i in MESS_SPOTS.size():
		var m := MessScript.new()
		m.name = "Mess%d" % i
		m.index = i
		m.enclosure = self
		m.position = Vector3(MESS_SPOTS[i].x, 0.02, MESS_SPOTS[i].y)
		add_child(m)


## The lamp's glass glows with its light, and it throws a warm pool on the floor.
func _build_lamp_looks() -> void:
	var post := get_node_or_null("LampPost") as Node3D
	if post == null:
		return
	var model := post.get_node_or_null("Model")
	_globe = model.find_child("globe", true, false) as MeshInstance3D if model else null
	if _globe:
		_globe_mat = StandardMaterial3D.new()
		_globe_mat.emission_enabled = true
		_globe_mat.emission = Color(1.0, 0.72, 0.36)
		_globe_mat.roughness = 0.3
		_globe.material_override = _globe_mat
	_lamp_pool = MeshInstance3D.new()
	_lamp_pool.name = "LampPool"
	var plane := PlaneMesh.new()
	plane.size = Vector2(LAMP_POOL_SIZE, LAMP_POOL_SIZE)
	_lamp_pool.mesh = plane
	var pool_mat := ShaderMaterial.new()
	pool_mat.shader = load("res://shaders/pen_lamp_pool.gdshader")
	pool_mat.set_shader_parameter("strength", LAMP_POOL_STRENGTH)
	_lamp_pool.material_override = pool_mat
	_lamp_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_pool.add_to_group("no_toon")
	# Under the lamp, leaning a little into the pen.
	var into := Vector3(-post.position.x, 0.0, -post.position.z).normalized() * 0.6
	_lamp_pool.position = post.position + into + Vector3(0, 0.025, 0)
	add_child(_lamp_pool)


func _update_care_bits() -> void:
	if _food_heap:
		(_food_heap.material_override as StandardMaterial3D).albedo_color = CareItem.FOOD_COLORS.get(str(settings.food), Color(0.8, 0.6, 0.3))
		var food_art := _food_heap.get_node_or_null("FoodModel") as Node3D
		if food_art:
			load("res://scripts/art/care_art.gd").show_food(food_art, str(settings.food), CareItem.FOOD_COLORS.get(str(settings.food), Color(0.8, 0.6, 0.3)))
	var mask := int(settings.get("mess", 0))
	for i in MESS_SPOTS.size():
		var m := get_node_or_null("Mess%d" % i) as Node3D
		if m:
			m.call("set_dirty", mask & (1 << i) != 0)
	if _dial:
		var opts: Array = OPTIONS.lamp
		var idx := opts.find(settings.lamp)
		var angle := -0.75 * PI + 1.5 * PI * float(idx) / float(opts.size() - 1)
		if idx != _dial_index and _dial.is_inside_tree() and _dial_index >= 0:
			var tw := _dial.create_tween()
			tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_dial, "rotation:z", -angle, 0.35)
		else:
			_dial.rotation.z = -angle
		_dial_index = idx
