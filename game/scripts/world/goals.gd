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

	var progress: Node = tree.root.get_node("Progress")
	var best_priority := 100
	var best := ""
	for c in tree.get_nodes_in_group("creature"):
		var g := _goal_for(c, archive, ship, here)
		if g[0] < best_priority:
			best_priority = g[0]
			best = g[1]
	for g in _progress_goals(progress):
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
		var pens := c.get_tree().get_nodes_in_group("enclosure")
		if not pens.any(func(pen): return pen.patient() == null):
			if c.carrier:
				return [2, "All enclosures are occupied. Put the basket down and free a space or build another enclosure."]
			return [99, ""]
		if c.registered:
			return [2, "Put the %s down inside a free enclosure on the deck (E)." % name]
		if on_this_island and c.has_method("missing_tool") and c.missing_tool() != "":
			var tool: Dictionary = UpgradesDB.upgrade(c.missing_tool())
			return [5, "The %s here is too big for a basket. Build the %s at Nell's workbench (%d supplies, reputation %d)." % [name, tool.name.to_lower(), tool.supplies, tool.reputation]]
		if on_this_island:
			if island in ["redrock", "frostbell"]:
				return [4, "Find the %s on %s. Follow the tracks from the landing or speak to the guide (E)." % [name, island_name]]
			if island == "shell_cay":
				return [4, "Look for the %s on Shell Cay. Inspect the signs near the landing or ask Lio (E)." % name]
			return [4, "Find the injured %s on %s and pick it up (E)." % [name, island_name]]
		var anchor: Node = ship.find_anchor(island) if ship else null
		if anchor and not anchor.is_reachable():
			return [9, "An injured %s was spotted on %s. %s Build it at Nell's workbench." % [name, island_name, anchor.locked_reason()]]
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


## Crew jobs and upgrades, for when nothing more urgent is going on.
static func _progress_goals(progress: Node) -> Array:
	var goals := []
	# Jobs already under way.
	var nell: Dictionary = progress.job("nell")
	if nell.state == "active":
		var left: int = progress.job_points_left("nell")
		if left > 0:
			goals.append([6, "Nell's job: tighten the loose fittings around the ship (blue sparkles). %d left." % left])
		else:
			goals.append([6, "All fittings are tight. Tell Nell in the workshop cabin."])
	if progress.is_built("galley"):
		var bo: Dictionary = progress.job("bo")
		if bo.state == "active":
			goals.append([6, "Bo's job: fetch the fish bucket from Old Maren on Puffin Isle."])
		elif bo.state == "ready":
			goals.append([6, "Bring Maren's fish to Bo in the galley."])
	# Things to start.
	var u: Dictionary = progress.affordable_upgrade()
	if not u.is_empty():
		goals.append([8, "You have enough supplies for the %s. Build it at Nell's workbench (workshop cabin at the back of the deck)." % u.name.to_lower()])
	var fetchers := {"ada": ["Dr. Ada", "Agnes's seaweed salve on Gullrock Skerries", "the sick bay"],
		"juno": ["Juno", "Tam's log page in Saltmere Harbour", "the map room"]}
	for crew_id in fetchers:
		if not progress.crew_has_joined(crew_id):
			continue
		var f: Array = fetchers[crew_id]
		var j: Dictionary = progress.job(crew_id)
		if j.state == "active":
			goals.append([6, "%s's job: fetch %s." % [f[0], f[1]]])
		elif j.state == "ready":
			goals.append([6, "Bring it back to %s in %s." % [f[0], f[2]]])
	match progress.crew_with_open_job():
		"nell":
			goals.append([8, "Nell the engineer has a job for you in the workshop cabin. Crew jobs pay supplies."])
		"bo":
			goals.append([8, "Bo the cook has a job for you in the galley."])
		"ada":
			goals.append([8, "Dr. Ada has a job for you in the sick bay (aft deck)."])
		"juno":
			goals.append([8, "Juno has a job for you in the map room (aft deck)."])
	# The long goal: help every species home once.
	var total := SpeciesDB.all_ids().size()
	var done: int = progress.released_count()
	if progress.completed:
		goals.append([9, "The archive is complete! Every sea is charted. Keep helping whoever turns up."])
	elif done < total:
		goals.append([9, "%d of %d species helped home. Fly somewhere new: the map shows every island, and Juno's charts show where species are missing." % [done, total]])
	else:
		goals.append([9, "Every species helped home! Build the last sea upgrades at Nell's workbench to finish the archive."])
	return goals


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
