extends Node3D
## An island built from IslandsDB data: land, a guide, a daily supply pile,
## a habitat per species with its clues, and the ship's anchor.
##
## Up to MAX_WILD injured creatures wait on the island at a time, among the
## island's healthy wildlife (scripts/world/wildlife.gd). New ones turn up
## when Pelicarn arrives and every morning at 07:00; which species is luck.

const Clue := preload("res://scenes/world/clue_spot.tscn")
const Guide := preload("res://scenes/npc/npc.tscn")
const GuideScript := preload("res://scripts/npc/island_guide.gd")
const Supplies := preload("res://scenes/world/gather_spot.tscn")
const Terrain := preload("res://scripts/world/island_terrain.gd")
const AnchorScript := preload("res://scripts/world/anchor.gd")

const MAX_WILD := 2
const HABITAT_RADIUS := 25.0

@export var island_id: String = "gullrock"

var data: Dictionary
## species id -> {center: Vector3, spots: [Vector3 local]}
var habitats: Dictionary = {}


func _ready() -> void:
	data = IslandsDB.ISLANDS[island_id]
	position = data.position
	_plan_habitats()
	var terrain := Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build_theme(data.theme, habitats.values())
	_habitats_from_areas(terrain)
	_add_guide()
	_add_supplies()
	for id in habitats:
		_add_clues(id)
	_add_anchor()
	load("res://scripts/world/tide_pool.gd").attach(self, terrain, island_id)  # the changing cove (content plan, feature 5)
	load("res://scripts/world/island_landmarks.gd").attach(self, terrain, island_id)  # one landmark + flowers per generated island (v1 art push)
	GameClock.hour_changed.connect(func(h: int) -> void:
		if h == 7:
			top_up())
	await get_tree().process_frame
	var ship := get_tree().get_first_node_in_group("ship")
	if ship:
		ship.voyage_finished.connect(func(anchor: Node3D) -> void:
			if anchor.island_id == island_id:
				top_up())


func _plan_habitats() -> void:
	var ids: Array = data.species
	for i in ids.size():
		# Spread around the island, leaving the landing (+z) clear.
		var t := (i + 0.5) / ids.size()
		var angle := deg_to_rad(50.0 + t * 260.0)
		var center := Vector3(sin(angle), 0, cos(angle)) * HABITAT_RADIUS
		var side := Vector3(cos(angle), 0, -sin(angle))
		habitats[ids[i]] = {
			"center": center,
			"spots": [center + side * 3.0 + Vector3.UP * 1.5, center - side * 3.0 + Vector3.UP * 1.5],
		}


## Moves each species' habitat into its zone's named terrain area
## (IslandsDB.ZONES "area"), on walkable ground; the ring plan above is only
## the fallback for islands or zones without one. Seeded per island, so
## habitats stay put between sessions.
func _habitats_from_areas(terrain: Node) -> void:
	var areas: Dictionary = Terrain.areas(self)
	if areas.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("habitats_" + island_id)
	for id in habitats:
		var area := str(IslandsDB.zone_of(island_id, id).get("area", ""))
		if not areas.has(area):
			continue
		var centre: Vector3 = terrain.random_point(area, rng)
		var clue_spots: Array = []
		for i in 6:
			clue_spots.append(terrain.random_point(area, rng))
		habitats[id] = {"center": centre, "area": area,
			"spots": [terrain.random_point(area, rng), terrain.random_point(area, rng)], "clue_spots": clue_spots}


func _add_guide() -> void:
	var g: Node = Guide.instantiate()
	g.set_script(GuideScript)
	g.name = "Guide"
	g.island_id = island_id
	g.npc_id = island_id + "_guide"
	g.display_name = data.guide.name
	g.coat_color = Color(data.guide.coat)
	g.hat_color = Color(data.guide.hat)
	g.position = Vector3(-4, 1.5, 26)
	g.rotation.y = PI
	add_child(g)


func _add_supplies() -> void:
	var pile: Node = Supplies.instantiate()
	pile.name = "Stores"
	pile.spot_id = island_id + "_stores"
	pile.title = data.supplies
	pile.label = "Collect " + String(data.supplies).to_lower()
	pile.amount = 2
	pile.position = Vector3(5, 1.5, 26)
	add_child(pile)


