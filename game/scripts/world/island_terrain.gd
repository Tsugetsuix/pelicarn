class_name IslandTerrain
extends "res://scripts/world/expedition_terrain.gd"
## Land and scenery for the data-driven islands (see IslandsDB), built from the
## prop library. Every island is generated from its own seed (its island id):
##
## 1. An irregular coastline (bays, headlands, a size per seed) that always has
##    the same small, flat sandy landing towards +z where Pelicarn parks.
## 2. Named areas laid out per theme (AREAS: cliffs, meadow, woods, pond, marsh,
##    rocks, town...). Each shapes the land (cliffs rise towards the sea, crags
##    and hills, hollows, ponds dug into the ground, a flat town and quay) and
##    gets its own ground colour and props.
## 3. One heightmapped ground mesh (vertex colours, ~1.25 m grid) with matching
##    trimesh collision: beaches slope under the sea, cliff coasts drop sheer.
## 4. Winding paths from the landing to every area; props in clumps and
##    Poisson-disc spreads, never in rings; Saltmere gets streets and a quay.
##
## Gameplay reads the areas with `IslandTerrain.areas(island)` (also meta
## "areas" on the island node) and finds ground with `ground_point(island, local)`
## or `random_point(area)`. The landing (towards +z), habitat spots and clue
## spots are kept free of collision. Children of the island placed at the old
## flat height (y = 1.5: guide, stores, clue spots) are set onto the ground once
## the island is built (`_settle_parent`), and habitat spots are moved onto the
## ground in place (`_settle_habitats`).

const RADIUS := 47.0
## Radius of the coast at the landing (the ship's ramp reaches the beach here).
const LANDING_R := 49.6
## Centre of the flat landing area (guide and stores stand here).
const LANDING := Vector3(0, 1.5, 28)
const CELL := 1.25
const MAX_GRID := 181
## Chimney tops of the houses (local), for smoke; [height above the house's base].
## Round 6 look fix: only every Nth chimney smokes (a row of identical plumes looked mechanical).
const CHIMNEY_SMOKE_EVERY := 2
## Round 6: each house's roof from the eaves to the ridge (metres up, measured
## from the models) for the camera-only roof box.
const HOUSE_ROOF := {"house_a": Vector2(4.9, 8.45), "house_b": Vector2(4.9, 8.45), "house_c": Vector2(2.9, 6.25)}
const CHIMNEY := {"house_a": Vector3(1.4, 8.5, -0.9), "house_b": Vector3(1.4, 8.5, -0.9), "house_c": Vector3(1.4, 6.3, -0.9)}

## theme -> [top colour, lip/side colour, beach colour, ground kind, path colour]
const GROUND := {
	"cliffs": ["78a552", "8a7a62", "e6d3a3", "grass", "c2a878"],
	"harbour": ["7fae55", "8f7a5e", "e8d6a6", "grass", "a9764c"],
	"woodland": ["5c9a3a", "6e5038", "dcc596", "grass", "b38a58"],
	"marsh": ["6f9246", "5d4c36", "a89a70", "grass", "9c8457"],
	"reef": ["f0d9a0", "d2a96a", "f6e6bb", "two_tone", "d9b97c"],
	"badlands": ["e09b5c", "a9532f", "ecc68c", "two_tone", "c98d55"],
	"peaks": ["e4edf5", "8d9db2", "a2adb8", "two_tone", "a7b6c4"],
	"sky": ["7cc45c", "8a6a4c", "ffffff", "grass", "d2c2f0"],
}

## Island shape per theme: size = range of the far coast's radius (m), noise =
## height of the rolling ground (m), tilt = how much the land leans up towards
## its high side (m), elong = how stretched the island is, knolls = extra
## unnamed hillocks.
const SHAPE := {
	"cliffs": {"size": [64.0, 80.0], "noise": 1.6, "tilt": 3.0, "elong": 0.16, "knolls": 3},
	"harbour": {"size": [68.0, 84.0], "noise": 0.8, "tilt": 2.5, "elong": 0.12, "knolls": 1},
	"woodland": {"size": [80.0, 96.0], "noise": 2.2, "tilt": 3.5, "elong": 0.14, "knolls": 4},
	"marsh": {"size": [78.0, 94.0], "noise": 0.5, "tilt": 0.8, "elong": 0.2, "knolls": 1},
	"reef": {"size": [62.0, 80.0], "noise": 1.0, "tilt": 1.5, "elong": 0.22, "knolls": 2},
	"badlands": {"size": [70.0, 88.0], "noise": 1.4, "tilt": 3.0, "elong": 0.16, "knolls": 3},
	"peaks": {"size": [74.0, 92.0], "noise": 2.2, "tilt": 4.5, "elong": 0.12, "knolls": 4},
	"sky": {"size": [58.0, 70.0], "noise": 1.2, "tilt": 2.0, "elong": 0.12, "knolls": 2},
}

## Areas per theme: [name, kind, angle (deg; 0 = landing, 90 = +x), angle jitter
## (deg), distance from the centre (0 centre .. 1 coast), radius (m), height (m;
## rise of cliffs/hills/crags, depth of hollows)]. The layout is mirrored for some
## seeds. Every island also gets "Landing" (kind landing).
## Kinds: cliffs, point (headland), cove (bay with a beach), rocks, meadow, woods,
## pond, marsh, hollow, hill, crag, plateau, dunes, snowfield, reef, town, square,
## harbour (quay), garden.
const AREAS := {
	"cliffs": [
		["Bird Cliffs", "cliffs", 180, 20, 0.8, 20, 10.0],
		["Clifftop Meadow", "meadow", 140, 20, 0.45, 15, 0.5],
		["Lighthouse Point", "point", 100, 12, 0.88, 9, 3.0],
		["Seal Cove", "cove", -100, 12, 0.84, 12, 0.0],
		["Tide Pools", "rocks", -50, 8, 0.82, 10, 0.5],
		["Otter Burn", "pond", -150, 15, 0.5, 9, 1.0],
	],
	"harbour": [
		["Market Square", "square", 0, 0, 0.17, 9, 0.0],
		["Old Town", "town", 180, 15, 0.56, 28, 0.0],
		["Clock Tower Hill", "hill", 115, 12, 0.6, 12, 5.0],
		["The Quay", "harbour", -95, 10, 0.9, 13, 0.0],
		["Lighthouse Point", "point", -155, 12, 0.9, 8, 2.5],
		["Allotments", "garden", 62, 8, 0.6, 9, 0.0],
		["Sandy Bay", "cove", 150, 10, 0.86, 10, 0.0],
	],
	"woodland": [
		["Old Oak Wood", "woods", 180, 20, 0.5, 26, 1.5],
		["Fern Hollow", "hollow", -110, 15, 0.5, 12, -2.2],
		["Woodland Pond", "pond", 100, 15, 0.45, 11, 1.0],
		["Sunny Glade", "meadow", -45, 10, 0.55, 11, 0.0],
		["Mossy Ridge", "rocks", 140, 15, 0.8, 13, 4.0],
		["Pebble Shore", "cove", -75, 8, 0.86, 10, 0.0],
		["Birch Copse", "woods", 55, 10, 0.62, 10, 0.5],
	],
	"marsh": [
		["Reedbeds", "marsh", -140, 15, 0.55, 24, 0.0],
		["Heron Pools", "pond", 120, 15, 0.5, 14, 1.0],
		["Willow Carr", "woods", 170, 12, 0.75, 13, 0.5],
		["Dry Meadow", "meadow", 60, 12, 0.55, 13, 1.0],
		["Mudflats", "cove", -75, 8, 0.86, 12, 0.0],
	],
	"reef": [
		["Palm Grove", "woods", 165, 20, 0.45, 18, 1.0],
		["Turtle Beach", "cove", -100, 12, 0.84, 15, 0.0],
		["Blue Lagoon", "pond", 85, 12, 0.5, 13, 1.0],
		["Coral Shallows", "reef", -165, 12, 0.9, 14, 0.0],
		["Lookout Rocks", "point", 130, 12, 0.88, 9, 4.0],
		["Seagrass Dunes", "dunes", -45, 8, 0.58, 11, 0.0],
	],
	"badlands": [
		["Red Mesas", "plateau", 180, 15, 0.55, 16, 6.0],
		["Dry Wash", "hollow", -110, 15, 0.5, 12, -2.0],
		["Oasis", "pond", 90, 15, 0.45, 10, 1.0],
		["Dune Field", "dunes", -45, 8, 0.6, 13, 0.0],
		["Hoodoo Ridge", "cliffs", 130, 12, 0.82, 14, 7.0],
		["Cactus Flats", "meadow", 45, 8, 0.6, 11, 0.0],
	],
	"peaks": [
		["Summit Crags", "crag", 175, 15, 0.42, 22, 13.0],
		["Eagle Cliffs", "cliffs", -150, 12, 0.84, 13, 8.0],
		["Snowfield", "snowfield", -100, 12, 0.55, 14, 2.0],
		["Pine Woods", "woods", 110, 15, 0.6, 14, 1.0],
		["Alpine Meadow", "meadow", -45, 10, 0.52, 12, 0.5],
		["Frozen Tarn", "pond", 55, 10, 0.55, 11, 1.0],
	],
	"sky": [
		["Crystal Spire", "crag", 180, 15, 0.45, 14, 7.0],
		["Cloud Meadow", "meadow", -60, 12, 0.5, 13, 0.0],
		["Bell Garden", "garden", 70, 12, 0.55, 10, 0.0],
		["Sky Pool", "pond", 130, 12, 0.5, 9, 1.0],
		["Windy Edge", "rocks", -140, 12, 0.82, 10, 0.0],
	],
}

## Ground tint of each area kind: [colour, strength]. Per-theme overrides in KIND_TINT_THEME.
const KIND_TINT := {
	"meadow": ["b4d46a", 0.5], "woods": ["3f6e33", 0.6], "rocks": ["9a9284", 0.55],
	"cliffs": ["9db86a", 0.25], "point": ["a8b878", 0.3], "pond": ["6f6a45", 0.0],
	"marsh": ["7d8c4a", 0.6], "hollow": ["4f7d35", 0.5], "hill": ["8fbf5c", 0.3],
	"crag": ["a8a49a", 0.5], "plateau": ["c47a45", 0.4], "dunes": ["ecc68c", 0.75],
	"snowfield": ["f4f8fc", 0.9], "town": ["a6a079", 0.35], "square": ["c9b89a", 0.9],
	"harbour": ["b9a88a", 0.7], "garden": ["7a5a3a", 0.35], "cove": ["e8d6a6", 0.0],
	"reef": ["f0d9a0", 0.0], "landing": ["000000", 0.0],
}
const KIND_TINT_THEME := {
	"peaks": {"meadow": ["8fbf5c", 0.75], "woods": ["7fa36a", 0.55], "rocks": ["9aa3ad", 0.5], "crag": ["eef3f8", 0.35]},
	"badlands": {"meadow": ["d9a466", 0.35], "dunes": ["f0cf94", 0.8], "hollow": ["b86a3a", 0.45]},
	"reef": {"woods": ["9cc26a", 0.55], "dunes": ["e8d6a6", 0.6], "rocks": ["b8a888", 0.45]},
	"sky": {"crag": ["c7b8f0", 0.45], "garden": ["a5d670", 0.4], "rocks": ["a89cc0", 0.4]},
	"marsh": {"meadow": ["9bb85a", 0.35]},
}
## Small ground cover per theme: [grass, flowers, small rocks].
const FLORA := {
	"cliffs": [["grass_tuft_a", "grass_tuft_b"], ["sea_thrift", "flowers_a"], ["rock_small_a", "rock_small_b"]],
	"harbour": [["grass_tuft_a", "grass_tuft_b"], ["flowers_a", "flowers_b"], ["rock_small_a"]],
	"woodland": [["grass_tuft_a", "grass_tuft_b"], ["flowers_a", "flowers_b"], ["rock_small_a", "rock_small_b"]],
	"marsh": [["grass_tuft_b", "grass_tuft_a", "marsh_tussock"], ["flowers_b"], ["rock_small_b"]],
	"reef": [["grass_tuft_b"], ["flowers_a", "shell_conch", "shell_scallop"], ["rock_small_b", "starfish"]],
	"badlands": [["grass_tuft_b", "dry_shrub"], ["cactus_round", "dry_shrub", "tumbleweed"], ["rock_small_a", "rock_small_b"]],
	"peaks": [["grass_tuft_a", "grass_tuft_b"], ["alpine_flowers"], ["rock_small_a", "rock_small_b"]],
	"sky": [["grass_tuft_a", "grass_tuft_b"], ["sky_flower", "sky_puffball", "sky_bells", "flowers_a"], ["rock_small_b"]],
}
## Cover mix per area kind: [grass, flowers, rocks, extra props].
const COVER := {
	"_": [1.0, 0.25, 0.08, []],
	"meadow": [1.0, 0.9, 0.04, []],
	"woods": [0.6, 0.1, 0.05, ["fern", "fern", "mushroom_red", "mushroom_cluster"]],
	"rocks": [0.35, 0.08, 0.9, []],
	"cliffs": [0.7, 0.6, 0.25, []],
	"point": [0.8, 0.4, 0.3, []],
	"marsh": [0.6, 0.08, 0.0, ["marsh_tussock", "reeds_clump", "marsh_tussock"]],
	"hollow": [0.6, 0.1, 0.1, ["fern", "mushroom_cluster"]],
	"snowfield": [0.03, 0.03, 0.25, []],
	"crag": [0.25, 0.15, 0.6, []],
	"dunes": [0.45, 0.05, 0.05, []],
	"town": [0.25, 0.25, 0.0, []],
	"square": [0.0, 0.0, 0.0, []],
	"harbour": [0.1, 0.0, 0.0, []],
	"landing": [0.5, 0.3, 0.04, []],
	"garden": [0.4, 0.8, 0.0, []],
	"cove": [0.25, 0.0, 0.3, []],
	"reef": [0.3, 0.1, 0.2, []],
	"hill": [1.0, 0.5, 0.1, []],
	"plateau": [0.4, 0.3, 0.4, []],
}

