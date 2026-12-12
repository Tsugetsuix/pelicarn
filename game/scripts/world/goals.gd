class_name Goals
extends RefCounted
## Works out what the player should do next, from the game's state.
## Shown at the top of the screen so it is always clear what to do.


static func current(tree: SceneTree) -> String:
	var creatures := tree.get_nodes_in_group("creature")
	if creatures.is_empty():
		return "No patients right now. The lookout checks the island every morning at 07:00. Sleep in the hammock on deck to skip ahead."
	# Looked up through the tree so this also works in test scripts.
	var archive: Node = tree.root.get_node("Archive")
	var c: Node = creatures[0]
	var name: String = c.species_short_name()
	var id: String = c.species_id

	if c.state == Creature.State.READY:
		return "The %s is ready! Carry it back to where you found it and release it (E)." % name

	if c.state == Creature.State.WILD:
		if c.carrier == null and not c.registered:
			return "Find the injured %s on the island and pick it up (E)." % name
		if not c.registered:
			return "Carry the %s up Pelicarn's beak to Archivist Wren in the head room." % name
		return "Put the %s down inside the enclosure at the back of the deck (E)." % name

	# In care.
	if c.carrier != null:
		return "Put the %s back down inside the enclosure." % name
	if not c.fed_today:
		return "Feed the %s at the bowl in the enclosure." % name
	var met: Array = c.needs_met()
	for need_id in SpeciesDB.need_ids(id):
		if archive.has_note(id, need_id) and need_id not in met:
			return "Set up the enclosure to match your field notes (Tab to read them)."
		if archive.knows(id, need_id) and need_id not in met:
			return "Set up the enclosure to match what the archive says (Tab to read it)."
	if not archive.unknown_needs(id).is_empty():
		return "Explore the island for clues about what %ss need. Look for sparkles, try different times of day, and talk to Maren." % name
	return "The %s is well cared for (recovery %d%%). Let it rest. Sleep in the hammock to pass the night." % [name, int(c.recovery)]