func _add_clues(id: String) -> void:
	var center: Vector3 = habitats[id].center
	var out := center.normalized()
	var side := Vector3(out.z, 0, -out.x)
	var offsets := {"food": side * 6.0, "shelter": out * 7.0, "bath": -side * 6.0, "water": -side * 6.0, "bedtime": -out * 5.0}
	var clue_spots: Array = habitats[id].get("clue_spots", [])
	var n := 0
	for need_id in SpeciesDB.need_ids(id):
		var need := SpeciesDB.need(id, need_id)
		if need.get("known_at_start", false):
			continue
		var clue: Node3D = Clue.instantiate()
		clue.name = id + "_" + need_id
		clue.species_id = id
		clue.need_id = need_id
		if n < clue_spots.size():
			# Somewhere in the species' own area, on the ground.
			clue.position = clue_spots[n]
		else:
			clue.position = center + offsets.get(need_id, side * 4.0) + Vector3.UP * 1.5
		n += 1
		if need_id == "bedtime":
			var hours := clue_hours(need)
			clue.active_from = hours.x
			clue.active_to = hours.y
		add_child(clue)


## When a bedtime clue can be seen: around the hour its text mentions, or
## else by the species' bedtime setting.
static func clue_hours(need: Dictionary) -> Vector2:
	var re := RegEx.new()
	re.compile("(\\d\\d):00")
	var m := re.search(String(need.get("clue", "")))
	if m:
		var h := float(m.get_string(1))
		return Vector2(fposmod(h - 1.0, 24.0), fposmod(h + 2.0, 24.0))
	match String(need.get("value", "")):
		"day": return Vector2(20, 2)
		"late_dark": return Vector2(22, 3)
		"early_nights": return Vector2(15, 18)
		"early_dawn": return Vector2(4, 8)
		"shade_at_noon": return Vector2(18, 21)
	return Vector2(17, 20)


func _add_anchor() -> void:
	var a := Marker3D.new()
	a.set_script(AnchorScript)
	a.name = "Anchor"
	a.island_id = island_id
	a.island_name = data.name
	a.sea_id = data.sea
	a.description = data.description
	a.position = Vector3(0, 0, 80)
	add_child(a)


## Wild creatures from this island that are still waiting to be rescued.
func wild_here() -> Array:
	var out := []
	for c in get_tree().get_nodes_in_group("creature"):
		if c.species_id in habitats and c.state == Creature.State.WILD and c.carrier == null \
				and not c.registered and c.global_position.distance_to(global_position) < 120.0:
			out.append(c)
	return out


func _species_present(id: String) -> bool:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.species_id == id:
			return true
	return false


## Makes sure a couple of injured creatures are waiting somewhere among the
## island's wildlife. Which species is luck, weighted by rarity (common ones
## get hurt more often), not "new ones first": you find out by looking.
const HURT_WEIGHT := {"common": 4.0, "uncommon": 2.5, "rare": 1.2, "legendary": 0.5}


func top_up() -> void:
	# Co-op: only the host spawns creatures; clients are sent them.
	if not multiplayer.is_server() or not Progress.can_enter_sea(data.sea):
		return
	var waiting := wild_here().size()
	var options := []
	for id in habitats:
		# Legends are found through their island's signs (scripts/world/restoration.gd).
		if not _species_present(id) and not RestoreDB.is_legend(id):
			options.append(id)
	while waiting < MAX_WILD and not options.is_empty():
		var total := 0.0
		for id in options:
			total += float(HURT_WEIGHT.get(SpeciesDB.get_species(id).get("rarity", "common"), 1.0))
		var roll := randf() * total
		var pick: String = options[-1]
		for id in options:
			roll -= float(HURT_WEIGHT.get(SpeciesDB.get_species(id).get("rarity", "common"), 1.0))
			if roll <= 0.0:
				pick = id
				break
		options.erase(pick)
		if spawn(pick) != null:
			waiting += 1


func spawn(id: String) -> Node3D:
	var scene_path: String = SpeciesDB.get_species(id).get("scene", "")
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var c: Node3D = load(scene_path).instantiate()
	get_parent().add_child(c)
	var spot: Vector3 = to_global(habitats[id].spots.pick_random())
	# Among its own kind, in its zone (see IslandsDB.ZONES), when there's ground.
	var zone := IslandsDB.zone_of(island_id, id)
	var wildlife := get_node_or_null("/root/Wildlife")
	var terrain := Terrain.terrain_of(self)
	if terrain and Terrain.areas(self).has(str(zone.get("area", ""))):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		spot = terrain.to_global(terrain.random_point(str(zone.area), rng))
	elif not zone.is_empty() and wildlife:
		var swims: bool = CreatureFamilies.params(id).get("style", "") == "swim"
		var at: Vector2 = zone.at
		var g: Variant = wildlife.ground_near(global_position + Vector3(at.x, 0, at.y), float(zone.r), global_position.y, swims)
		if g != null:
			spot = g
	c.global_position = spot
	c.rotation.y = randf() * TAU
	c.found_position = spot
	return c
