extends Node3D
## Decorative life for one island, made by ambient_life.gd when a player comes
## near and freed again when everyone has left: wild animals of the island's
## species, gulls, villagers in the harbour town, boats offshore, lit
## windows, lamps and a lighthouse beam at night, bunting,
## laundry, butterflies, bees and fireflies.
##
## Nothing here has collision or can be used: it never blocks gameplay. Spots
## are picked away from clue spots, creature spawn points, NPCs, the landing
## path and props (checked with rays against the island's own collision).

const Animal := preload("res://scripts/art/ambient_animal.gd")
const Villager := preload("res://scripts/art/ambient_villager.gd")
const Critters := preload("res://scripts/art/ambient_critters.gd")
const Boat := preload("res://scripts/art/ambient_boat.gd")
const Fx := preload("res://scripts/art/ambient_fx.gd")

## Species look and behaviour: mode (walk, shore, lounge, swim, fly), scale,
## how many, speed, and flags: fly = can take off, night = active at night,
## side = walks sideways, back = floats on its back, sink = how deep it floats.
const PROFILES := {
	"puffin": {"mode": "walk", "s": 1.9, "n": 5, "speed": 0.7, "fly": true},
	"hedgehog": {"mode": "walk", "s": 1.7, "n": 2, "speed": 0.45},
	"brown_pelican": {"mode": "swim", "s": 1.5, "n": 3, "fly": true, "sink": 0.12},
	"hermit_crab": {"mode": "shore", "s": 2.6, "n": 6, "speed": 0.5},
	"fennec": {"mode": "walk", "s": 1.8, "n": 2, "speed": 1.2, "night": true},
	"desert_tortoise": {"mode": "walk", "s": 1.8, "n": 2, "speed": 0.2},
	"burrowing_owl": {"mode": "lounge", "s": 1.8, "n": 3, "fly": true},
	"marmot": {"mode": "walk", "s": 1.8, "n": 3, "speed": 0.9},
	"chough": {"mode": "walk", "s": 1.6, "n": 3, "speed": 0.8, "fly": true},
	"eider": {"mode": "swim", "s": 1.5, "n": 5, "fly": true, "sink": 0.1},
	"kittiwake": {"mode": "fly", "s": 1.6, "n": 4},
	"gannet": {"mode": "fly", "s": 1.5, "n": 2},
	"grey_seal": {"mode": "lounge", "s": 1.5, "n": 3, "shore": true},
	"otter": {"mode": "swim", "s": 1.8, "n": 2, "back": true, "sink": 0.0},
	"herring_gull": {"mode": "walk", "s": 1.5, "n": 3, "speed": 0.7, "fly": true},
	"pigeon": {"mode": "walk", "s": 1.6, "n": 6, "speed": 0.6, "fly": true},
	"fox_cub": {"mode": "walk", "s": 1.6, "n": 1, "speed": 1.0, "night": true},
	"pipistrelle": {"mode": "fly", "s": 2.2, "n": 3, "night": true},
	"swift": {"mode": "fly", "s": 1.8, "n": 4},
	"red_squirrel": {"mode": "walk", "s": 2.4, "n": 5, "speed": 1.4},
	"tawny_owl": {"mode": "fly", "s": 1.5, "n": 1, "night": true},
	"badger": {"mode": "walk", "s": 1.7, "n": 1, "speed": 0.6, "night": true},
	"roe_fawn": {"mode": "walk", "s": 1.8, "n": 3, "speed": 0.8},
	"mallard": {"mode": "swim", "s": 1.6, "n": 5, "fly": true, "sink": 0.06},
	"grey_heron": {"mode": "lounge", "s": 1.6, "n": 2, "fly": true},
	"water_vole": {"mode": "walk", "s": 2.4, "n": 2, "speed": 0.8},
	"bittern": {"mode": "lounge", "s": 1.5, "n": 1},
	"pond_turtle": {"mode": "lounge", "s": 2.6, "n": 2},
	"green_turtle": {"mode": "walk", "s": 1.1, "n": 2, "speed": 0.15, "shore": true},
	"red_footed_booby": {"mode": "walk", "s": 1.5, "n": 3, "speed": 0.6, "fly": true},
	"flying_fox": {"mode": "fly", "s": 1.4, "n": 3, "night": true},
	"roadrunner": {"mode": "walk", "s": 1.8, "n": 3, "speed": 3.0},
	"camel_calf": {"mode": "walk", "s": 1.3, "n": 2, "speed": 0.5},
	"ibex_kid": {"mode": "walk", "s": 1.7, "n": 3, "speed": 0.8},
	"golden_eagle": {"mode": "fly", "s": 1.4, "n": 1},
	"mountain_hare": {"mode": "walk", "s": 1.8, "n": 3, "speed": 1.6},
	"bar_headed_goose": {"mode": "fly", "s": 1.4, "n": 5, "speed": 0.6, "fly": true},
	"driftbell": {"mode": "fly", "s": 2.4, "n": 4},
	"sparkfinch": {"mode": "fly", "s": 2.4, "n": 3},
	"rainsnail": {"mode": "walk", "s": 2.6, "n": 3, "speed": 0.12},
}