## Grass (LookGrass) per area kind: how much of the green ground grows dense grass
## (woods are shadier, towns and quays mostly paved). Kinds not listed: 1.
const GRASS_KIND := {"woods": 0.6, "hollow": 0.85, "rocks": 0.3, "crag": 0.25, "plateau": 0.35,
	"town": 0.3, "square": 0.0, "harbour": 0.0, "garden": 0.45, "landing": 0.55, "snowfield": 0.0,
	"reef": 0.0, "cove": 0.0, "marsh": 0.9}

## Trees and bushes in loose groves across the island: [names, m² of land per
## grove, trees per grove (min, max), grove spread (m)].
const GROVES := {
	"woodland": [["tree_round_a", "tree_round_b", "tree_round_c", "tree_birch", "tree_oak_big"], 450.0, [3, 7], 6.0],
	"harbour": [["tree_round_a", "tree_round_b", "bush_a", "bush_berry"], 1800.0, [2, 4], 4.0],
	"cliffs": [["bush_a", "bush_b", "bush_berry"], 1600.0, [2, 4], 3.0],
	"marsh": [["willow", "bush_b", "tree_birch", "bush_a"], 1300.0, [2, 4], 4.5],
	"reef": [["palm_a", "palm_b", "bush_b"], 900.0, [2, 5], 5.0],
	"badlands": [["cactus_tall", "cactus_pads", "dry_shrub"], 1200.0, [1, 3], 4.0],
	"peaks": [["pine"], 650.0, [3, 6], 5.0],
	"sky": [["tree_round_c", "bush_a", "crystal_cluster_b"], 1500.0, [2, 4], 4.0],
}
## Area kinds where groves may grow (chance per grove).
const GROVE_IN := {"_": 1.0, "meadow": 0.3, "woods": 1.0, "hollow": 0.8, "hill": 0.6, "rocks": 0.4,
	"cliffs": 0.15, "point": 0.2, "marsh": 0.3, "plateau": 0.3, "garden": 0.0}

var theme := ""
var island_id := ""
## Named areas: [{name, kind, center (local, on the ground), radius, ...}].
var areas_list: Array = []
## Highest ground point (local y), for things that raycast for ground.
var max_ground_y := TOP
## Still water: [{center: Vector3 (on the surface), r, depth, level}].
var pools: Array = []
## Winding paths (and streets): Array of PackedVector3Array (local, y = 0).
var paths: Array = []

var _chimneys: Array = []
var _shape: Dictionary
var _rmax := 70.0
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _tilt_dir := Vector2(0, -1)
var _cliff := PackedFloat32Array()
var _hf := PackedFloat32Array()
var _pw := PackedFloat32Array()
var _pc := PackedColorArray()
## Grass per grid point: density 0..1 and colour (linear, alpha = dryness).
var _gd := PackedFloat32Array()
var _gc := PackedColorArray()
var _n := 0
var _cell := CELL
var _org := Vector2.ZERO
var _sky := false
var _houses: Array = []
## Unnamed hillocks: [Vector2 centre, radius, height].
var _knolls: Array = []


# --- Public API ---------------------------------------------------------------

## Named areas of a generated island: name -> {center: Vector3 (island-local,
## on the ground), radius: float, kind: String, global: Vector3}. Empty for
## islands without a generated terrain.
static func areas(island: Node) -> Dictionary:
	var t := terrain_of(island)
	return t.get_areas() if t else {}


## The generated terrain under an island node (or null).
static func terrain_of(island: Node) -> IslandTerrain:
	if island == null:
		return null
	if island is IslandTerrain:
		return island
	for c in island.get_children():
		if c is IslandTerrain:
			return c
	return null


## The ground under an island-local point (x, z), as an island-local point.
static func ground_point(island: Node, local: Vector3) -> Vector3:
	var t := terrain_of(island)
	if t == null:
		return Vector3(local.x, TOP, local.z)
	return Vector3(local.x, t.ground_y(local), local.z)


func get_areas() -> Dictionary:
	var out := {}
	for a in areas_list:
		out[a.name] = {"center": a.center, "radius": a.radius, "kind": a.kind, "global": to_global(a.center)}
	return out


## Ground height (local y) at a local point.
func ground_y(local: Vector3) -> float:
	return _height_at(Vector3(local.x, 0, local.z))


## True on still water (ponds, pools) or out at sea.
func is_water(local: Vector3) -> bool:
	return _in_water(local, 0.0) or ground_y(local) < 0.0


## Name of the area a local point is in ("" outside every area).
func area_at(local: Vector3) -> String:
	var a: Variant = _area_at(local)
	return "" if a == null else String(a.name)


## A random walkable land point (local, on the ground) inside an area (its name
## or its dictionary): dry, not steep (for a pond: on its bank). Falls back to
## the area's centre.
func random_point(area: Variant, rand: RandomNumberGenerator = null) -> Vector3:
	var info: Dictionary = {}
	for a in areas_list:
		if (area is String and a.name == area) or (area is Dictionary and a.name == area.get("name", "")):
			info = a
	if info.is_empty() and area is Dictionary:
		info = area
	if info.is_empty():
		return LANDING
	var rr := rand if rand else rng
	var c: Vector3 = info.center
	# Ponds: somewhere on the bank.
	var inner := 0.95 if info.kind == "pond" else 0.0
	var outer := 1.5 if info.kind == "pond" else 1.0
	for k in 40:
		var ang := rr.randf() * TAU
		var d := sqrt(rr.randf_range(inner * inner, outer * outer)) * float(info.radius)
		var p := Vector3(c.x + sin(ang) * d, 0, c.z + cos(ang) * d)
		if _land_d(p) < -1.5 and not _in_water(p, 0.6) and _slope(p) < 0.6:
			return Vector3(p.x, ground_y(p), p.z)
	return c


# --- Build ----------------------------------------------------------------------

func build_theme(theme_name: String, habitats: Array) -> void:
	theme = theme_name
	var parent := get_parent()
	if parent and parent.get("island_id") != null:
		island_id = String(parent.get("island_id"))
	rng.seed = hash("island_" + (island_id if island_id != "" else theme))
	snowy = theme == "peaks"
	_sky = theme == "sky"
	_shape = SHAPE.get(theme, SHAPE.cliffs)
	_plan_clear(habitats)
	_landing_path(Color(GROUND.get(theme, GROUND.cliffs)[4]))
	_plan_island()
	_build_ground()
	_build_water()
	_plan_paths()
	_build_mesh()
	_settle_habitats(habitats)
	for a in areas_list:
		_dress_area(a)
	_coast_dress()
	_groves()
	_fill()
	if _sky:
		_sky_under()
	_flush()
	_grass_keep_clear()
	add_to_group("grass_field")
	# Wind-blown leaves, fireflies, birds, fish... (FxKit), plus smoke from the chimneys.
	var amb := FxKit.ambient(self, theme, _avg_r() - 4.0, TOP, 0)
	for c in amb.get_children():
		if c is Node3D and not c.has_meta("follow"):
			var n3 := c as Node3D
			n3.position.y += _height_at(Vector3(n3.position.x, 0, n3.position.z)) - TOP
	for i in _chimneys.size():
		if i % CHIMNEY_SMOKE_EVERY == 0:
			FxKit.attach(amb, "chimney_smoke", _chimneys[i])
	if parent:
		parent.set_meta("areas", get_areas())
		_settle_parent.call_deferred()


## Habitat centres, creature spots and clue spots stay walkable.
func _plan_clear(habitats: Array) -> void:
	for h in habitats:
		var c: Vector3 = h.center
		keep_clear.append([c, 3.5])
		for s in h.spots:
			keep_clear.append([s, 2.0])
		var out := c.normalized()
		var side := Vector3(out.z, 0, -out.x)
		for p in [c + side * 6.0, c + out * 7.0, c - side * 6.0, c - out * 5.0, c + side * 4.0]:
			keep_clear.append([p, 2.2])


## Puts the gameplay's habitat spots onto the ground (they are planned at y = 1.5).
func _settle_habitats(habitats: Array) -> void:
	for h in habitats:
		var spots: Array = h.spots
		for i in spots.size():
			var s: Vector3 = spots[i]
			spots[i] = Vector3(s.x, _height_at(Vector3(s.x, 0, s.z)) + (s.y - TOP), s.z)


## Children of the island placed at the old flat height (guide, stores, clue
## spots...) are moved onto the ground.
func _settle_parent() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for c in parent.get_children():
		if c == self or not (c is Node3D) or c.is_in_group("anchor"):
			continue
		var n3 := c as Node3D
		if absf(n3.position.y - TOP) < 0.05:
			n3.position.y = _height_at(Vector3(n3.position.x, 0, n3.position.z))


# --- Shape: outline, areas, relief --------------------------------------------

