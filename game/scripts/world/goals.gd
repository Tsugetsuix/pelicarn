class_name Goals
extends RefCounted
## Works out what the player should do next, from the game's state.
## Shown at the top of the screen so it is always clear what to do.
## With several creatures, the most urgent goal wins.


static func current(tree: SceneTree) -> String:
	# Looked up through the tree so this also works in test scripts.
	var archive: Node = tree.root.get_node("Archive")
	var ship: Node = tree.get_first_node_in_group("ship")
	if ship and ship.traveling:
		return "Pelicarn is flying. Look around and enjoy the view."
	var here: String = ship.current_anchor.island_id if ship and ship.current_anchor else ""

	var best_priority := 100
	var best := ""
	for c in tree.get_nodes_in_group("creature"):
		var g := _goal_for(c, archive, ship, here)
		if g[0] < best_priority:
			best_priority = g[0]
			best = g[1]
	if best != "":
		return best
	return "No patients right now. The lookouts check the islands every morning at 07:00. Sleep in the hammock on deck to skip ahead."


## Returns [priority, text]; lower priority numbers are more urgent.
static func _goal_for(c: Node, archive: Node, ship: Node, here: String) -> Array:
	var name: String = c.species_short_name()
	var id: String = c.species_id
	var island := _island_of(c, ship)
	var island_name := _island_name(island, ship)
	var on_this_island := island == here

	if c.state == Creature.State.READY:
		if on_this_island or c.carrier != null:
			return [1, "The %s is ready! Carry it back to where you found it on %s and release it (E)." % [name, island_name]]
		return [1, "The %s is ready to go home. Take the helm and fly to %s." % [name, island_name]]

	if c.state == Creature.State.WILD:
		if c.carrier != null and not c.registered:
			return [2, "Carry the %s up Pelicarn's beak to Archivist Wren in the head room." % name]
		if c.registered:
			return [2, "Put the %s down inside a free enclosure on the deck (E)." % name]
		if on_this_island:
			return [4, "Find the injured %s on %s and pick it up (E)." % [name, island_name]]
		return [6, "An injured %s was spotted on %s. Take the helm on deck and fly there." % [name, island_name]]

	# In care.
	if c.carrier != null:
		return [2, "Put the %s back down inside its enclosure." % name]
	if not c.fed_today:
		return [2, "Feed the %s. Pick its food at the food crate, then use the bowl." % name]
	var met: Array = c.needs_met()
	for need_id in SpeciesDB.need_ids(id):
		if (archive.has_note(id, need_id) or archive.knows(id, need_id)) and need_id not in met:
			return [3, "Set up the %s's enclosure to match what you've learned (Tab to read it)." % name]
	if not archive.unknown_needs(id).is_empty():
		return [5, "Find out more about what %ss need: look for sparkles on %s at different times of day and talk to the locals." % [name, island_name]]
	return [7, "The %s is well cared for (recovery %d%%). Let it rest. Sleep in the hammock to pass the night." % [name, int(c.recovery)]]


## The island a creature belongs to: the anchor nearest to where it was found.
static func _island_of(c: Node, ship: Node) -> String:
	if ship == null:
		return ""
	var best: Node3D = null
	for a in ship.anchors():
		if best == null or a.global_position.distance_to(c.found_position) < best.global_position.distance_to(c.found_position):
			best = a
	return best.island_id if best else ""


static func _island_name(island_id: String, ship: Node) -> String:
	if ship:
		var a: Node = ship.find_anchor(island_id)
		if a:
			return a.island_name
	return "the island"
