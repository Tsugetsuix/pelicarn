extends Node3D
## Two optional, repeatable observations per rescue. Positions are local to
## the island spawner. Spot names match its existing rescue markers.

const START := {
	"fennec": Vector3(-9, 1.56, 31),
	"desert_tortoise": Vector3(0, 1.56, 31),
	"burrowing_owl": Vector3(9, 1.56, 31),
	"marmot": Vector3(-9, 1.56, 31),
	"chough": Vector3(0, 1.56, 31),
	"cragling": Vector3(9, 1.56, 31),
	"brown_pelican": Vector3(-5, 1.56, 32),
	"hermit_crab": Vector3(5, 1.56, 32),
	"puffin": Vector3(-5, 1.56, 27), "hedgehog": Vector3(1, 1.56, 34)}
const ROUTES := {
	"fennec": {
		"Spot1": [Vector3(-19, 1.56, 16), "Pale hairs cling to the cactus spines on the left. Look for pawprints beyond the flowers.", "A fox has been dragging one paw towards the coast."],
		"Spot2": [Vector3(-19, 1.56, 16), "Pale hairs cling to the cactus spines on the left. Look for pawprints beyond the flowers.", "Sand has spilled into the tracks. They bend inland past the cactus grove."],
	},
	"desert_tortoise": {
		"Spot1": [Vector3(0, 1.56, 9), "Two grooves run straight inland. The wider one leads to the spring.", "The prints swing left around the water and climb towards the wildflowers."],
		"Spot2": [Vector3(0, 1.56, 9), "Two grooves run straight inland. The wider one leads to the spring.", "The shell scraped the right bank. Follow the tracks beyond the spring."],
	},
	"burrowing_owl": {
		"Spot1": [Vector3(19, 1.56, 16), "A striped feather caught in the wind. There are more on the right, towards the arch.", "The tracks veer right before the arch. A small wing has brushed the sand."],
		"Spot2": [Vector3(19, 1.56, 16), "A striped feather caught in the wind. There are more on the right, towards the arch.", "The toes point through the arch. Look behind the red pillars."],
	},
	"marmot": {
		"Spot1": [Vector3(-19, 1.56, 16), "A trail of nipped stems leads to the meadow on the left.", "The prints skirt the trees towards the water. A whistle breaks off halfway."],
		"Spot2": [Vector3(-19, 1.56, 16), "A trail of nipped stems leads to the meadow on the left.", "The tracks curve inland beside the pines."],
	},
	"chough": {
		"Spot1": [Vector3(0, 1.56, 9), "A glossy black feather lies on the path inland. More are caught by the pool.", "A single set of tracks bends left towards the crags."],
		"Spot2": [Vector3(0, 1.56, 9), "A glossy black feather lies on the path inland. More are caught by the pool.", "The red footprints skirt the right bank towards the peaks."],
	},
	"cragling": {
		"Spot1": [Vector3(19, 1.56, 16), "A whistle answers the wind on the right. Grey tufts catch on the orange rocks.", "Something rolled downhill towards the shore. Follow the scuffs in the snow."],
		"Spot2": [Vector3(19, 1.56, 16), "A whistle answers the wind on the right. Grey tufts catch on the orange rocks.", "A narrow furrow leads behind the lichen rocks. The whistling is louder there."],
	},
	"brown_pelican": {
		"Spot1": [Vector3(-19, 1.56, 20), "A long flight feather is tangled in fishing line. More line glints by the jetty.", "The prints stagger past the end of the jetty. A bird is hunched near the western shore."],
		"Spot2": [Vector3(-14, 1.56, 6), "A trail of wet feathers runs inland towards the tall palms by the lagoon.", "The footprints turn towards the red coral on the far bank."],
	},
	"hermit_crab": {
		"Spot1": [Vector3(18, 1.56, 21), "A broken shell lies under a palm frond. A thin groove leads to the palms on the right.", "The groove turns towards a cluster of shells near the water. Something is dragging a heavy load."],
		"Spot2": [Vector3(15, 1.56, 5), "Chips of shell lie in an uneven line leading inland along the right bank of the lagoon.", "Little scuffs lead past the pool towards the far palms. The tracks stop in their shade."],
	},
	"puffin": {
		"Spot1": [Vector3(-11, 1.56, 24), "A loose feather lies on the wet sand. Another is caught on the lip of the nearest rock pool.", "The webbed prints stop between the two pools. Something is tucked down by the water."],
		"Spot2": [Vector3(14, 1.56, 26), "A gust sends a loose feather tumbling towards the lone boulder across the beach. There are tracks on this side of it.", "The prints skirt the boulder and turn back towards the shore. Follow the toes across the sand."],
		"Spot3": [Vector3(-14, 1.56, 0), "A line of loose feathers leads inland along the foot of the cliff. The sand there still holds prints.", "One foot dragged through the sand. The trail curls around the far side of the cliff."],
	},
	"hedgehog": {
		"Spot1": [Vector3(1, 1.56, 27), "A narrow furrow breaks through the fallen leaves towards the bushes just inland. Look for tiny pawprints at its end.", "The prints grow closer together. Something small stopped to rest at the edge of the meadow."],
		"Spot2": [Vector3(9, 1.56, 9), "The leaves have been pushed aside in a line towards the fallen log. Small pawprints cross the open ground beside it.", "Muddy toes lead past the log and deeper between the trees. The last few prints are very close together."],
		"Spot3": [Vector3(-16, 1.56, 24), "An animal pushed through the leaf litter towards the tree beyond the bushes. The soil beside its trunk holds prints.", "Little pawprints turn away from the meadow and into the trees along its edge. Follow their toes."],
	},
}