func _plan_island() -> void:
	var size: Array = _shape.size
	_rmax = rng.randf_range(size[0], size[1])
	var elong: float = _shape.elong
	var elong_dir := rng.randf_range(-PI, PI)
	var ph := []
	for k in 5:
		ph.append(rng.randf() * TAU)
	_noise.seed = rng.randi()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.022
	_noise.fractal_octaves = 3
	_noise2.seed = rng.randi()
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.frequency = 0.09
	_noise2.fractal_octaves = 2
	# Base coastline (no bays yet).
	var segs := 256
	outline.resize(segs)
	_cliff.resize(segs)
	for k in segs:
		var a := TAU * k / segs
		var aw := wrapf(a, -PI, PI)
		var back := smoothstep(0.3, 1.9, absf(aw))
		var r := lerpf(LANDING_R + 4.0, _rmax, back)
		r *= 1.0 + elong * cos(2.0 * (a - elong_dir)) * back
		r += r * (0.035 * sin(3 * a + ph[0]) + 0.03 * sin(5 * a + ph[1]) + 0.02 * sin(8 * a + ph[2])
				+ 0.012 * sin(13 * a + ph[3])) * (0.3 + 0.7 * back)
		outline[k] = r
	# Areas: angles from the recipe, mirrored for some islands, pushed apart.
	var mirror := -1.0 if rng.randf() < 0.5 else 1.0
	areas_list = [{"name": "Landing", "kind": "landing", "angle": 0.0, "u": 0.0, "radius": 11.0, "height": 0.0}]
	for spec in AREAS.get(theme, AREAS.cliffs):
		areas_list.append({"name": spec[0], "kind": spec[1],
			"angle": wrapf(deg_to_rad(float(spec[2]) * mirror + rng.randf_range(-spec[3], spec[3])), -PI, PI),
			"u": float(spec[4]) * rng.randf_range(0.93, 1.05), "radius": float(spec[5]) * rng.randf_range(0.9, 1.12),
			"height": float(spec[6]) * rng.randf_range(0.85, 1.15)})
	for _it in 40:
		var moved := false
		for i in range(1, areas_list.size()):
			var ai: Dictionary = areas_list[i]
			if ai.kind != "square":
				var amin: float = 0.5 + float(ai.radius) / maxf(float(ai.u) * _outline_r(ai.angle), 8.0) * 0.6
				if float(ai.u) > 0.25 and absf(ai.angle) < amin:
					ai.angle = amin * (1.0 if ai.angle >= 0.0 else -1.0)
			for j in range(i + 1, areas_list.size()):
				var aj: Dictionary = areas_list[j]
				var pi_ := _polar(ai.angle, float(ai.u) * _outline_r(ai.angle))
				var pj := _polar(aj.angle, float(aj.u) * _outline_r(aj.angle))
				var need: float = (float(ai.radius) + float(aj.radius)) * 0.78
				if pi_.distance_to(pj) < need:
					var s := 1.0 if wrapf(aj.angle - ai.angle, -PI, PI) >= 0.0 else -1.0
					ai.angle = wrapf(ai.angle - 0.03 * s, -PI, PI)
					aj.angle = wrapf(aj.angle + 0.03 * s, -PI, PI)
					moved = true
		if not moved:
			break
	# Bays and headlands change the coastline.
	for k in segs:
		var a := TAU * k / segs
		var r: float = outline[k]
		for ar in areas_list:
			var da := wrapf(a - float(ar.angle), -PI, PI)
			var sig: float = float(ar.radius) * 1.25 / maxf(r, 20.0)
			match ar.kind:
				"cove":
					r -= (float(ar.radius) * 0.75 + 4.0) * exp(-pow(da / sig, 2.0))
				"harbour":
					r -= (float(ar.radius) * 0.55 + 3.0) * exp(-pow(da / sig, 2.0))
				"point":
					r += float(ar.radius) * 1.1 * exp(-pow(da / (sig * 0.8), 2.0))
				"reef":
					r += float(ar.radius) * 0.3 * exp(-pow(da / sig, 2.0))
		var aw := wrapf(a, -PI, PI)
		var lw := 1.0 - smoothstep(0.18, 0.45, absf(aw))
		outline[k] = clampf(lerpf(r, LANDING_R + 0.8 * sin(3 * a + ph[0]), lw), 34.0, 112.0)
	# Centres of the areas.
	for ar in areas_list:
		if ar.kind == "landing":
			ar.center = LANDING
		elif ar.kind == "square":
			ar.center = Vector3(0, 0, float(ar.u) * LANDING_R)
		else:
			var p := _polar(ar.angle, float(ar.u) * _outline_r(ar.angle))
			ar.center = Vector3(p.x, 0, p.y)
	_keep_ponds_clear()
	# Steep coasts (cliffs, headlands, quay walls).
	var high := Vector2.ZERO
	for k in segs:
		var a := TAU * k / segs
		var c := 0.0
		if not _sky:
			for ar in areas_list:
				var kc: float = {"cliffs": 1.0, "point": 0.55, "harbour": 0.45, "rocks": 0.3}.get(ar.kind, 0.0)
				if ar.kind == "crag" and float(ar.u) > 0.6:
					kc = 0.6
				if kc > 0.0:
					c = maxf(c, kc * _ang_w(a, ar))
		c *= smoothstep(0.4, 0.7, absf(wrapf(a, -PI, PI)))
		_cliff[k] = c
	for ar in areas_list:
		if ar.kind in ["cliffs", "crag", "plateau", "hill"]:
			high += Vector2(ar.center.x, ar.center.z).normalized() * float(ar.height)
	_tilt_dir = high.normalized() if high.length() > 0.1 else Vector2(0, -1).rotated(rng.randf_range(-1.0, 1.0))
	# A few unnamed hillocks between the areas.
	var ktries := 0
	while _knolls.size() < int(_shape.get("knolls", 0)) and ktries < 60:
		ktries += 1
		var ang := rng.randf_range(-PI, PI)
		var kc := _polar(ang, _outline_r(ang) * rng.randf_range(0.3, 0.75))
		var kr := rng.randf_range(11.0, 17.0)
		if kc.distance_to(Vector2(LANDING.x, LANDING.z)) < kr + 14.0:
			continue
		var ok := true
		for ar in areas_list:
			if kc.distance_to(Vector2(ar.center.x, ar.center.z)) < float(ar.radius) * 0.8 + kr * 0.5:
				ok = false
		if ok:
			_knolls.append([kc, kr, rng.randf_range(2.0, 4.0)])
	# Flattening targets and the pools (they need the relief, so come last).
	for ar in areas_list:
		ar.c2 = Vector2(ar.center.x, ar.center.z)
	for ar in areas_list:
		if ar.kind in ["town", "square", "garden", "harbour", "pond"]:
			ar.flat_to = 0.0 if ar.kind == "harbour" else _relief(ar.c2.x, ar.c2.y)
	for ar in areas_list:
		if ar.kind == "pond":
			var level := TOP + _elev(ar.c2.x, ar.c2.y, false) - 0.32
			pools.append({"center": Vector3(ar.c2.x, level, ar.c2.y), "r": float(ar.radius), "depth": 1.1, "level": level})
		elif ar.kind == "marsh":
			var tries := 0
			var made := 0
			while made < 11 and tries < 80:
				tries += 1
				var ang := rng.randf() * TAU
				var d := sqrt(rng.randf()) * float(ar.radius) * 0.85
				var c := Vector3(ar.c2.x + sin(ang) * d, 0, ar.c2.y + cos(ang) * d)
				var r := rng.randf_range(3.0, 6.5)
				if _land_d(c) > -r - 4.0 or not _clear_of_keep(c, r + 1.5) or _in_water(c, r + 2.0):
					continue
				var level := TOP + _elev(c.x, c.z, false) - 0.25
				pools.append({"center": Vector3(c.x, level, c.z), "r": r, "depth": 0.85, "level": level})
				made += 1


## Ponds keep away from the gameplay's habitat and clue spots.
func _keep_ponds_clear() -> void:
	for ar in areas_list:
		if ar.kind != "pond":
			continue
		var best: Variant = null
		for k in 25:
			var u: float = float(ar.u) + [0.0, -0.1, 0.1, -0.2, 0.15][k % 5]
			var ang: float = float(ar.angle) + [0.0, 0.12, -0.12, 0.25, -0.25][int(k / 5.0) % 5]
			var rr: float = float(ar.radius) * (1.0 if k < 15 else 0.75)
			var p := _polar(ang, u * _outline_r(ang))
			var c := Vector3(p.x, 0, p.y)
			if _clear_of_keep(c, rr * 1.15 + 0.5) and _land_d(c) < -rr - 6.0 and absf(wrapf(ang, -PI, PI)) > 0.45:
				best = [c, rr, ang, u]
				break
		if best == null:
			ar.kind = "hollow"
			ar.height = -1.2
			continue
		ar.center = best[0]
		ar.radius = best[1]
		ar.angle = best[2]
		ar.u = best[3]


func _clear_of_keep(p: Vector3, r: float) -> bool:
	for k in keep_clear:
		if Vector2(p.x - k[0].x, p.z - k[0].z).length() < r + float(k[1]) * 0.5:
			return false
	return true


func _polar(a: float, r: float) -> Vector2:
	return Vector2(sin(a), cos(a)) * r


## 1 inside an area's slice of the island (by angle), fading towards its sides.
func _ang_w(a: float, ar: Dictionary) -> float:
	var da := absf(wrapf(a - float(ar.angle), -PI, PI))
	var w: float = clampf(float(ar.radius) / maxf(float(ar.u) * _outline_r(ar.angle), 10.0), 0.2, 0.9) + 0.12
	return 1.0 - smoothstep(w * 0.25, w * 1.15, da)


func _cliff_at(a: float) -> float:
	var f := fposmod(a, TAU) / TAU * _cliff.size()
	var k := int(f) % _cliff.size()
	return lerpf(_cliff[k], _cliff[(k + 1) % _cliff.size()], f - floorf(f))


## Distance (m) outside the coast along the ray from the centre (negative = on land).
func _land_d(p: Vector3) -> float:
	return Vector2(p.x, p.z).length() - _outline_r(atan2(p.x, p.z))