## Animals are drawn a bit larger than life so they read from a distance
## (the cartoon proportions allow it).
const GROUND_SCALE := 1.35
const AIR_SCALE := 1.2

## Neighbours that fit a theme, added to the island's own species.
const THEME_EXTRAS := {
	"cliffs": ["puffin"], "woodland": ["hedgehog"], "reef": ["hermit_crab"],
	"badlands": ["desert_tortoise", "fennec"], "peaks": ["marmot", "chough"], "harbour": [],
	"marsh": [], "sky": [],
}

## Puffin Isle: angle (degrees from +z, 90 = east) where the raft of
## swimming puffins starts, in the open water east of the cliffs (round 7).
const PUFFIN_RAFT_DEG := 64.0

## How far the "sit" pose's seat is above the feet (seat on a ledge).
const SIT_DROP := 0.48

## Islands whose life is placed by hand-tuned spots instead of the theme rules.
const HAND := ["puffin_isle", "bramble_isle", "shell_cay", "redrock", "frostbell"]

var island_id := ""
var theme := ""
var species: Array = []
var center := Vector3.ZERO
var anchor_pos := Vector3.ZERO
var island: Node3D
var terrain: Node3D
## Current hour (set by ambient_life.gd).
var hour := 12.0
## Player positions (set by ambient_life.gd).
var viewers: Array = []

var _avoid: Array = []
var _land_r := 40.0
var _min_y := 0.9
var _max_y := 3.5
var _anchor_dir := Vector3(0, 0, 1)
var _jobs: Array = []
var _night: Array = []
var _day: Array = []
var _night_on := -1
var _ray := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
var _rng := RandomNumberGenerator.new()


func setup(info: Dictionary) -> void:
	island_id = info.id
	theme = info.get("theme", "")
	species = info.get("species", [])
	center = info.center
	anchor_pos = info.anchor
	island = info.get("island")
	terrain = info.get("terrain")
	name = "Life_" + island_id
	_rng.seed = hash(island_id)


func _ready() -> void:
	_space = get_world_3d().direct_space_state
	_ray.collide_with_areas = false
	_ray.hit_back_faces = false
	var d := anchor_pos - center
	d.y = 0
	if d.length() > 1.0:
		_anchor_dir = d.normalized()
	if island_id == "puffin_isle":
		_max_y = 12.0
	elif theme == "sky":
		_min_y = 0.6
	# Generated islands have hills (IslandTerrain.max_ground_y).
	if terrain and terrain.get("max_ground_y") != null:
		_max_y = maxf(_max_y, float(terrain.get("max_ground_y")) + 0.5)
	_collect_avoid()
	_plan()


## Work is spread over frames so arriving at an island doesn't stutter.
func _process(_delta: float) -> void:
	var budget := 3
	while budget > 0 and not _jobs.is_empty():
		var job: Callable = _jobs.pop_front()
		job.call()
		budget -= 1
	var night := _is_night()
	if int(night) != _night_on:
		_night_on = int(night)
		for n in _night:
			if is_instance_valid(n):
				n.visible = night
		for n in _day:
			if is_instance_valid(n):
				n.visible = not night


func _is_night() -> bool:
	return hour >= 19.5 or hour < 6.0


## Shown only at night (lit windows, lamps, beams, fireflies).
func _at_night(n: Node3D) -> void:
	_night.append(n)
	n.visible = _is_night()


## Shown only by day (butterflies).
func _by_day(n: Node3D) -> void:
	_day.append(n)
	n.visible = not _is_night()


func _job(c: Callable) -> void:
	_jobs.append(c)


# --- Space queries ----------------------------------------------------------

func _collect_avoid() -> void:
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Node3D and _near_island((n as Node3D).global_position, 75.0):
			_avoid.append([(n as Node3D).global_position, 3.0])
	for m in get_tree().root.find_children("*", "Marker3D", true, false):
		if m.is_in_group("anchor"):
			continue
		var p: Vector3 = (m as Node3D).global_position
		if _near_island(p, 75.0):
			_avoid.append([p, 3.0])
	if island and island.get("habitats") is Dictionary:
		for id in island.habitats:
			for s in island.habitats[id].spots:
				_avoid.append([island.to_global(s), 3.0])
	for pond in _ponds():
		_avoid.append([pond[0], float(pond[1]) * 1.6 + 0.8])
	if island_id == "bramble_isle":
		_avoid.append([center + Vector3(-14, 1.5, -8), 6.0])
	if terrain:
		_land_r = 0.0
		for a in 16:
			_land_r = maxf(_land_r, terrain._outline_r(TAU * a / 16.0))


func _near_island(p: Vector3, r: float) -> bool:
	return Vector2(p.x - center.x, p.z - center.z).length() < r and absf(p.y - center.y) < 40.0


## Edge of the island's land at this point's angle (metres from the centre).
func edge_r(p: Vector3) -> float:
	if terrain:
		var l := terrain.to_local(p)
		return terrain._outline_r(atan2(l.x, l.z))
	return 42.0


