extends "res://scripts/npc/npc.gd"
## The archivist: registers rescues and gives advice from the archive.


func get_lines(player: Node3D) -> Array:
	var c := _creature_to_register(player)
	if c:
		return _register(c)

	var rounds: Array = []
	for creature in get_tree().get_nodes_in_group("creature"):
		if creature.state == Creature.State.READY:
			rounds.append("The %s is ready to go home. Carry it back to where you found it." % creature.species_short_name())
		elif creature.state == Creature.State.IN_CARE:
			rounds.append_array(_advice(creature))
	if not rounds.is_empty():
		return rounds

	var chat: Array = preload("res://scripts/npc/voyage_lines.gd").chat(get_tree().get_first_node_in_group("deck_jobs"), "wren")
	if not chat.is_empty():
		return chat
	return ["Nothing to look up right now.",
		HudStyle.keys_plain("If you want to read the archive yourself, press {open_archive}.")]


func _creature_to_register(player: Node3D) -> Node3D:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.registered:
			continue
		if c.carrier == player or c.enclosure != null or c.global_position.distance_to(global_position) < 12.0:
			return c
	return null


func _register(c: Node3D) -> Array:
	c.registered = true
	var id: String = c.species_id
	var sp := SpeciesDB.get_species(id)
	var first := not Archive.is_registered(id)
	Archive.register(id)
	var out: Array = []
	if first:
		out.append("A new patient! Let me search the archive...")
		out.append("Here: %s. %s" % [sp.name, sp.intro])
	else:
		out.append("Another %s! We've had one before. Here's what the archive says:" % sp.name)
	for need_id in SpeciesDB.need_ids(id):
		if Archive.knows(id, need_id):
			out.append(SpeciesDB.need(id, need_id).archive)
	if not Archive.unknown_needs(id).is_empty() or _has_notes(id):
		out.append("The rest of how it lives, we'll have to find out. Look around where you found it. Locals often know a thing or two.")
	out.append("Settle it in the enclosure at the back of the deck.")
	return out


func _advice(c: Node3D) -> Array:
	var id: String = c.species_id
	# Round 6 video review: "0% recovery" right after the rescue read as
	# failure (the reviewer quit there). Say what happens next instead.
	var out: Array = []
	var rec := int(c.recovery)
	if rec <= 0:
		out.append("The %s is resting. Animals mend overnight, so sleep in the hammock and look in on it in the morning." % c.species_short_name())
	elif rec < 100:
		out.append("The %s is on the mend: about %d%% there." % [c.species_short_name(), rec])
	else:
		out.append("The %s is healed and ready to go home." % c.species_short_name())
	if not c.fed_today:
		out.append("Don't forget to feed it today.")
	var met: Array = c.needs_met()
	var known_tip := ""
	var field_note := ""
	for need_id in SpeciesDB.need_ids(id):
		if need_id in met:
			continue
		var need := SpeciesDB.need(id, need_id)
		if known_tip.is_empty() and Archive.knows(id, need_id):
			known_tip = need.archive
		elif field_note.is_empty() and Archive.has_note(id, need_id):
			field_note = need.clue
	if not known_tip.is_empty():
		out.append("From the archive: " + known_tip)
	if not field_note.is_empty():
		out.append("Your field notes say: " + field_note)
		out.append("Try putting that into practice in the enclosure.")
	if not Archive.unknown_needs(id).is_empty():
		out.append("We still don't know everything it needs. The island might show you more, maybe at a different time of day.")
	elif met.size() >= SpeciesDB.need_ids(id).size():
		out.append("It looks very content. Well done.")
	return out


func _has_notes(id: String) -> bool:
	for need_id in SpeciesDB.need_ids(id):
		if Archive.has_note(id, need_id):
			return true
	return false