## Rolling ground, the lean of the land and the areas' hills and hollows (m above TOP).
func _relief(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var amp: float = _shape.noise
	var e := _noise.get_noise_2d(x, z) * amp + amp * 0.35
	e += float(_shape.tilt) * smoothstep(-0.2, 1.0, p.dot(_tilt_dir) / _rmax)
	var a := atan2(x, z)
	var u := p.length() / _outline_r(a)
	for k in _knolls:
		e += float(k[2]) * (1.0 - smoothstep(0.0, float(k[1]) * 1.4, p.distance_to(k[0])))
	for ar in areas_list:
		var r: float = ar.radius
		var h: float = ar.height
		var d: float = p.distance_to(ar.c2) if ar.has("c2") else Vector2(x - ar.center.x, z - ar.center.z).length()
		match String(ar.kind):
			"cliffs":
				e += h * _ang_w(a, ar) * smoothstep(0.3, 0.97, u)
			"point":
				e += h * exp(-pow(d / (r * 1.2), 2.0))
			"hill", "crag":
				e += h * (1.0 - smoothstep(0.0, 1.7 * r, d))
			"plateau":
				e += h * (1.0 - smoothstep(0.6 * r, 1.6 * r, d))
			"hollow":
				e += h * (1.0 - smoothstep(0.3 * r, 1.3 * r, d))
			"rocks":
				var w := 1.0 - smoothstep(0.5 * r, 1.2 * r, d)
				if w > 0.0:
					e += w * (0.9 * (_noise2.get_noise_2d(x, z) * 0.5 + 0.5)) + h * (1.0 - smoothstep(0.0, 1.5 * r, d))
			"dunes":
				var w := 1.0 - smoothstep(0.5 * r, 1.2 * r, d)
				if w > 0.0:
					e += w * 1.3 * (0.5 + 0.5 * sin((x * 0.8 + z * 0.6) * TAU / 15.0 + _noise2.get_noise_2d(x, z) * 2.5))
			"marsh":
				e -= 0.6 * (1.0 - smoothstep(0.6 * r, 1.2 * r, d))
			"woods", "meadow", "snowfield":
				e += h * (1.0 - smoothstep(0.0, 1.4 * r, d))
	return e


## Height of the land (m above TOP) inside the coast; with_pools = dig the ponds.
func _elev(x: float, z: float, with_pools := true) -> float:
	var p := Vector2(x, z)
	var a := atan2(x, z)
	var u := p.length() / _outline_r(a)
	var e := _relief(x, z)
	for ar in areas_list:
		if not ar.has("flat_to"):
			continue
		var r: float = ar.radius
		var d: float = p.distance_to(ar.c2)
		var w := 0.0
		match String(ar.kind):
			"town": w = (1.0 - smoothstep(0.7 * r, 1.25 * r, d)) * 0.8
			"square": w = 1.0 - smoothstep(0.8 * r, 1.5 * r, d)
			"garden": w = (1.0 - smoothstep(0.8 * r, 1.4 * r, d)) * 0.8
			"harbour": w = (1.0 - smoothstep(0.9 * r, 1.6 * r, d)) * 0.95
			"pond": w = 1.0 - smoothstep(1.1 * r, 2.5 * r, d)
		if w > 0.0:
			e = lerpf(e, float(ar.flat_to), w)
	var c := _cliff_at(a)
	e *= lerpf(1.0 - smoothstep(0.8, 1.0, u), 1.0, c)
	if with_pools:
		for pl in pools:
			var d := p.distance_to(Vector2(pl.center.x, pl.center.z))
			var r: float = pl.r
			if d < r * 1.1:
				e -= float(pl.depth) * (1.0 - smoothstep(r * 0.5, r * 1.05, d))
	e = maxf(e, -1.3)
	# The landing stays exactly flat (ship ramp, guide, stores).
	var corridor := (1.0 - smoothstep(8.0, 13.0, absf(x))) * smoothstep(2.0, 9.0, z)
	var circle := 1.0 - smoothstep(14.0, 20.0, p.distance_to(Vector2(LANDING.x, LANDING.z)))
	return e * (1.0 - maxf(corridor, circle))


## Ground height anywhere: land, beach, cliff foot and sea floor.
func _ground_h(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := p.length()
	var a := atan2(x, z)
	var R := _outline_r(a)
	var d := r - R
	if d <= 0.0:
		return TOP + _elev(x, z)
	if _sky:
		if d < 0.5:
			return lerpf(TOP, 1.15, d / 0.5)
		if d < 0.9:
			return lerpf(1.15, 0.2, (d - 0.5) / 0.4)
		return lerpf(0.2, -0.6, clampf((d - 0.9) / 0.05, 0.0, 1.0))
	if d > 16.0:
		return SHORE[-1][1]
	var beach: float = SHORE[-1][1]
	for i in SHORE.size() - 1:
		if d <= SHORE[i + 1][0]:
			beach = lerpf(SHORE[i][1], SHORE[i + 1][1], (d - SHORE[i][0]) / (SHORE[i + 1][0] - SHORE[i][0]))
			break
	var c := _cliff_at(a)
	if c <= 0.01:
		return beach
	var edge := p * (R / maxf(r, 0.01))
	var top := TOP + _elev(edge.x, edge.y)
	var prof := [[0.0, top], [0.6, top - 0.3], [2.6, -1.2], [6.0, -2.2], [16.0, -3.5]]
	var cliff: float = -3.5
	for i in prof.size() - 1:
		if d <= prof[i + 1][0]:
			cliff = lerpf(prof[i][1], prof[i + 1][1], (d - prof[i][0]) / (prof[i + 1][0] - prof[i][0]))
			break
	return lerpf(beach, cliff, c)


func _avg_r() -> float:
	var s := 0.0
	for r in outline:
		s += r
	return s / outline.size()


# --- Ground mesh -------------------------------------------------------------

func _build_ground() -> void:
	var ext := 0.0
	for r in outline:
		ext = maxf(ext, r)
	ext += 2.0 if _sky else 17.0
	_n = int(ceil(2.0 * ext / CELL)) + 1
	_cell = CELL
	if _n > MAX_GRID:
		_n = MAX_GRID
		_cell = 2.0 * ext / (MAX_GRID - 1)
	_org = Vector2(-ext, -ext)
	_hf.resize(_n * _n)
	_pw.resize(_n * _n)
	_pc.resize(_n * _n)
	_pw.fill(0.0)
	for j in _n:
		var z := _org.y + j * _cell
		for i in _n:
			var x := _org.x + i * _cell
			var h := _ground_h(x, z)
			_hf[j * _n + i] = h
			max_ground_y = maxf(max_ground_y, h)
	for ar in areas_list:
		ar.center = Vector3(ar.center.x, _height_at(ar.center), ar.center.z)


## Ground height at a local point, matching the mesh's triangles exactly.
func _height_at(p: Vector3) -> float:
	if _hf.is_empty():
		return super._height_at(p)
	var fx := (p.x - _org.x) / _cell
	var fz := (p.z - _org.y) / _cell
	if fx < 0.0 or fz < 0.0 or fx >= _n - 1 or fz >= _n - 1:
		return -3.5 if not _sky else -0.6
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var h00 := _hf[j * _n + i]
	var h10 := _hf[j * _n + i + 1]
	var h01 := _hf[(j + 1) * _n + i]
	var h11 := _hf[(j + 1) * _n + i + 1]
	if fx >= fz:
		return h00 + fx * (h10 - h00) + fz * (h11 - h10)
	return h00 + fz * (h01 - h00) + fx * (h11 - h01)


## Steepness (rise per metre) at a local point.
func _slope(p: Vector3) -> float:
	var s := 0.7
	var dx := _height_at(p + Vector3(s, 0, 0)) - _height_at(p - Vector3(s, 0, 0))
	var dz := _height_at(p + Vector3(0, 0, s)) - _height_at(p - Vector3(0, 0, s))
	return Vector2(dx, dz).length() / (2.0 * s)


func _build_mesh() -> void:
	var g: Array = GROUND.get(theme, GROUND.cliffs)
	var top := Color(g[0])
	var sand := Color(g[2])
	var cliff_col := Color(g[1])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(_n * _n)
	norms.resize(_n * _n)
	cols.resize(_n * _n)
	var tints := {}
	for ar in areas_list:
		var t: Array = KIND_TINT_THEME.get(theme, {}).get(ar.kind, KIND_TINT.get(ar.kind, ["000000", 0.0]))
		tints[ar.name] = [Color(t[0]), float(t[1])]
	var snow_line := TOP + 7.0
	# Broad patches of warmer and deeper ground colour.
	var warm := Color.from_hsv(fposmod(top.h - 0.05, 1.0), top.s * 0.95, minf(top.v * 1.08, 1.0))
	var deep := Color.from_hsv(fposmod(top.h + 0.03, 1.0), minf(top.s * 1.1, 1.0), top.v * 0.82)
	var outside := PackedByteArray()
	outside.resize(_n * _n)
	_gd.resize(_n * _n)
	_gc.resize(_n * _n)
	var gk := {}
	for ar in areas_list:
		gk[ar.name] = float(GRASS_KIND.get(ar.kind, 1.0))
	for j in _n:
		for i in _n:
			var idx := j * _n + i
			var x := _org.x + i * _cell
			var z := _org.y + j * _cell
			var h := _hf[idx]
			var a := atan2(x, z)
			var R := _outline_r(a)
			var r := Vector2(x, z).length()
			var d := r - R
			var v := Vector3(x, h, z)
			outside[idx] = 0
			# Past the edge (sky: the rim; sea: the sea floor 16 m out) points are
			# pulled onto a smooth ring so the mesh ends cleanly.
			var edge_d := 0.95 if _sky else 16.0
			if d > edge_d:
				var k := (R + edge_d) / maxf(r, 0.01)
				v = Vector3(x * k, -0.6 if _sky else float(SHORE[-1][1]), z * k)
				outside[idx] = 1
			verts[idx] = v
			var hl := _hf[j * _n + maxi(i - 1, 0)]
			var hr := _hf[j * _n + mini(i + 1, _n - 1)]
			var hd := _hf[maxi(j - 1, 0) * _n + i]
			var hu := _hf[mini(j + 1, _n - 1) * _n + i]
			norms[idx] = Vector3(-(hr - hl) / (2.0 * _cell), 1.0, -(hu - hd) / (2.0 * _cell)).normalized()
			# Colour: theme ground, area tints, mud round pools, sand at the shore, paths.
			var n1 := _noise.get_noise_2d(x * 2.3, z * 2.3)
			var n0 := _noise.get_noise_2d(x * 0.6 + 300.0, z * 0.6)
			var col := top.lerp(warm, smoothstep(-0.1, 0.5, n0) * 0.45).lerp(deep, smoothstep(-0.05, -0.5, n0) * 0.4)
			col = col.lightened(0.05 * n1) if n1 > 0.0 else col.darkened(-0.06 * n1)
			for ar in areas_list:
				var tw: Array = tints[ar.name]
				if tw[1] <= 0.0:
					continue
				var dd := Vector2(x - ar.center.x, z - ar.center.z).length() + n1 * 4.0
				var w := 1.0 - smoothstep(float(ar.radius) * 0.55, float(ar.radius) * 1.15, dd)
				if w > 0.0:
					col = col.lerp(tw[0], w * tw[1])
			for pl in pools:
				var dd := Vector2(x - pl.center.x, z - pl.center.z).length()
				var w := 1.0 - smoothstep(float(pl.r) * 0.95, float(pl.r) * 1.35, dd)
				if w > 0.0:
					col = col.lerp(Color("6f6a45") if theme != "reef" else sand, w * 0.7)
			if snowy and h > snow_line:
				col = col.lerp(Color("f4f8fc"), smoothstep(snow_line, snow_line + 3.0, h) * 0.85)
			if not _sky:
				var c := _cliff_at(a)
				var ws := smoothstep(-3.5 + n1, -0.3, d) * (1.0 - c) + smoothstep(1.5, 4.0, d) * c
				col = col.lerp(sand, clampf(ws, 0.0, 1.0))
				if c > 0.0 and d > -0.5:
					col = col.lerp(cliff_col, c * smoothstep(-0.5, 0.8, d) * (1.0 - smoothstep(1.5, 4.0, d)))
			if _pw[idx] > 0.0:
				col = col.lerp(_pc[idx], _pw[idx])
			cols[idx] = col.srgb_to_linear()
			_grass_point(idx, col, x, z, h, d, norms[idx].y, outside[idx] == 1, n0, gk)
	var idxs := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in _n - 1:
		for i in _n - 1:
			var i00 := j * _n + i
			var i10 := i00 + 1
			var i01 := i00 + _n
			var i11 := i01 + 1
			if outside[i00] + outside[i10] + outside[i01] + outside[i11] >= 3:
				continue
			for t in [i00, i10, i11, i00, i11, i01]:
				idxs.append(t)
				faces.append(verts[t])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ArtKit.material_unique(Color.WHITE, "grass") as ShaderMaterial
	mat.set_shader_parameter("use_vertex_color", 1.0)
	mat.set_shader_parameter("side_color", cliff_col)
	mat.set_shader_parameter("top_threshold", 0.62)
	if g[3] == "two_tone":
		mat.set_shader_parameter("noise_strength", 0.1)
		mat.set_shader_parameter("noise_scale", 0.07)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	if _sky:
		_ring_mesh([[1.0, 0.9, -0.4], [0.985, 0.0, -2.6], [0.96, 0.0, -4.5]], ArtKit.material(Color("9a7656"), "rock"),
				false, 0.5, true, 64)
		_ring_mesh(SKY_UNDER, ArtKit.material(Color("8d82a8"), "rock"), false, 1.8, true, 64)


## Grass at one grid point, from the ground colour it ended up with (green =
## grass, sand = a few dune tufts, desert ground = sparse dry tufts, paths, rock,
## snow, mud and streets = none), the area it is in and how steep it is.
func _grass_point(idx: int, col: Color, x: float, z: float, h: float, coast_d: float, ny: float, out: bool,
		n0: float, gk: Dictionary) -> void:
	_gd[idx] = 0.0
	_gc[idx] = Color(0, 0, 0, 0)
	if out or h < 0.9 or ny < 0.78 or _pw[idx] > 0.35:
		return
	var gv := grass_for_color(col)
	var dens := gv.x
	var dry := gv.y
	if dens <= 0.0:
		return
	if dry < 0.5:
		# Lush: thinner in woods/towns/rocks, on steeper ground and towards paths.
		for ar in areas_list:
			var k: float = gk[ar.name]
			if k >= 1.0:
				continue
			var dd := Vector2(x - ar.center.x, z - ar.center.z).length()
			var w := 1.0 - smoothstep(float(ar.radius) * 0.6, float(ar.radius) * 1.1, dd)
			dens *= lerpf(1.0, k, w)
		dens *= smoothstep(0.78, 0.92, ny) * (1.0 - smoothstep(0.1, 0.35, _pw[idx]))
		# Sun-dried patches, more on breezy cliffs and the dry themes.
		dry = clampf(0.08 + smoothstep(0.1, 0.6, n0) * 0.3 + (0.15 if theme in ["cliffs", "badlands"] else 0.0), 0.0, 0.5)
	else:
		# Dune tufts only above the wet sand, thicker in dunes.
		if coast_d > -1.5:
			dens *= 0.4
		if _in_water(Vector3(x, 0, z), 1.0):
			return
	if dens <= 0.01:
		return
	_gd[idx] = dens
	var g := col if dry < 0.5 else col.lerp(Color(0.74, 0.7, 0.42), 0.55)
	var l := g.srgb_to_linear()
	_gc[idx] = Color(l.r, l.g, l.b, dry)


## Grass round props, houses and habitat spots thins out (after dressing).
func _grass_keep_clear() -> void:
	if _gd.is_empty():
		return
	for kc in keep_clear:
		var c: Vector3 = kc[0]
		var r: float = float(kc[1]) * 0.75
		var i0 := maxi(int((c.x - r - _org.x) / _cell), 0)
		var i1 := mini(int((c.x + r - _org.x) / _cell) + 1, _n - 1)
		var j0 := maxi(int((c.z - r - _org.y) / _cell), 0)
		var j1 := mini(int((c.z + r - _org.y) / _cell) + 1, _n - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				if Vector2(_org.x + i * _cell - c.x, _org.y + j * _cell - c.z).length() < r:
					_gd[j * _n + i] *= 0.3


func grass_rect() -> Rect2:
	if _gd.is_empty():
		return Rect2()
	var a := global_transform * Vector3(_org.x, 0, _org.y)
	var b := global_transform * Vector3(_org.x + (_n - 1) * _cell, 0, _org.y + (_n - 1) * _cell)
	var c := global_transform * Vector3(_org.x, 0, _org.y + (_n - 1) * _cell)
	var d := global_transform * Vector3(_org.x + (_n - 1) * _cell, 0, _org.y)
	var r := Rect2(Vector2(a.x, a.z), Vector2.ZERO)
	for p in [b, c, d]:
		r = r.expand(Vector2(p.x, p.z))
	return r


func grass_level() -> float:
	return global_position.y + TOP + 1.0


## Grass for LookGrass from the ground grid (bilinear between grid points).
func grass_grid(origin: Vector2, step: float, n: int) -> Dictionary:
	if _gd.is_empty():
		return {}
	var inv := global_transform.affine_inverse()
	var gy := global_position.y
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var cs := PackedColorArray()
	hs.resize(n * n)
	ds.resize(n * n)
	cs.resize(n * n)
	var any := false
	for j in n:
		for i in n:
			var idx := j * n + i
			var l := inv * Vector3(origin.x + i * step, 0.0, origin.y + j * step)
			hs[idx] = gy + _height_at(l)
			ds[idx] = 0.0
			cs[idx] = Color(0, 0, 0, 0)
			var fx := (l.x - _org.x) / _cell
			var fz := (l.z - _org.y) / _cell
			if fx < 0.0 or fz < 0.0 or fx >= _n - 1 or fz >= _n - 1:
				continue
			var gi := int(fx)
			var gj := int(fz)
			fx -= gi
			fz -= gj
			var g00 := gj * _n + gi
			var dv := lerpf(lerpf(_gd[g00], _gd[g00 + 1], fx), lerpf(_gd[g00 + _n], _gd[g00 + _n + 1], fx), fz)
			if dv <= 0.01:
				continue
			# Colour from the densest corner.
			var best := g00
			for o in [1, _n, _n + 1]:
				if _gd[g00 + o] > _gd[best]:
					best = g00 + o
			ds[idx] = dv
			cs[idx] = _gc[best]
			any = true
	if not any:
		return {}
	return {"h": hs, "d": ds, "c": cs}


## Water surfaces of the ponds and pools.
func _build_water() -> void:
	var water := {"marsh": "4f8f86", "woodland": "4f8f86", "reef": "2bc0c8", "badlands": "3fb3c4",
		"peaks": "9fd3e6", "sky": "8fd8f0", "cliffs": "4f9f9a", "harbour": "4f8f86"}
	for pl in pools:
		var r: float = pl.r
		var mi := _patch(pl.center, Vector2(r * 1.05, r * rng.randf_range(0.95, 1.08)), Color(water.get(theme, "4f8f86")),
				"pond", 0.0)
		mi.position.y = float(pl.level) - TOP
		mi.rotation.y = rng.randf() * TAU


func _in_water(p: Vector3, margin := 0.5) -> bool:
	for pl in pools:
		if Vector2(p.x - pl.center.x, p.z - pl.center.z).length() < float(pl.r) * 0.92 + margin:
			return true
	return false


## The area a point is in (the one it is deepest inside), or null.
func _area_at(p: Vector3) -> Variant:
	var best: Variant = null
	var bw := 0.0
	for ar in areas_list:
		var w := 1.0 - Vector2(p.x - ar.center.x, p.z - ar.center.z).length() / float(ar.radius)
		if w > bw:
			bw = w
			best = ar
	return best


# --- Paths and streets ---------------------------------------------------------

func _plan_paths() -> void:
	var g: Array = GROUND.get(theme, GROUND.cliffs)
	var path_col := Color(g[4])
	var street_col := Color("b9a88a")
	# The landing path is the start of the network.
	var trunk := PackedVector3Array()
	for k in 36:
		trunk.append(Vector3(0, 0, LANDING_R - 3.0 - k))
	var net: Array = [trunk]
	paths.append(trunk)
	var order := areas_list.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(a.center.x, a.center.z - LANDING.z).length() < Vector2(b.center.x, b.center.z - LANDING.z).length())
	for ar in order:
		if ar.kind == "landing":
			continue
		var target: Vector3 = ar.center
		target.y = 0
		if ar.kind == "pond":
			# Stop at the water's edge.
			var dir := Vector3(-target.x, 0, LANDING.z - target.z).normalized()
			target = target + dir * float(ar.radius) * 1.25
		if ar.kind in ["cove", "harbour", "reef"]:
			target = target * 0.93
		var start := _nearest_on(net, target)
		if Vector2(start.x - target.x, start.z - target.z).length() < 6.0:
			continue
		var line := _wind(start, target, 0.22)
		net.append(line)
		paths.append(line)
		var street: bool = theme == "harbour" and ar.kind in ["town", "square", "harbour"]
		_paint_line(line, 1.7 if street else 1.05, street_col if street else path_col)
	if theme == "harbour":
		_plan_streets(net, street_col)


func _nearest_on(net: Array, p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for line in net:
		for q: Vector3 in line:
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < bd:
				bd = d
				best = q
	return best


## A winding line from a to b (points every ~1 m), bending round ponds.
func _wind(a: Vector3, b: Vector3, bend: float) -> PackedVector3Array:
	var ab := b - a
	ab.y = 0
	var length := ab.length()
	var side := Vector3(ab.z, 0, -ab.x).normalized()
	var s1 := rng.randf_range(0.4, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p1 := a + ab / 3.0 + side * length * bend * s1
	var p2 := a + ab * 2.0 / 3.0 - side * length * bend * s1 * rng.randf_range(0.3, 1.0)
	var out := PackedVector3Array()
	var steps := maxi(int(length), 2)
	for k in steps + 1:
		var t := float(k) / steps
		var q := a.bezier_interpolate(p1, p2, b, t)
		q.y = 0
		for pl in pools:
			var c := Vector3(pl.center.x, 0, pl.center.z)
			var dv := q - c
			var need: float = float(pl.r) * 1.2
			if dv.length() < need and k < steps:
				q = c + dv.normalized() * need
		var ld := _land_d(q)
		if ld > -2.5:
			var len2 := Vector2(q.x, q.z).length()
			q *= (len2 - (ld + 2.5)) / maxf(len2, 0.1)
		out.append(q)
	return out


## Paints a line of ground colour (half-width hw).
func _paint_line(line: PackedVector3Array, hw: float, col: Color) -> void:
	for q in line:
		var w := hw * (1.0 + 0.18 * _noise2.get_noise_2d(q.x * 3.0, q.z * 3.0))
		_paint_disc(Vector2(q.x, q.z), w, col)


func _paint_disc(c: Vector2, hw: float, col: Color, strength := 1.0) -> void:
	var i0 := maxi(int((c.x - hw - 1.0 - _org.x) / _cell), 0)
	var i1 := mini(int((c.x + hw + 1.0 - _org.x) / _cell) + 1, _n - 1)
	var j0 := maxi(int((c.y - hw - 1.0 - _org.y) / _cell), 0)
	var j1 := mini(int((c.y + hw + 1.0 - _org.y) / _cell) + 1, _n - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var d := Vector2(_org.x + i * _cell - c.x, _org.y + j * _cell - c.y).length()
			var w := (1.0 - smoothstep(hw * 0.55, hw + 0.4, d)) * strength
			var idx := j * _n + i
			if w > _pw[idx]:
				_pw[idx] = w
				_pc[idx] = col


## How much a point is on a path or street (0..1).
func _path_w(p: Vector3) -> float:
	var i := int(round((p.x - _org.x) / _cell))
	var j := int(round((p.z - _org.y) / _cell))
	if i < 0 or j < 0 or i >= _n or j >= _n:
		return 0.0
	return _pw[j * _n + i]


## Saltmere: a main street through the old town with side streets, a quay road
## and the cobbled market square.
func _plan_streets(net: Array, col: Color) -> void:
	for ar in areas_list:
		if ar.kind == "town":
			var c: Vector3 = ar.center
			c.y = 0
			var r: float = ar.radius
			var dir := Vector3(c.x, 0, c.z - LANDING.z).normalized()
			# Carry the main street on through the town.
			var end := c + dir.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * r * 0.85
			if _land_d(end) > -5.0:
				end = c + dir * r * 0.4
			var main := _wind(_nearest_on(net, c), end, 0.15)
			net.append(main)
			paths.append(main)
			_paint_line(main, 1.7, col)
			# Side streets branching off it.
			for b in 4:
				var at_k := int(main.size() * (0.25 + 0.2 * b))
				var at: Vector3 = main[at_k]
				var fwd := (main[mini(main.size() - 1, at_k + 2)] - main[maxi(at_k - 2, 0)]).normalized()
				var side := Vector3(fwd.z, 0, -fwd.x) * (1.0 if b % 2 == 0 else -1.0)
				var to := at + side.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)) * rng.randf_range(15.0, 21.0)
				if _land_d(to) > -6.0:
					to = at + side * 9.0
				var st := _wind(at, to, 0.18)
				net.append(st)
				paths.append(st)
				_paint_line(st, 1.5, col)
		elif ar.kind == "harbour":
			# The quay: a road along the harbour's shore.
			var line := PackedVector3Array()
			var a0: float = ar.angle
			var span: float = float(ar.radius) * 1.3 / _outline_r(a0)
			for k in 25:
				var a := a0 - span + 2.0 * span * k / 24.0
				var p := _polar(a, _outline_r(a) - 4.0)
				line.append(Vector3(p.x, 0, p.y))
			net.append(line)
			paths.append(line)
			_paint_line(line, 2.0, col)
			ar.quay = line
		elif ar.kind == "square":
			_paint_disc(Vector2(ar.center.x, ar.center.z), float(ar.radius) * 0.85, Color("c9b89a"))
			_paint_disc(Vector2(ar.center.x, ar.center.z), 3.4, Color("a58b6c"))


# --- Props --------------------------------------------------------------------

## A free spot for a prop: on land, dry, off paths, not too steep.
func _spot_ok(p: Vector3, clear: float, max_slope := 0.75, coast := 1.5) -> bool:
	if _land_d(p) > -coast or _in_water(p, 0.4 + clear) or _path_w(p) > 0.2:
		return false
	if _slope(p) > max_slope:
		return false
	return _free(p, clear)


## Poisson-disc points (at least min_d apart) inside a circle.
func _poisson(c: Vector3, radius: float, min_d: float, count: int, clear := 0.0, max_slope := 0.75) -> Array:
	var pts := []
	var tries := 0
	while pts.size() < count and tries < count * 14:
		tries += 1
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * radius
		var p := Vector3(c.x + sin(a) * rr, 0, c.z + cos(a) * rr)
		if not _spot_ok(p, clear, max_slope):
			continue
		var ok := true
		for q: Vector3 in pts:
			if Vector2(q.x - p.x, q.z - p.z).length() < min_d:
				ok = false
				break
		if ok:
			pts.append(p)
	return pts


## One free spot near c (or c itself).
func _one_spot(c: Vector3, radius: float) -> Vector3:
	var pts := _poisson(c, radius, 1.0, 1)
	return pts[0] if not pts.is_empty() else Vector3(c.x, 0, c.z)


## Places props at Poisson-disc points in an area.
func _spread(ar: Dictionary, names: Array, count: int, min_d: float, smin := 0.85, smax := 1.15,
		clear := 0.0, col: Array = [], radius_f := 1.0, max_slope := 0.75) -> Array:
	var pts := _poisson(ar.center, float(ar.radius) * radius_f, min_d, count, clear, max_slope)
	for p: Vector3 in pts:
		_place(names[rng.randi() % names.size()], p, rng.randf_range(smin, smax), null, col)
		if clear > 0.0:
			keep_clear.append([p, clear * 0.8])
	return pts


## Clumps of small props (flowers, reeds, mushrooms): a few centres, members round each.
func _clumps(ar: Dictionary, names: Array, n: int, per: int, spread := 2.0, smin := 0.8, smax := 1.2) -> void:
	for c: Vector3 in _poisson(ar.center, float(ar.radius), spread * 2.5, n):
		for k in per:
			var a := rng.randf() * TAU
			var p: Vector3 = c + Vector3(sin(a), 0, cos(a)) * spread * sqrt(rng.randf())
			p.y = 0
			if _land_d(p) < -1.0 and not _in_water(p, 0.2) and _path_w(p) < 0.3:
				_place(names[rng.randi() % names.size()], p, rng.randf_range(smin, smax))


## Calls f(point, angle) at spots along the coast within an area's slice, about
## `spacing` m apart, `inset` (min, max) m inland of the coast (negative = out to sea).
func _along_coast(ar: Dictionary, spacing: float, inset: Vector2, f: Callable, span_f := 1.0) -> void:
	var a0: float = ar.angle
	var span: float = float(ar.radius) * 1.2 * span_f / _outline_r(a0)
	var a := a0 - span
	while a < a0 + span:
		var r := _outline_r(a)
		var p := _polar(a, r - rng.randf_range(inset.x, inset.y))
		f.call(Vector3(p.x, 0, p.y), a)
		a += spacing / r * rng.randf_range(0.75, 1.3)


func _dress_area(ar: Dictionary) -> void:
	var c: Vector3 = ar.center
	c.y = 0
	var r: float = ar.radius
	var kind: String = ar.kind
	var big := ["box", Vector3(2.0, 1.3, 1.8)]
	match kind:
		"landing":
			if theme == "harbour":
				for z in [18.0, 34.0, 44.0]:
					for x in [-5.6, 5.6]:
						_place("lamp_post", Vector3(x, 0, z), 1.0, PI if x > 0 else 0.0, ["cyl", 0.15, 3.9])
				_place("signpost", Vector3(3.5, 0, 16), 1.0, 0.0, ["cyl", 0.1, 2.0])
			else:
				_place("signpost", Vector3(3.2, 0, 15.5), 1.0, 0.2, ["cyl", 0.1, 2.0])
		"cliffs":
			match theme:
				"badlands":
					_along_coast(ar, 9.0, Vector2(2.0, 5.0), func(p: Vector3, _a: float) -> void:
						if _free(p, 2.0):
							if rng.randf() < 0.5:
								_place("hoodoo", p, rng.randf_range(0.85, 1.25), null, ["cyl", 1.1, 6.0])
							else:
								_mesa(p, rng.randf_range(3.5, 6.0), 4.0)
							keep_clear.append([p, 2.5]))
				"peaks":
					_along_coast(ar, 10.0, Vector2(2.0, 5.0), func(p: Vector3, _a: float) -> void:
						if _free(p, 3.0):
							var s := rng.randf_range(0.8, 1.1)
							_place("peak_snowy", p, Vector3(s, s * rng.randf_range(0.6, 0.95), s), null, ["cyl", 6.0, 13.0])
							keep_clear.append([p, 4.0]))
					_spread(ar, ["rock_snowy_a", "rock_snowy_b"], 5, 6.0, 0.6, 1.0, 2.0, big)
				_:
					# Columns along the cliff top, sea stacks below, nesting rocks behind.
					_along_coast(ar, 9.0, Vector2(1.5, 3.5), func(p: Vector3, _a: float) -> void:
						if not _free(p, 2.0):
							return
						if rng.randf() < 0.45:
							_place("cliff_column_tall", p, Vector3(1, rng.randf_range(0.7, 1.15), 1) * rng.randf_range(0.85, 1.1),
									null, ["cyl", 3.4, 14.0])
						else:
							_place("cliff_column", p, rng.randf_range(0.8, 1.1), null, ["cyl", 3.0, 9.0])
						keep_clear.append([p, 3.0]))
					_along_coast(ar, 13.0, Vector2(-12.0, -6.0), func(p: Vector3, _a: float) -> void:
						p.y = _height_at(p) - 0.3
						_place("sea_stack", p, rng.randf_range(0.7, 1.2)), 1.3)
					_spread(ar, ["nesting_rock"], 4, 7.0, 0.9, 1.1, 1.6, ["cyl", 1.4, 3.0], 0.8)
					_clumps(ar, ["sea_thrift"], 6, 8, 2.2)
					_place("clue_feather", _one_spot(c, r * 0.6), 1.0)
		"point":
			if theme in ["cliffs", "harbour"]:
				_place("lighthouse", c, 1.05, rng.randf() * TAU, ["cyl", 2.1, 11.0])
				keep_clear.append([c, 4.0])
				_spread(ar, ["rock_medium_a", "rock_medium_b"], 4, 4.0, 0.7, 1.0, 1.6, big)
				_clumps(ar, ["sea_thrift", "grass_tuft_b"], 4, 6, 1.8)
			elif theme == "reef":
				_spread(ar, ["rock_large_a", "rock_large_b"], 3, 6.0, 0.7, 1.0, 2.5)
				_spread(ar, ["palm_a", "palm_b"], 3, 5.0, 0.85, 1.1, 1.0, ["cyl", 0.4, 5.0])
			else:
				_spread(ar, ["rock_medium_a", "rock_large_a"], 4, 5.0, 0.7, 1.0, 2.0, big)
		"cove":
			var shore: Array = {"reef": ["shell_conch", "shell_scallop", "starfish", "driftwood"],
				"marsh": ["reeds_clump", "marsh_tussock", "cattails"],
				"harbour": ["rowboat", "driftwood", "lobster_pot"]}.get(theme, ["driftwood", "beach_rock", "rock_small_b"])
			_along_coast(ar, 3.5, Vector2(-5.0, -1.0), func(p: Vector3, _a: float) -> void:
				p.y = _height_at(p) - 0.05
				if p.y > -0.4 and _path_w(p) < 0.3:
					_place(shore[rng.randi() % shore.size()], p, rng.randf_range(0.7, 1.15)))
			if theme == "reef":
				_place("rowboat", c + c.normalized() * 6.0, 1.0, atan2(c.x, c.z) + 0.6)
			if theme == "cliffs":
				_spread(ar, ["beach_rock", "rock_medium_b"], 5, 4.0, 0.7, 1.1, 1.0, [], 1.1)
				_place("clue_fish_scraps", _one_spot(c, r * 0.5), 1.0)
		"rocks":
			var rocks := ["rock_medium_a", "rock_medium_b", "rock_large_a"]
			if theme == "peaks":
				rocks = ["rock_snowy_a", "rock_snowy_b"]
			elif theme == "sky":
				rocks = ["rock_medium_b", "crystal_cluster_b"]
			_spread(ar, rocks, int(r / 2.0), 4.5, 0.6, 1.1, 1.8, big, 1.0, 1.0)
			_spread(ar, ["rock_small_a", "rock_small_b", "beach_rock"], int(r), 1.5, 0.7, 1.3, 0.0, [], 1.1, 1.2)
			if theme in ["cliffs", "reef"]:
				_along_coast(ar, 7.0, Vector2(-3.0, 1.0), func(p: Vector3, _a: float) -> void:
					p.y = _height_at(p) - 0.1
					if p.y > -0.8:
						_place("tide_pool", p, rng.randf_range(0.8, 1.1)))
			if theme == "woodland":
				_clumps(ar, ["fern", "mushroom_cluster"], 4, 5, 2.0)
		"meadow":
			match theme:
				"badlands":
					_spread(ar, ["cactus_pads"], 6, 5.0, 0.8, 1.1, 1.0, ["cyl", 0.5, 1.6])
					_spread(ar, ["cactus_tall"], 3, 8.0, 0.8, 1.1, 1.0, ["cyl", 0.55, 5.0])
					_clumps(ar, ["cactus_round", "flowers_b", "dry_shrub"], 5, 8, 2.2)
				"peaks":
					_clumps(ar, ["alpine_flowers"], 7, 10, 2.4, 1.0, 1.5)
					_spread(ar, ["rock_snowy_a"], 3, 7.0, 0.5, 0.8, 1.5)
				"sky":
					_clumps(ar, ["sky_flower", "sky_puffball", "sky_bells"], 7, 9, 2.4)
					_spread(ar, ["crystal_cluster_b"], 3, 7.0, 0.7, 1.1, 1.0, ["cyl", 0.4, 2.0])
				"cliffs":
					_clumps(ar, ["sea_thrift", "flowers_a"], 7, 9, 2.4)
					_spread(ar, ["rock_medium_a", "rock_medium_b"], 3, 8.0, 0.7, 1.0, 2.0, big)
				_:
					_clumps(ar, ["flowers_a", "flowers_b"], 7, 9, 2.4)
					_spread(ar, ["bush_a", "bush_b", "bush_berry"], 4, 6.0, 0.7, 1.0)
					if theme == "woodland":
						_place("beehive", _one_spot(c, r * 0.7), 1.0, null, ["box", Vector3(0.9, 1.0, 0.9)])
		"woods":
			var trees: Array = {"woodland": ["tree_oak_big", "tree_round_a", "tree_round_b", "tree_round_c", "tree_birch"],
				"reef": ["palm_a", "palm_b"], "marsh": ["willow", "tree_round_b", "tree_birch"],
				"harbour": ["tree_round_a", "tree_round_b"], "sky": ["tree_round_c", "crystal_cluster_a"],
				"cliffs": ["tree_round_b"], "badlands": ["palm_a"]}.get(theme, ["tree_round_a"])
			if ar.name == "Birch Copse":
				trees = ["tree_birch", "tree_birch", "tree_round_c"]
			var gap := 6.0 if theme == "reef" else 4.8
			for p: Vector3 in _poisson(c, r, gap, int(r * r / 14.0), 1.0, 0.7):
				if theme == "peaks":
					_pine(p, rng.randf() < 0.3)
				else:
					var t: String = trees[rng.randi() % trees.size()]
					var s := rng.randf_range(0.8, 1.2) * (0.85 if t == "tree_oak_big" else 1.0)
					_place(t, p, s, null, ["cyl", 0.9 if t == "tree_oak_big" else 0.45, 4.0])
				keep_clear.append([p, 0.8])
			if theme in ["woodland", "marsh", "harbour"]:
				_spread(ar, ["log", "stump"], 4, 6.0, 0.8, 1.1, 1.6, ["box", Vector3(1.4, 0.8, 1.4)])
				_clumps(ar, ["fern", "mushroom_red", "mushroom_cluster", "bush_a"], 6, 6, 2.0)
				_place("clue_leaf_pile", _one_spot(c, r * 0.5), 1.0)
			if theme == "reef":
				_clumps(ar, ["bush_b", "bush_a", "grass_tuft_b"], 5, 5, 2.0, 0.6, 0.9)
		"pond", "marsh":
			for pl in pools:
				var pc: Vector3 = pl.center
				if Vector2(pc.x - c.x, pc.z - c.z).length() > r * 1.1:
					continue
				var pr: float = pl.r
				var level: float = pl.level
				if theme in ["marsh", "woodland", "sky", "harbour", "cliffs"]:
					for k in int(pr / 2.0) + 1:
						var a := rng.randf() * TAU
						var lp := pc + Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.2, 0.65) * pr
						lp.y = level + 0.06
						_place("lily_pads" if k == 0 else "lily_pads_small", lp, rng.randf_range(0.8, 1.2))
				# Reeds (or ice, palms, crystals) round the rim.
				var rim: Array = {"peaks": ["ice_chunk", "rock_snowy_a"], "badlands": ["palm_a", "palm_b", "bush_b"],
					"reef": ["palm_b", "bush_b"], "sky": ["sky_bells", "crystal_cluster_b"]}.get(theme, ["reeds_clump", "cattails", "reed_bed"])
				var n := int(pr * 1.4)
				for k in n:
					var a := TAU * k / n + rng.randf_range(-0.3, 0.3)
					var rp := pc + Vector3(sin(a), 0, cos(a)) * pr * rng.randf_range(0.9, 1.25)
					rp.y = 0
					if rng.randf() < 0.65 and _path_w(rp) < 0.3 and _free(rp, 0.0):
						var nm: String = rim[rng.randi() % rim.size()]
						var col: Array = ["cyl", 0.4, 5.0] if nm.begins_with("palm") else []
						_place(nm, rp, rng.randf_range(0.7, 1.15), null, col)
			if kind == "marsh":
				_clumps(ar, ["reeds_clump", "cattails", "marsh_tussock"], 9, 8, 2.4)
				_spread(ar, ["willow"], 2, 12.0, 0.8, 1.0, 2.5, ["cyl", 0.6, 3.0])
				_boardwalk(ar)
		"hollow":
			if theme == "badlands":
				_spread(ar, ["bones", "dry_shrub", "tumbleweed"], 8, 3.0)
				_spread(ar, ["rock_medium_a"], 3, 6.0, 0.7, 1.0, 1.8, big)
			else:
				_clumps(ar, ["fern", "fern", "mushroom_cluster", "mushroom_red"], 7, 7, 2.2)
				_spread(ar, ["log", "stump"], 3, 6.0, 0.8, 1.1, 1.6, ["box", Vector3(1.4, 0.8, 1.4)])
				_spread(ar, ["rock_medium_b"], 2, 6.0, 0.6, 0.9, 1.6, big)
		"hill":
			_spread(ar, ["tree_round_a", "tree_round_b"], 3, 7.0, 0.85, 1.1, 1.0, ["cyl", 0.45, 4.0], 0.8)
			_clumps(ar, ["flowers_a", "flowers_b"], 4, 7, 2.0)
		"crag":
			if theme == "sky":
				_place("crystal_cluster_a", c, 1.6, null, ["cyl", 0.9, 5.0])
				_spread(ar, ["crystal_cluster_a", "crystal_cluster_b"], 6, 3.5, 0.8, 1.3, 1.0, ["cyl", 0.6, 3.0], 0.6)
			else:
				# Snowy peaks round the summit, rocks between them.
				for p: Vector3 in _poisson(c, r * 1.1, 7.5, 7, 3.0, 1.2):
					if Vector2(p.x - c.x, p.z - c.z).length() < r * 0.35:
						continue
					var s := rng.randf_range(0.8, 1.15)
					_place("peak_snowy", p, Vector3(s, s * rng.randf_range(0.6, 1.1), s), null, ["cyl", 6.0, 13.0])
					keep_clear.append([p, 4.5])
				_spread(ar, ["rock_snowy_a", "rock_snowy_b"], 6, 5.0, 0.6, 1.0, 1.8, big, 1.0, 1.2)
		"plateau":
			for p: Vector3 in _poisson(c, r * 1.2, 9.0, 6, 3.0, 1.2):
				_mesa(p, rng.randf_range(4.0, 8.0), rng.randf_range(4.0, 6.0))
				keep_clear.append([p, 4.0])
			_spread(ar, ["cactus_tall"], 3, 8.0, 0.8, 1.1, 1.0, ["cyl", 0.55, 5.0])
			var ap := _poisson(c, r * 0.6, 1.0, 1, 4.0)
			if not ap.is_empty():
				_place("rock_arch", ap[0], 1.05, rng.randf() * TAU, ["arch"])
		"dunes":
			if theme == "badlands":
				_spread(ar, ["dry_shrub", "tumbleweed", "bones"], 10, 3.0)
			else:
				_spread(ar, ["grass_tuft_b", "shell_conch", "bush_b"], 14, 2.0, 0.7, 1.1)
		"snowfield":
			_spread(ar, ["snow_mound"], 6, 5.0, 0.6, 1.0)
			_spread(ar, ["ice_chunk", "ice_shard"], 4, 6.0, 0.6, 0.9, 1.8, ["box", Vector3(2.0, 1.8, 1.5)])
			_spread(ar, ["pine_snow_small"], 3, 7.0, 0.8, 1.1, 1.0, ["cyl", 0.3, 2.5])
		"reef":
			_along_coast(ar, 4.0, Vector2(-11.0, -5.0), func(p: Vector3, _a: float) -> void:
				p.y = _height_at(p) - 0.1
				if p.y > -3.0:
					_place(["coral_brain", "coral_branch", "coral_tubes", "coral_fan"][rng.randi() % 4], p, rng.randf_range(1.0, 1.6)), 1.3)
			_spread(ar, ["shell_conch", "shell_scallop", "starfish"], 10, 2.0, 0.9, 1.4)
		"garden":
			if theme == "sky":
				_clumps(ar, ["sky_bells", "sky_flower", "sky_puffball"], 6, 9, 2.2)
				_spread(ar, ["crystal_cluster_b", "bush_a"], 4, 5.0, 0.7, 1.0, 1.0, ["cyl", 0.4, 2.0])
			else:
				_allotments(ar)
		"square":
			_place("water_basin", c, 1.3, 0.0, ["cyl", 1.6, 0.8])
			keep_clear.append([c, 3.0])
			for k in 3:
				var a := rng.randf_range(-1.0, 1.0) + k * TAU / 3.0
				var lp := c + Vector3(sin(a), 0, cos(a)) * rng.randf_range(5.5, 7.0)
				if _free(lp, 0.5):
					_place("lamp_post", lp, 1.0, a + PI, ["cyl", 0.15, 3.9])
			for k in 2:
				var a := rng.randf_range(-2.4, 2.4) + PI
				var m := c + Vector3(sin(a), 0, cos(a)) * rng.randf_range(6.0, 8.0)
				if _free(m, 2.0) and _path_w(m) < 0.95:
					_place("supply_crates", m, 1.0, atan2(m.x - c.x, m.z - c.z), ["box", Vector3(2.4, 1.2, 1.0)])
					_place("barrel", m + Vector3(1.6, 0, 0.8), 1.0, null, ["cyl", 0.42, 1.0])
					keep_clear.append([m, 2.0])
		"town":
			_town(ar)
		"harbour":
			_quay(ar)


## Houses along the streets in the town area (doors facing the street).
func _town(ar: Dictionary) -> void:
	var c: Vector3 = ar.center
	var r: float = ar.radius
	for line: PackedVector3Array in paths:
		var k := 3
		var lamp_side := 1.0
		while k < line.size() - 2:
			var q := line[k]
			if Vector2(q.x - c.x, q.z - c.z).length() > r * 1.15:
				k += 2
				continue
			var fwd := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			var side := Vector3(fwd.z, 0, -fwd.x)
			for s in [-1.0, 1.0]:
				if rng.randf() < 0.12:
					continue
				var hp: Vector3 = q + side * s * rng.randf_range(5.5, 6.2)
				_house(hp, q - hp)
			if rng.randf() < 0.45:
				var lp := q + side * lamp_side * 2.4
				if _free(lp, 0.3):
					_place("lamp_post", lp, 1.0, atan2(fwd.x, fwd.z), ["cyl", 0.15, 3.9])
				lamp_side = -lamp_side
			k += rng.randi_range(7, 8)
	# More houses wherever there is room near a street, facing it.
	for k in 400:
		var a := rng.randf() * TAU
		var hp := c + Vector3(sin(a), 0, cos(a)) * sqrt(rng.randf()) * r * 1.15
		var q := _nearest_on(paths, hp)
		var d := Vector2(q.x - hp.x, q.z - hp.z).length()
		if d > 5.2 and d < 9.0:
			_house(hp, q - hp)
	# Gardens and clutter between the houses.
	_clumps(ar, ["flowers_a", "flowers_b", "bush_a"], 6, 5, 1.6)
	_spread(ar, ["barrel_group", "crate", "barrel"], 6, 4.0, 0.85, 1.05, 0.8, ["box", Vector3(0.9, 0.9, 0.9)])
	_spread(ar, ["tree_round_a", "tree_round_b"], 3, 9.0, 0.8, 1.0, 1.0, ["cyl", 0.45, 4.0])


## One house at hp, door towards `to_street`. Skipped (false) when it doesn't fit.
func _house(hp: Vector3, to_street: Vector3) -> bool:
	hp.y = 0
	if _land_d(hp) > -5.0 or _in_water(hp, 3.5):
		return false
	var yaw := atan2(-to_street.x, -to_street.z) + rng.randf_range(-0.08, 0.08)
	var corners := []
	for o in [Vector3(2.7, 0, 2.7), Vector3(-2.7, 0, 2.7), Vector3(2.7, 0, -2.7), Vector3(-2.7, 0, -2.7)]:
		corners.append(Basis(Vector3.UP, yaw) * o)
	for o: Vector3 in corners + [Vector3.ZERO]:
		var q: Vector3 = hp + o
		if _path_w(q) > 0.25 or _land_d(q) > -2.0:
			return false
	for h: Vector3 in _houses:
		if Vector2(h.x - hp.x, h.z - hp.z).length() < 6.6:
			return false
	if not _free(hp, 3.2):
		return false
	var low := INF
	for o: Vector3 in corners:
		low = minf(low, _height_at(hp + o))
	if _height_at(hp) - low > 1.6:
		return false
	var i := _houses.size()
	var house: String = ["house_a", "house_b", "house_c"][(i + rng.randi() % 2) % 3]
	var hs := rng.randf_range(0.9, 1.05)
	var pos := Vector3(hp.x, low - 0.05, hp.z)
	# Round 6: the walls' box now reaches the ridge (it stopped 0.5-0.8 m
	# short), and the eaves, wider than the walls, get a camera-only box, so the
	# third-person camera can't sit inside the roof.
	var roof: Vector2 = HOUSE_ROOF[house]
	_place(house, pos, hs, yaw, ["box", Vector3(5.4, roof.y, 5.4)])
	var turn := Basis(Vector3.UP, yaw)
	CameraKeepOut.add_box(self, Transform3D(turn, pos + turn * (Vector3(0.0, (roof.x + roof.y) * 0.5, -0.25) * hs)),
		Vector3(6.0, roof.y - roof.x, 6.4) * hs)
	keep_clear.append([hp, 3.4])
	_houses.append(hp)
	if i % 2 == 0:
		_chimneys.append(pos + Basis(Vector3.UP, yaw) * (CHIMNEY[house] * hs))
	return true


## Saltmere's quay: houses facing the water, a jetty, boats and fishing gear.
func _quay(ar: Dictionary) -> void:
	var line: PackedVector3Array = ar.get("quay", PackedVector3Array())
	if line.is_empty():
		return
	for k in range(1, line.size() - 1, 3):
		var q := line[k]
		var inward := -Vector3(q.x, 0, q.z).normalized()
		_house(q + inward * 6.0, -inward * 6.0)
	for k in range(0, line.size(), 2):
		var q := line[k]
		var out := Vector3(q.x, 0, q.z).normalized()
		var p := q + out * 2.4
		if not _free(p, 0.0):
			continue
		match rng.randi() % 5:
			0: _place("lamp_post", p, 1.0, atan2(out.x, out.z), ["cyl", 0.15, 3.9])
			1: _place("barrel_group", p, 0.8, null, ["box", Vector3(0.9, 0.9, 0.9)])
			2: _place("lobster_pot", p, 1.0)
			3: _place("fishing_net", q - out * 2.6, 1.0, atan2(out.x, out.z), ["box", Vector3(2.8, 2.2, 0.4)])
			_: _place("mooring_post", p + out * 0.6, 1.0)
	_jetty(float(ar.angle))
	_along_coast(ar, 9.0, Vector2(-6.0, -3.0), func(p: Vector3, a: float) -> void:
		if absf(wrapf(a - float(ar.angle), -PI, PI)) > 0.06:
			p.y = 0.05
			_place("rowboat", p, 1.0, a + rng.randf_range(-0.4, 0.4)))
	var mid := line[line.size() / 2]
	_place("supply_crates", mid - Vector3(mid.x, 0, mid.z).normalized() * 3.0, 1.0, float(ar.angle), ["box", Vector3(2.4, 1.2, 1.0)])


## Fenced vegetable plots (Saltmere's allotments).
func _allotments(ar: Dictionary) -> void:
	var c: Vector3 = ar.center
	c.y = 0
	var yaw := rng.randf() * TAU
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(fwd.z, 0, -fwd.x)
	for row in 2:
		for col in 3:
			var p := c + side * (col - 1) * 4.2 + fwd * (row - 0.5) * 4.6
			if not _spot_ok(p, 0.0, 0.5):
				continue
			for k in 4:
				_place(["bush_berry", "flowers_b", "grass_tuft_a", "flowers_a"][k], p + side * (k - 1.5) * 0.8, rng.randf_range(0.6, 0.9))
	for k in 6:
		var p := c + side * (k - 2.5) * 2.6 - fwd * 6.0
		if _spot_ok(p, 0.0, 0.6):
			_place("fence_section", p, 1.0, yaw + PI / 2, [])
	var bp := c + fwd * 6.0 + side * 5.0
	if _spot_ok(bp, 0.6):
		_place("beehive", bp, 1.0, null, ["box", Vector3(0.9, 1.0, 0.9)])


## A boardwalk into the reedbeds, along the end of the path that leads there.
func _boardwalk(ar: Dictionary) -> void:
	for line: PackedVector3Array in paths:
		var last := line[line.size() - 1]
		if Vector2(last.x - ar.center.x, last.z - ar.center.z).length() > 1.0:
			continue
		var k := line.size() - 1
		var n := 0
		while k > 2 and n < 7:
			var q := line[k]
			var fwd := line[k] - line[k - 2]
			q.y = _height_at(q) + 0.2
			_place("boardwalk", q, 1.0, atan2(fwd.x, fwd.z) + PI / 2, [])
			k -= 3
			n += 1


## Shore props round the whole coast, by what kind of coast it is.
func _coast_dress() -> void:
	if _sky:
		return
	var a := 0.0
	while a < TAU:
		var aw := wrapf(a, -PI, PI)
		var r := _outline_r(a)
		var c := _cliff_at(a)
		a += 6.0 / r * rng.randf_range(0.6, 1.6)
		if absf(aw) < 0.32:
			continue
		var p2 := _polar(aw, r + (rng.randf_range(0.5, 3.0) if c > 0.5 else rng.randf_range(1.5, 7.5)))
		var p := Vector3(p2.x, 0, p2.y)
		var h := _height_at(p)
		if h < -0.5:
			continue
		p.y = h - 0.05
		if c > 0.5:
			_place(["beach_rock", "rock_small_b", "rock_medium_b"][rng.randi() % 3], p, rng.randf_range(0.6, 1.2))
			continue
		match theme:
			"reef":
				_place(["shell_scallop", "starfish", "shell_conch", "driftwood"][rng.randi() % 4], p, rng.randf_range(1.0, 1.5))
				var cp2 := _polar(aw, r + rng.randf_range(7.0, 10.0))
				var cp := Vector3(cp2.x, 0, cp2.y)
				cp.y = _height_at(cp) - 0.1
				if rng.randf() < 0.5:
					_place(["coral_brain", "coral_branch", "coral_tubes", "coral_fan"][rng.randi() % 4], cp, rng.randf_range(1.0, 1.5))
			"marsh":
				_place(["reeds_clump", "marsh_tussock", "cattails"][rng.randi() % 3], p, rng.randf_range(0.8, 1.2))
			"peaks":
				_place(["rock_snowy_a", "ice_chunk", "rock_small_b"][rng.randi() % 3], p, rng.randf_range(0.5, 1.0))
			"harbour":
				_place(["driftwood", "lobster_pot", "rock_small_b"][rng.randi() % 3], p, rng.randf_range(0.8, 1.1))
			_:
				_place(["driftwood", "beach_rock", "rock_small_b"][rng.randi() % 3], p, rng.randf_range(0.6, 1.0))


## Loose groves of trees and bushes over the island (more in woods).
func _groves() -> void:
	var gv: Array = GROVES.get(theme, GROVES.harbour)
	var names: Array = gv[0]
	var n := int(PI * pow(_avg_r(), 2.0) / float(gv[1]))
	var ext := _avg_r()
	var centres := []
	var tries := 0
	while centres.size() < n and tries < n * 10:
		tries += 1
		var c := Vector3(rng.randf_range(-ext, ext), 0, rng.randf_range(-ext, ext))
		if _land_d(c) > -6.0 or Vector2(c.x - LANDING.x, c.z - LANDING.z).length() < 18.0:
			continue
		var ar: Variant = _area_at(c)
		if rng.randf() > float(GROVE_IN.get(ar.kind if ar != null else "_", 0.0)):
			continue
		var ok := true
		for q: Vector3 in centres:
			if q.distance_to(c) < float(gv[3]) * 2.2:
				ok = false
				break
		if not ok:
			continue
		centres.append(c)
		var count := rng.randi_range(gv[2][0], gv[2][1])
		for k in count:
			var a := rng.randf() * TAU
			var p := c + Vector3(sin(a), 0, cos(a)) * float(gv[3]) * sqrt(rng.randf())
			if not _spot_ok(p, 1.0, 0.7):
				continue
			var t: String = names[rng.randi() % names.size()]
			if t == "pine":
				_pine(p, rng.randf() < 0.35)
			elif t.begins_with("tree") or t.begins_with("palm") or t == "willow" or t == "cactus_tall":
				var big := t == "tree_oak_big"
				_place(t, p, rng.randf_range(0.8, 1.15) * (0.85 if big else 1.0), null,
						["cyl", 0.9 if big else (0.6 if t == "willow" else 0.45), 4.0])
			else:
				_place(t, p, rng.randf_range(0.7, 1.1))
			keep_clear.append([p, 0.9])


## Ground cover over the whole island: grass, flowers and stones by area kind.
func _fill() -> void:
	var flora: Array = FLORA.get(theme, FLORA.cliffs)
	var count := int(PI * pow(_avg_r(), 2.0) / 11.0)
	var ext := _n * _cell * 0.5
	for k in count:
		var p := Vector3(rng.randf_range(-ext, ext), 0, rng.randf_range(-ext, ext))
		if _land_d(p) > -0.8 or _in_water(p, 0.2) or _path_w(p) > 0.25 or not _free(p, 0.0):
			continue
		var ar: Variant = _area_at(p)
		var cover: Array = COVER.get(ar.kind if ar != null else "_", COVER["_"])
		var extra: Array = cover[3]
		var total: float = float(cover[0]) + float(cover[1]) + float(cover[2]) + (0.6 if not extra.is_empty() else 0.0)
		if total <= 0.0 or rng.randf() > minf(total, 1.0):
			continue
		var pick := rng.randf() * total
		var names: Array = extra
		if pick < float(cover[0]):
			names = flora[0]
		elif pick < float(cover[0]) + float(cover[1]):
			names = flora[1]
		elif pick < float(cover[0]) + float(cover[1]) + float(cover[2]):
			names = flora[2]
		if snowy and _height_at(p) > TOP + 8.0 and rng.randf() < 0.7:
			continue
		_place(names[rng.randi() % names.size()], p, rng.randf_range(0.8, 1.3))


## Floating island underside: hanging rocks, drifting rocks and clouds.
func _sky_under() -> void:
	for k in 16:
		var a := TAU * k / 16.0 + rng.randf_range(-0.15, 0.15)
		var f := rng.randf_range(0.3, 0.85)
		var y := 0.0
		for j in SKY_UNDER.size() - 1:
			if f <= SKY_UNDER[j][0] and f >= SKY_UNDER[j + 1][0]:
				y = lerpf(SKY_UNDER[j + 1][2], SKY_UNDER[j][2], (f - SKY_UNDER[j + 1][0]) / (SKY_UNDER[j][0] - SKY_UNDER[j + 1][0]))
		var s := rng.randf_range(2.0, 3.5)
		var hp := Vector3(sin(a), 0, cos(a)) * _outline_r(a) * f * 0.92
		hp.y = y - 3.4 * s + 2.5
		_place("floating_rock", hp, Vector3(s, s * rng.randf_range(1.0, 1.6), s), null, [], Color("8d82a8"))
	for k in 14:
		var a := deg_to_rad(40.0 + k * 21.0) + rng.randf_range(-0.1, 0.1)
		var fp := Vector3(sin(a), 0, cos(a)) * (_outline_r(a) + rng.randf_range(10, 30))
		fp.y = rng.randf_range(-12.0, 10.0)
		_place("floating_rock", fp, rng.randf_range(0.6, 1.6))
	for k in 10:
		var a := TAU * k / 10.0 + rng.randf_range(-0.2, 0.2)
		var cp := Vector3(sin(a), 0, cos(a)) * _outline_r(a) * rng.randf_range(0.35, 0.75)
		cp.y = rng.randf_range(-24.0, -10.0)
		_place("cloud_lump_large", cp, rng.randf_range(1.2, 1.9))


## A jetty running out to sea from the shore at `angle`, with boats and posts.
func _jetty(angle: float) -> void:
	var dir := Vector3(sin(angle), 0, cos(angle))
	var start := _outline_r(angle) - 1.0
	for k in 7:
		var p := dir * (start + k * 4.0)
		p.y = 1.3
		_place("jetty_section", p, 1.0, angle, [])
		_collider(p, angle, Vector3.ONE, ["box", Vector3(2.4, 0.2, 4.0)])
	var side := Vector3(dir.z, 0, -dir.x)
	for k: int in [2, 5]:
		var bp := dir * (start + k * 4.0) + side * 2.8
		bp.y = 0.05
		_place("rowboat", bp, 1.0, angle + rng.randf_range(-0.2, 0.2))
	_place("mooring_post", dir * (start + 26.5) + Vector3(0, 1.5, 0) + side * 1.0, 1.0)
	_place("lamp_post", dir * (start + 26.0) + Vector3(0, 1.5, 0) - side * 1.0, 1.0, angle)
	_place("barrel_group", dir * (start + 2.0) + Vector3(0, 1.5, 0) + side * 0.6, 0.7)