## Free for an animal or person to stand: on the island, not on the landing
## path, and away from clue spots, spawn points and NPCs.
func is_free(p: Vector3, shore := false, clear := 0.0) -> bool:
	var l := p - center
	var r := Vector2(l.x, l.z).length()
	var e := edge_r(p)
	if shore:
		if r < e - 1.0 or r > e + 4.5:
			return false
	elif r > e - 1.2:
		return false
	var along := l.x * _anchor_dir.x + l.z * _anchor_dir.z
	var side := absf(l.x * _anchor_dir.z - l.z * _anchor_dir.x)
	if along > 12.0 and side < 5.5 + clear:
		return false
	for a in _avoid:
		var q: Vector3 = a[0]
		if Vector2(p.x - q.x, p.z - q.z).length() < a[1] + clear:
			return false
	return true


## Ground under p (global), or null when it's water, too steep or a prop top.
func ground_at(p: Vector3) -> Variant:
	_ray.from = Vector3(p.x, center.y + _max_y + 20.0, p.z)
	_ray.to = Vector3(p.x, center.y - 8.0, p.z)
	var hit := _space.intersect_ray(_ray)
	if hit.is_empty():
		return null
	var hp: Vector3 = hit.position
	if hit.normal.y < 0.55 or hp.y < center.y + _min_y - 0.6 or hp.y > center.y + _max_y:
		return null
	return hp


func ground_or_flat(p: Vector3) -> Vector3:
	var g: Variant = ground_at(p)
	return g if g != null else Vector3(p.x, center.y + 1.5, p.z)


## True when nothing solid stands between a and b (both on the ground).
func clear_path(a: Vector3, b: Vector3) -> bool:
	_ray.from = a + Vector3.UP * 0.6
	_ray.to = b + Vector3.UP * 0.6
	var hit := _space.intersect_ray(_ray)
	if hit.is_empty():
		return true
	return hit.collider is Node and (hit.collider as Node).is_in_group("player")


func pick_near(from: Vector3, rmin: float, rmax: float, shore := false) -> Variant:
	for i in 6:
		var a := randf() * TAU
		var c := from + Vector3(sin(a), 0, cos(a)) * randf_range(rmin, rmax)
		var v: Variant = _try_spot(from, c, shore)
		if v != null:
			return v
	return null


func pick_away(from: Vector3, dir: Vector3, rmin: float, rmax: float, shore := false) -> Variant:
	for i in 6:
		var c := from + dir.rotated(Vector3.UP, randf_range(-1.0, 1.0)) * randf_range(rmin, rmax)
		var v: Variant = _try_spot(from, c, shore)
		if v != null:
			return v
	return null


func _try_spot(from: Vector3, c: Vector3, shore: bool) -> Variant:
	if not is_free(c, shore):
		return null
	var g: Variant = ground_at(c)
	if g == null or absf((g as Vector3).y - from.y) > 1.3:
		return null
	if not clear_path(from, g):
		return null
	return g


## A random free ground spot on the island, between rmin and rmax from `around`.
func random_spot(around: Vector3, rmin: float, rmax: float, shore := false) -> Variant:
	for i in 24:
		var a := _rng.randf() * TAU
		var p := around + Vector3(sin(a), 0, cos(a)) * sqrt(_rng.randf_range(rmin * rmin, rmax * rmax))
		if shore:
			var l := p - center
			var ang := atan2(l.x, l.z)
			var e := edge_r(p)
			p = center + Vector3(sin(ang), 0, cos(ang)) * (e + _rng.randf_range(0.0, 3.5))
		if not is_free(p, shore, 0.5):
			continue
		var g: Variant = ground_at(p)
		if g != null:
			return g
	return null