var first: TrailSign
var second: TrailSign
var species: String
var patient: Node3D
var refresh_in := 0.0

func _ready() -> void:
	species = get_parent().species_id
	first = TrailSign.new()
	second = TrailSign.new()
	add_child(first)
	add_child(second)
	var titles := {
		"fennec": ["Pale fur", "Fox prints"],
		"desert_tortoise": ["Shell scrape", "Broad tracks"],
		"burrowing_owl": ["Barred feather", "Talon marks"],
		"marmot": ["Clipped stems", "Marmot tracks"],
		"chough": ["Black feather", "Bird tracks"],
		"cragling": ["Grey fluff", "Snow prints"],
		"puffin": ["Loose feathers", "Webbed tracks"],
		"hedgehog": ["Disturbed leaves", "Tiny pawprints"],
		"brown_pelican": ["Snagged feather", "Webbed tracks"],
		"hermit_crab": ["Broken shell", "Drag marks"],
	}
	first.setup(titles[species][0], species, false)
	second.setup(titles[species][1], species, true)
	first.position = START[species]
	hide()

func _process(delta: float) -> void:
	refresh_in -= delta
	if refresh_in > 0.0:
		return
	refresh_in = 0.2
	if is_instance_valid(patient) and patient.is_in_group("creature"):
		visible = is_searchable()
		return
	hide()
	patient = null
	for animal in get_tree().get_nodes_in_group("creature"):
		if animal.species_id != species:
			continue
		for spot in get_parent().get_children():
			if not spot is Marker3D or not ROUTES[species].has(str(spot.name)):
				continue
			if spot.global_position.distance_to(animal.found_position) > 1.0:
				continue
			var route: Array = ROUTES[species][str(spot.name)]
			second.position = route[0]
			first.point_towards(second.global_position, route[1])
			second.point_towards(spot.global_position, route[2])
			patient = animal
			visible = is_searchable()
			return

func is_searchable() -> bool:
	if not is_instance_valid(patient) or not patient.is_in_group("creature"):
		return false
	if patient.state != Creature.State.WILD or patient.registered or patient.carrier != null:
		return false
	# Loose creatures wander about near where they were found (home radius
	# up to 20 m, see creature_families.gd), so "still there" means nearby.
	return patient.global_position.distance_to(patient.found_position) < 22.0

class TrailSign extends Node3D:
	var title: String
	var observation: String

	func setup(sign_title: String, species_id: String, tracks: bool) -> void:
		title = sign_title
		add_to_group("interactable")
		var label := Label3D.new()
		label.text = title
		label.position.y = 0.85
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 30
		label.visibility_range_end = 16.0
		label.visibility_range_end_margin = 3.0
		add_child(label)

		var surface := StandardMaterial3D.new()
		surface.albedo_color = Color("#664b35")
		if species_id == "chough" and not tracks:
			surface.albedo_color = Color("252231")
		elif not tracks:
			surface.albedo_color = Color("#ece2c9") if species_id in ["puffin", "brown_pelican"] else Color("#bc713a")
		for i in 4:
			if species_id == "hermit_crab" and tracks:
				mark(Vector3(0, 0.02, 0.7 - i * 0.48), Vector3(0.08, 0.04, 0.49), 0.0, surface)
				continue
			var side := 1.0 if i % 2 == 0 else -1.0
			var center := Vector3(side * 0.18, 0.02, 0.7 - i * 0.48)
			if tracks:
				mark(center, Vector3(0.20, 0.04, 0.24), 0.0, surface)
				for toe in range(-1, 2):
					mark(center + Vector3(toe * 0.07, 0.0, -0.13), Vector3(0.06, 0.04, 0.16), -toe * 0.3, surface)
			else:
				var width := 0.17 if species_id in ["puffin", "brown_pelican"] else 0.32
				mark(center, Vector3(width, 0.07, 0.51), side * 0.38, surface)

	func mark(offset: Vector3, size: Vector3, angle: float, surface: Material) -> void:
		var shape := SphereMesh.new()
		shape.radial_segments = 8
		shape.rings = 3
		var piece := MeshInstance3D.new()
		piece.mesh = shape
		piece.material_override = surface
		piece.position = offset
		piece.rotation.y = angle
		piece.scale = size
		add_child(piece)

	func point_towards(destination: Vector3, text: String) -> void:
		observation = text
		look_at(Vector3(destination.x, global_position.y, destination.z))

	func get_prompt() -> String:
		return "E: Inspect " + title.to_lower()

	func can_interact(player: Node3D) -> bool:
		return is_visible_in_tree() and absf(player.global_position.y - global_position.y) < 3.0 and get_parent().is_searchable()

	func interact(player: Node3D) -> void:
		if can_interact(player):
			Events.say(title, [observation])
