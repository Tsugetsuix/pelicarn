extends Node3D
## A continuous landing with three search areas. Clue coordinates are local
## to the island, so save files can keep using world-space rescue positions.
const Spawner := preload("res://scripts/world/creature_spawner.gd")
const Clue := preload("res://scenes/world/clue_spot.tscn")
const Guide := preload("res://scenes/npc/npc.tscn")
const Supplies := preload("res://scenes/world/gather_spot.tscn")
const Terrain := preload("res://scripts/world/expedition_terrain.gd")

@export_enum("redrock", "frostbell") var island_id := "redrock"
var spawners: Array[Node3D] = []


func _ready() -> void:
	var alpine := island_id == "frostbell"
	var terrain := Terrain.new()
	add_child(terrain)
	terrain.build(alpine)
	_add_landmarks(alpine)
	# Island landmarks (arch, banks, lichen boulders, bell rock): looks only.
	load("res://scripts/world/hand_island_landmarks.gd").attach(self, island_id)
	if alpine:
		_habitat("marmot", -1, 16, 20)
		_habitat("chough", 0, 18, 21)
		_habitat("cragling", 1, 16, 20)
	else:
		_habitat("fennec", -1, 19, 5)
		_habitat("desert_tortoise", 0, 16, 20)
		_habitat("burrowing_owl", 1, 11, 16)
	await get_tree().process_frame
	get_tree().get_first_node_in_group("ship").voyage_finished.connect(_on_arrival)


func _on_arrival(anchor: Node3D) -> void:
	if anchor.island_id == island_id:
		for spawner in spawners:
			if not Archive.is_registered(spawner.species_id):
				spawner.spawn_if_missing()


func _add_landmarks(alpine: bool) -> void:
	var guide := Guide.instantiate()
	guide.name = "Guide"
	guide.position = Vector3(-4, 1.5, 24)
	guide.rotation.y = PI
	guide.display_name = "Orin, ridge keeper" if alpine else "Pia, spring keeper"
	guide.coat_color = Color("ac3547") if alpine else Color("246776")
	guide.hat_color = Color("f4b740")
	if alpine:
		guide.lines.assign(["Marmots whistle to warn each other in the meadow on your left. The black feathers by the pool belong to the choughs.",
			"That kettle sound on the right? My grandfather called it the mountain boiling. Then he found grey fluff on the orange rocks.",
			"Listen again around four, when the rocks cool. The choughs stay out until dusk."])
	else:
		guide.lines.assign(["Try the cactus flats on the left for fox tracks. The foxes wait until seven in the evening to come out.",
			"The tortoises head back from the spring at four. Look for little bites taken out of the flowers.",
			"See the arch on the right? At noon the owls disappear into the ground there."])
	add_child(guide)
	var pile := Supplies.instantiate()
	pile.name = "Stores"
	pile.spot_id = island_id + "_stores"
	pile.position = Vector3(5, 1.5, 24)
	pile.title = "Pine offcuts" if alpine else "Sun-dried timber"
	pile.label = "Collect " + pile.title.to_lower()
	pile.amount = 2
	add_child(pile)


func _habitat(id: String, side: int, start: int, end: int) -> void:
	var spawner := Spawner.new()
	spawner.name = id
	spawner.species_id = id
	spawner.sea_id = "sunspill" if island_id == "redrock" else "frostcrown"
	spawner.creature_scene = load(SpeciesDB.get_species(id).scene)
	var spots := [Vector2(-9, -11), Vector2(6, -18)]
	if side != 0:
		spots = [Vector2(30 * side, 8), Vector2(26 * side, -11)]
	for index in spots.size():
		var marker := Marker3D.new()
		marker.name = "Spot%d" % (index + 1)
		marker.position = Vector3(spots[index].x, 1.5, spots[index].y)
		spawner.add_child(marker)
	add_child(spawner)
	spawners.append(spawner)
	var x := 19 * side
	var sites := {
		"food": Vector2(x - 5, -17), "shelter": Vector2(x, -22),
		"water": Vector2(x + 6, 0), "bath": Vector2(x + 6, 0),
		"bedtime": Vector2(x - 5, -7),
	}
	for need_id in SpeciesDB.need_ids(id):
		if SpeciesDB.need(id, need_id).known_at_start:
			continue
		var clue := Clue.instantiate()
		clue.name = id + "_" + need_id
		clue.species_id = id
		clue.need_id = need_id
		clue.position = Vector3(sites[need_id].x, 1.5, sites[need_id].y)
		if need_id == "bedtime":
			clue.active_from = start
			clue.active_to = end
		add_child(clue)