func nearest_viewer(p: Vector3, r: float) -> Variant:
	var best: Variant = null
	var bd := r
	for v in viewers:
		var d := (v as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = v
	return best


# --- Planning ---------------------------------------------------------------

func _plan() -> void:
	match island_id:
		"puffin_isle":
			_plan_puffin_isle()
		"bramble_isle":
			_plan_bramble()
		"shell_cay":
			_plan_shell_cay()
		"redrock", "frostbell":
			_plan_expedition()
		_:
			_plan_theme()


func _plan_theme() -> void:
	for id in species:
		var habitat := center
		if island and island.get("habitats") is Dictionary and island.habitats.has(id):
			habitat = island.to_global(island.habitats[id].center)
		_job(_spawn_species.bind(id, habitat))
	for id in THEME_EXTRAS.get(theme, []):
		if not id in species:
			_job(_spawn_species.bind(id, center))
	var sea := theme != "sky"
	if sea:
		_job(_gulls.bind(3 if theme in ["cliffs", "harbour", "reef"] else 2))
		_job(_boats.bind(3 if theme == "harbour" else (1 if theme in ["peaks", "badlands"] else 2)))
	match theme:
		"harbour":
			_job(_harbour_town)
		"cliffs":
			_job(_lighthouse_life)
			_job(_seabird_cloud)
		"woodland":
			_job(_critters.bind("butterfly", 12, center, 30.0))
			_job(_critters.bind("firefly", 0, center, 35.0))
		"marsh":
			_job(_marsh_ponds)
			_job(_critters.bind("firefly", 0, center, 35.0))
			_job(_critters.bind("dragonfly", 6, center, 30.0))
		"reef":
			_job(_critters.bind("butterfly", 5, center, 25.0))
		"badlands":
			_job(_tumbleweeds.bind(2))
		"sky":
			_job(_critters.bind("butterfly", 14, center, 32.0))
			_job(_goose_skein)
			_job(_spawn_species.bind("rainsnail", center))
			_job(func() -> void:
				# Geese grazing in the sky meadow.
				for i in 4:
					var p: Variant = random_spot(center + Vector3(-12, 0, -6), 2.0, 9.0)
					if p != null:
						_animal("bar_headed_goose", p, "walk"))


func _plan_puffin_isle() -> void:
	# Puffins standing about on the cliff top and the hill, a raft on the
	# water, more flying round the island, gulls, a kite and Maren's laundry.
	var cliff := center + Vector3(-26, 0, 14)
	for i in 4:
		_job(func() -> void:
			var p: Variant = random_spot(cliff, 1.0, 6.5)
			if p != null:
				_animal("puffin", p))
	for i in 4:
		_job(func() -> void:
			var p: Variant = random_spot(center + Vector3(6, 0, -14), 2.0, 13.0)
			if p != null:
				_animal("puffin", p))
	# The tall cliffs (scripts/world/puffin_cliffs.gd): a colony on the turf
	# slope and the clifftop, and puffins standing on the sea-face ledges.
	var cliffs: Node = get_tree().current_scene.get_node_or_null("Island/PuffinCliffs") if get_tree().current_scene else null
	# A raft of puffins on the open water east of the island (round 7, item 3:
	# it used to float in the west, which the cliffs now cover, so the birds
	# showed through the rock). Each one moves out until it is on open sea.
	for i in 5:
		var a := deg_to_rad(PUFFIN_RAFT_DEG + i * 8.0)
		var r := 60.0
		if cliffs and cliffs.has_method("is_open_sea"):
			while r < 110.0 and not cliffs.is_open_sea(Vector3(sin(a) * r, 0, cos(a) * r), 4.0):
				r += 5.0
		_job(_swimmer.bind("puffin", center + Vector3(sin(a), 0, cos(a)) * r, 0.08))
	for i in 5:
		_job(_flyer.bind("puffin", center + Vector3(-10, 0, 0), _rng.randf_range(18, 40), _rng.randf_range(9, 20), 7.0))
	if cliffs and cliffs.has_method("top_point"):
		var colony := center + Vector3(sin(deg_to_rad(166.0)) * 74.0, 0, cos(deg_to_rad(166.0)) * 74.0)
		for i in 8:
			_job(func() -> void:
				var p: Variant = cliffs.top_point(colony - center, 12.0, _rng)
				if p != null:
					_animal("puffin", center + (p as Vector3)))
		for i in 7:
			_job(func() -> void:
				var p: Variant = cliffs.ledge_point(_rng)
				if p != null:
					_animal("puffin", center + (p as Vector3), "lounge"))
	_job(_gulls.bind(2))
	_job(_boats.bind(2))
	_job(_kite_kid.bind(center + Vector3(22, 0, 8)))
	_job(_critters.bind("butterfly", 10, center + Vector3(8, 0, -10), 16.0))
	_job(func() -> void:
		_laundry(ground_or_flat(center + Vector3(-31, 0, 26)), ground_or_flat(center + Vector3(-27, 0, 31.5)), 5))


func _plan_bramble() -> void:
	for i in 2:
		_job(func() -> void:
			var p: Variant = random_spot(center, 6.0, 30.0)
			if p != null:
				_animal("hedgehog", p))
	for i in 3:
		_job(func() -> void:
			var p: Variant = random_spot(center, 8.0, 34.0)
			if p != null:
				_animal("red_squirrel", p))
	var pond := center + Vector3(-14, 1.52, -8)
	for i in 3:
		var a := TAU * i / 3.0
		_job(_swimmer.bind("mallard", pond + Vector3(sin(a), 0, cos(a)) * 2.5, 1.52, 2.0))
	_job(_critters.bind("butterfly", 8, center + Vector3(0, 0, 5), 22.0))
	_job(_critters.bind("bees", 10, center + Vector3(23, 2.2, 27), 2.5))
	_job(_critters.bind("firefly", 0, pond, 9.0))
	_job(_critters.bind("dragonfly", 3, pond, 6.0))
	_job(_gulls.bind(1))
	_job(_boats.bind(1))


func _plan_shell_cay() -> void:
	for id in ["brown_pelican", "hermit_crab"]:
		_job(_spawn_species.bind(id, center))
	for i in 2:
		_job(_flyer.bind("brown_pelican", center, _rng.randf_range(25, 45), _rng.randf_range(10, 18), 6.0))
	# Pelicans perched on the jetty's end posts.
	for k in [7, 11]:
		_job(func() -> void:
			var p := center + Vector3(-19 - k * 4 * 1.1, 1.7, 17 + 1.45)
			_animal("brown_pelican", p, "lounge"))
	_job(_fisher.bind(center + Vector3(-49.5, 1.7, 17), Vector3(-1, 0, 0)))
	_job(_gulls.bind(2))
	_job(_boats.bind(2))
	_job(_critters.bind("butterfly", 4, center + Vector3(0, 0, 20), 15.0))


func _plan_expedition() -> void:
	for id in species:
		if id == "cragling":
			continue
		_job(_spawn_species.bind(id, center))
	if island_id == "frostbell":
		_job(_flyer.bind("chough", center, 30.0, 16.0, 7.0))
		_job(_flyer.bind("chough", center, 22.0, 12.0, 7.5))
	else:
		_job(_tumbleweeds.bind(1))
	_job(_boats.bind(1))


# --- Animals ----------------------------------------------------------------

func _model_path(id: String) -> String:
	return "res://assets/creatures/%s/%s.glb" % [id, id]


func _animal(id: String, at: Vector3, mode_override := "") -> Node3D:
	var path := _model_path(id)
	if not ResourceLoader.exists(path):
		return null
	var prof: Dictionary = PROFILES.get(id, {"mode": "walk", "s": 1.6})
	var a: Node3D = Animal.new()
	a.life = self
	a.species = id
	a.mode = mode_override if mode_override != "" else String(prof.mode)
	if a.mode == "swim" or a.mode == "fly":
		a.mode = "walk"
	if prof.get("shore", false) and a.mode == "walk":
		a.mode = "shore"
	a.scale_factor = float(prof.get("s", 1.6)) * GROUND_SCALE
	a.walk_speed = prof.get("speed", 0.8)
	a.can_fly = prof.get("fly", false)
	a.nocturnal = prof.get("night", false)
	a.sideways = id.ends_with("crab")
	a.name = id
	a.setup(load(path))
	a.position = at - global_position
	a.rotation.y = _rng.randf() * TAU
	add_child(a)
	return a


func _swimmer(id: String, at: Vector3, water := 0.0, spread := 5.0) -> void:
	var path := _model_path(id)
	if not ResourceLoader.exists(path):
		return
	var prof: Dictionary = PROFILES.get(id, {})
	var a: Node3D = Animal.new()
	a.life = self
	a.species = id
	a.mode = "swim"
	a.scale_factor = float(prof.get("s", 1.6)) * GROUND_SCALE
	a.on_back = prof.get("back", false)
	a.water_y = water - float(prof.get("sink", 0.08)) * a.scale_factor
	a.swim_range = spread
	a.name = id + "_swim"
	a.setup(load(path))
	a.position = Vector3(at.x, a.water_y, at.z) - global_position
	a.rotation.y = _rng.randf() * TAU
	add_child(a)


func _flyer(id: String, around: Vector3, radius: float, height: float, speed: float) -> Node3D:
	var path := _model_path(id)
	if not ResourceLoader.exists(path):
		return null
	var prof: Dictionary = PROFILES.get(id, {})
	var a: Node3D = Animal.new()
	a.life = self
	a.species = id
	a.mode = "fly"
	a.scale_factor = float(prof.get("s", 1.6)) * AIR_SCALE
	a.nocturnal = prof.get("night", false)
	a.hide_when_asleep = true
	a.circle_center = Vector3(around.x, center.y + 1.5, around.z)
	a.circle_radius = radius
	a.circle_height = height
	a.fly_speed = speed * (1.0 if _rng.randf() < 0.5 else -1.0)
	a.name = id + "_fly"
	a.setup(load(path))
	a.position = a.circle_center + Vector3(0, height, radius) - global_position
	add_child(a)
	return a


## Animals of one species around its habitat (or the island), by profile.
func _spawn_species(id: String, habitat: Vector3) -> void:
	if not PROFILES.has(id):
		return
	var prof: Dictionary = PROFILES[id]
	var n: int = prof.get("n", 2)
	match String(prof.mode):
		"fly":
			for i in n:
				var h := _rng.randf_range(10.0, 22.0)
				if id == "golden_eagle":
					h = 34.0
				elif id in ["pipistrelle", "flying_fox", "tawny_owl"]:
					h = _rng.randf_range(6.0, 12.0)
				var spd := 9.0 if id == "swift" else (4.0 if id == "driftbell" else 6.5)
				_flyer(id, center.lerp(habitat, 0.5), _rng.randf_range(14.0, 34.0), h, spd)
		"swim":
			var ponds := _ponds()
			for i in n:
				if not ponds.is_empty() and (theme == "marsh" or _rng.randf() < 0.3):
					var pond: Array = ponds[i % ponds.size()]
					_swimmer(id, pond[0], (pond[0] as Vector3).y, float(pond[1]) * 0.55)
				else:
					_swimmer(id, _sea_spot(habitat, 6.0, 16.0), 0.0, 6.0)
			# A few of the fliers also stand about on land.
			if prof.get("fly", false):
				for i in 2:
					var p: Variant = random_spot(habitat, 4.0, 14.0)
					if p != null:
						_animal(id, p, "walk")
		_:
			var shore: bool = prof.mode == "shore" or prof.get("shore", false)
			for i in n:
				var p: Variant = random_spot(habitat, 5.0, 16.0, shore) if i % 2 == 0 else random_spot(center, 8.0, 34.0, shore)
				if p == null:
					p = random_spot(center, 6.0, 38.0, shore)
				if p != null:
					_animal(id, p)


## A spot on the sea just off the island's shore, on the side of `towards`.
func _sea_spot(towards: Vector3, dmin: float, dmax: float) -> Vector3:
	var l := towards - center
	var a := atan2(l.x, l.z) if Vector2(l.x, l.z).length() > 1.0 else _rng.randf() * TAU
	a += _rng.randf_range(-0.35, 0.35)
	# Keep off the landing side.
	if absf(angle_difference(a, atan2(_anchor_dir.x, _anchor_dir.z))) < 0.5:
		a += PI * 0.4
	var p := center + Vector3(sin(a), 0, cos(a)) * (edge_r(center + Vector3(sin(a), 0, cos(a)) * 30.0) + _rng.randf_range(dmin, dmax))
	p.y = 0.0
	return p


## Still water patches on the island: [centre (global, at the surface), radius].
func _ponds() -> Array:
	var out := []
	if terrain == null:
		return out
	var waters := [ArtKit.material(Color("4f8f86"), "matte"), ArtKit.material(Color("2bc0c8"), "matte"),
		ArtKit.material(Color("3fb3c4"), "matte")]
	for c in terrain.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi := c as MeshInstance3D
		var m := mi.material_override
		var is_water := m in waters
		if m is ShaderMaterial and (m as ShaderMaterial).shader and (String((m as ShaderMaterial).shader.resource_path).contains("water") or String((m as ShaderMaterial).shader.resource_path).contains("pond")):
			is_water = true
		if not is_water or mi.mesh == null:
			continue
		var box := mi.mesh.get_aabb()
		var r := minf(box.size.x, box.size.z) * 0.5
		if r < 0.8 or r > 12.0:
			continue
		var p := mi.to_global(box.get_center())
		p.y = mi.to_global(Vector3(0, box.end.y, 0)).y
		out.append([p, r])
	return out


func _gulls(n: int) -> void:
	for i in n:
		_flyer("herring_gull", center, _rng.randf_range(20.0, 48.0), _rng.randf_range(12.0, 26.0), 6.0)


func _seabird_cloud() -> void:
	# Extra birds wheeling round the sea stacks and the lighthouse.
	for i in 4:
		_flyer("kittiwake", center + Vector3(0, 0, -20), _rng.randf_range(30.0, 55.0), _rng.randf_range(6.0, 16.0), 7.0)


func _goose_skein() -> void:
	# A V of geese circling wide round the sky island.
	var lead := _flyer("bar_headed_goose", center, 70.0, 18.0, 8.0)
	if lead == null:
		return
	for i in 4:
		var g := _flyer("bar_headed_goose", center, 70.0 + (i / 2 + 1) * 2.2 * (1 if i % 2 == 0 else -1), 18.0 - (i / 2 + 1) * 0.6, 8.0)
		if g:
			g.fly_speed = lead.fly_speed
			g.set("_angle", 0.0)
			lead.set("_angle", 0.0)
			g.set("_phase", lead.get("_phase"))
			g.set("_angle", -0.04 * (i / 2 + 1) * signf(lead.fly_speed))


func _marsh_ponds() -> void:
	var ponds := _ponds()
	for i in mini(ponds.size(), 4):
		var pond: Array = ponds[i]
		if i % 2 == 0:
			var edge: Vector3 = pond[0] + Vector3(pond[1] + 1.2, 0, 0)
			var g: Variant = ground_at(edge)
			if g != null and is_free(g):
				_animal("grey_heron", g, "lounge")


# --- People and places ------------------------------------------------------

## Instances of a prop the terrain batched, as global transforms.
func _terrain_props(prop: String) -> Array:
	var out := []
	if terrain == null:
		return out
	var n := terrain.get_node_or_null(prop.to_pascal_case())
	if n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			# (A renderer without GPU buffers, e.g. --headless, gives identity here.)
			if t != Transform3D.IDENTITY:
				out.append((n as Node3D).global_transform * t)
	elif n is MeshInstance3D:
		out.append((n as Node3D).global_transform)
	return out


func _villager(person: Dictionary, at: Vector3) -> Node3D:
	var v: Node3D = Villager.new()
	for k in person:
		v.set(k, person[k])
	v.life = self
	v.position = at - global_position
	add_child(v)
	return v


const FOLK := [
	["Hettie", "c0433a", "f2c14e"], ["Pim", "2f6f73", ""], ["Dorrit", "6b5fa8", "e8402a"], ["Ossian", "4f6b2f", "8a5a2b"],
	["Wenna", "d9822b", ""], ["Fitz", "1f2a44", "d8d8d8"], ["Marigold", "a8442a", "f6f1e4"], ["Bertil", "3b5a7a", ""],
	["Nettie", "8a3f6b", "ffd23a"], ["Clem", "5d6b3a", "c9b26b"],
]


func _folk(i: int) -> Dictionary:
	var f: Array = FOLK[(i + hash(island_id)) % FOLK.size()]
	return {"display_name": f[0], "npc_id": "ambient_%s_%d" % [island_id, i], "coat_color": Color(f[1]),
		"hat_color": Color(f[2]) if f[2] != "" else Color(0, 0, 0, 0)}


func _harbour_town() -> void:
	var square := center + Vector3(0, 0, -2)
	square = ground_or_flat(square)
	# The ring path round the fountain.
	var ring := []
	for k in 12:
		var a := TAU * k / 12.0
		ring.append(ground_or_flat(square + Vector3(sin(a), 0, cos(a)) * 9.5))
	# Strollers going round the square, one each way, stopping now and then.
	for s in 2:
		var route := []
		var start := s * 5
		for k in 12:
			var idx: int = (start + (k if s == 0 else -k) + 12) % 12
			route.append([ring[idx], 3.5 if k % 4 == 0 else 0.0, false])
		var v := _villager(_folk(s), ring[start])
		v.route = route
	# Folk popping out of their front doors for a walk round the square.
	var houses := _terrain_props("house_a") + _terrain_props("house_b") + _terrain_props("house_c")
	var used := 0
	for t: Transform3D in houses:
		if used >= 3:
			break
		var front := -t.basis.z.normalized()
		var door := ground_or_flat(t.origin + front * 3.6)
		var l := door - square
		var a := atan2(l.x, l.z)
		var k := int(roundf(fposmod(a, TAU) / TAU * 12.0)) % 12
		var mid: Vector3 = ring[k]
		if not clear_path(door, mid) or not is_free(door.lerp(mid, 0.5)) or not is_free(door):
			continue
		var route := [[door, 6.0, true], [door.lerp(mid, 0.5), 0.0, false], [mid, 0.0, false],
			[ring[(k + 1) % 12], 0.0, false], [ring[(k + 2) % 12], 2.5, false], [ring[(k + 1) % 12], 0.0, false],
			[mid, 0.0, false], [door.lerp(mid, 0.5), 0.0, false]]
		var v := _villager(_folk(2 + used), door)
		v.route = route
		v.wait = 3.0 + used * 4.0
		used += 1
	# Two neighbours having a chat by the fountain.
	var c1 := ground_or_flat(square + Vector3(3.6, 0, 3.6) * 0.75 + Vector3(0.7, 0, 0))
	var c2 := ground_or_flat(square + Vector3(3.6, 0, 3.6) * 0.75 + Vector3(-0.5, 0, 1.0))
	if is_free(c1) and is_free(c2):
		var a1 := _villager(_folk(6), c1)
		a1.chat_with = c2
		var a2 := _villager(_folk(7), c2)
		a2.chat_with = c1
	# A fisher at the end of the jetty.
	var jetty := _terrain_props("jetty_section")
	if not jetty.is_empty():
		var far: Transform3D = jetty[0]
		for t: Transform3D in jetty:
			if (t.origin - center).length() > (far.origin - center).length():
				far = t
		var out := far.origin - center
		out.y = 0
		out = out.normalized()
		var side := Vector3(out.z, 0, -out.x)
		_fisher(far.origin + out * 1.0 + side * 0.4 + Vector3.UP * 0.2, out)
		# Someone sitting on the edge halfway along, legs over the water.
		var mid: Transform3D = jetty[0]
		for t: Transform3D in jetty:
			if absf((t.origin - center).length() - (far.origin - center).length() + 10.0) \
					< absf((mid.origin - center).length() - (far.origin - center).length() + 10.0):
				mid = t
		var sitter := _villager(_folk(9), mid.origin + side * 1.05 + Vector3.UP * (0.2 - SIT_DROP))
		sitter.sitting = true
		sitter.rotation.y = atan2(-side.x, -side.z)
	_job(_town_lights.bind(houses, square))
	_job(_bunting_round.bind(square))
	# (Chimney smoke comes from the effects pass: island_terrain.gd + FxKit.)
	_job(func() -> void:
		# Gulls on the rooftops.
		for i in mini(houses.size(), 6):
			if i % 2 == 1:
				continue
			var t: Transform3D = houses[i]
			var top := t * Vector3((i % 3 - 1) * 1.1, 0, 0)
			var g := _animal("herring_gull", Vector3(top.x, t.origin.y + _ridge_height(t), top.z), "lounge")
			if g:
				g.set("_ground_y", g.global_position.y))
	_job(func() -> void:
		# Laundry strung between two houses near the landing.
		if houses.size() >= 2:
			var best := []
			for t: Transform3D in houses:
				best.append(t)
			best.sort_custom(func(x: Transform3D, y: Transform3D) -> bool:
				return absf(angle_difference(atan2((x.origin - center).x, (x.origin - center).z), 0.0)) \
					< absf(angle_difference(atan2((y.origin - center).x, (y.origin - center).z), 0.0)))
			var h1: Transform3D = best[0]
			var side := h1.basis.x.normalized()
			var p1 := ground_or_flat(h1.origin + side * 3.6 - h1.basis.z.normalized() * 1.0)
			var p2 := ground_or_flat(p1 + (-h1.basis.z.normalized()).rotated(Vector3.UP, 0.4) * 4.5)
			if is_free(p1) and is_free(p2):
				_laundry(p1, p2, 5))


## Height of a house's roof ridge above its base (house_c is a storey lower).
func _ridge_height(t: Transform3D) -> float:
	return (8.15 if _two_storey(t) else 5.95) * t.basis.y.length()


func _fisher(at: Vector3, facing: Vector3) -> void:
	var v := _villager(_folk(8), at)
	v.fishing = true
	v.rotation.y = atan2(-facing.x, -facing.z)


func _kite_kid(at: Vector3) -> void:
	var g: Variant = ground_at(at)
	if g == null or not is_free(g):
		return
	var v := _villager({"display_name": "Tilly", "npc_id": "ambient_kite_kid", "coat_color": Color("e8402a"),
		"hat_color": Color(0, 0, 0, 0), "child": true}, g)
	v.kite = true
	v.rotation.y = PI * 0.75


func _boats(n: int) -> void:
	for i in n:
		var b: Node3D = Boat.new()
		b.life = self
		b.radius = _rng.randf_range(150.0, 185.0) + i * 12.0
		b.speed = _rng.randf_range(2.0, 3.2) * (1.0 if i % 2 == 0 else -1.0)
		b.angle = _rng.randf() * TAU
		b.hull_color = [Color("c0433a"), Color("2f6f73"), Color("f2c14e"), Color("f6f1e4")][(i + hash(island_id)) % 4]
		b.sail_color = [Color("f6f1e4"), Color("e9d3a7"), Color("d96c4a")][(i * 2 + hash(island_id)) % 3]
		b.center = Vector3(center.x, 0.0, center.z)
		add_child(b)


func _critters(kind: String, n: int, around: Vector3, radius: float) -> void:
	# Islands that already have the effects pass's ambience (FxKit: butterflies,
	# fireflies...) don't need ours as well.
	if kind in ["butterfly", "firefly"] and _has_fx_ambience():
		return
	var c: Node3D = Critters.new()
	c.life = self
	c.kind = kind
	c.count = n
	c.radius = radius
	c.position = Vector3(around.x, center.y + 1.5 if kind != "bees" else around.y, around.z) - global_position
	add_child(c)
	if kind == "firefly":
		_at_night(c)
	elif kind != "bees":
		_by_day(c)


func _has_fx_ambience() -> bool:
	if terrain and terrain.find_child("Ambience", true, false):
		return true
	if island and island != get_parent().get_parent() and island.find_child("Ambience", true, false):
		return true
	return false


func _tumbleweeds(n: int) -> void:
	for i in n:
		var c: Node3D = Critters.new()
		c.life = self
		c.kind = "tumbleweed"
		c.count = 1
		c.radius = 38.0
		c.position = Vector3(0, 1.5, 0)
		add_child(c)


func _laundry(a: Vector3, b: Vector3, pieces: int) -> void:
	var n := Fx.laundry(a, b, pieces, _rng)
	n.position = a - global_position
	add_child(n)


func _bunting_round(square: Vector3) -> void:
	var lamps := []
	for t: Transform3D in _terrain_props("lamp_post"):
		if t.origin.distance_to(square) < 8.0:
			lamps.append(t.origin)
	if lamps.size() < 3:
		return
	lamps.sort_custom(func(x: Vector3, y: Vector3) -> bool:
		return atan2(x.x - square.x, x.z - square.z) < atan2(y.x - square.x, y.z - square.z))
	for i in lamps.size():
		var a: Vector3 = lamps[i] + Vector3.UP * 2.9
		var b: Vector3 = lamps[(i + 1) % lamps.size()] + Vector3.UP * 2.9
		var n := Fx.bunting(a, b, i)
		n.position = a - global_position
		add_child(n)
	# And across the fountain, corner to corner.
	var n2 := Fx.bunting(lamps[0] + Vector3.UP * 3.2, lamps[2] + Vector3.UP * 3.2, 7)
	n2.position = lamps[0] + Vector3.UP * 3.2 - global_position
	add_child(n2)


func _town_lights(houses: Array, square: Vector3) -> void:
	var marked := []
	for t: Transform3D in houses:
		marked.append([t, _two_storey(t)])
	var windows := Fx.house_windows(marked, _rng)
	windows.position = -global_position
	add_child(windows)
	_at_night(windows)
	var lamps := _terrain_props("lamp_post")
	lamps.sort_custom(func(x: Transform3D, y: Transform3D) -> bool:
		return x.origin.distance_to(square) < y.origin.distance_to(square))
	for i in mini(lamps.size(), 7):
		var l := Fx.lamp_light((lamps[i] as Transform3D).origin + Vector3.UP * 3.3)
		l.position = (lamps[i] as Transform3D).origin + Vector3.UP * 3.3 - global_position
		add_child(l)
		_at_night(l)
	_lighthouse_life()


func _lighthouse_life() -> void:
	for t: Transform3D in _terrain_props("lighthouse"):
		var top := t.origin + Vector3.UP * 12.2 * t.basis.y.length()
		var beam := Fx.lighthouse_beam()
		beam.position = top - global_position
		add_child(beam)
		_at_night(beam)
		if theme == "cliffs":
			# The keeper's washing out by the lighthouse.
			var out := (t.origin - center)
			out.y = 0
			out = out.normalized()
			var side := Vector3(out.z, 0, -out.x)
			var p1 := ground_or_flat(t.origin - out * 6.0 + side * 2.0)
			var p2 := ground_or_flat(p1 + side * 4.5)
			if is_free(p1) and is_free(p2):
				_laundry(p1, p2, 4)


func _two_storey(t: Transform3D) -> bool:
	for c: Transform3D in _terrain_props("house_c"):
		if c.origin.distance_to(t.origin) < 0.1:
			return false
	return true
