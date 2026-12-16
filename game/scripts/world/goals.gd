class_name Goals
extends RefCounted
## Works out what the player should do next, from the game's state.
## Shown at the top of the screen so it is always clear what to do.
## With several creatures, the most urgent goal wins.
##
## Each goal also has a target (a node or a point in the world) that the HUD's
## objective marker points at: see target() and target_point().


## The goal line: one short sentence.
static func current(tree: SceneTree) -> String:
	return _best(tree)[1]


## The node the current goal is about (a creature, Wren, an enclosure, a clue,
## the hammock, the helm...), or null when the goal is a place or has no target.
static func target(tree: SceneTree) -> Node3D:
	var t = _best(tree)[2]
	return t if t is Node3D and is_instance_valid(t) else null


## Where the objective marker should point, or null when there is nothing to
## point at. Works for node targets and plain places (like a release spot).
static func target_point(tree: SceneTree) -> Variant:
	var t = _best(tree)[2]
	if t is Node3D and is_instance_valid(t) and t.is_inside_tree():
		return t.global_position
	if t is Vector3:
		return t
	return null


## [priority, text, target]
static func _best(tree: SceneTree) -> Array:
	# Looked up through the tree so this also works in test scripts.
	var archive: Node = tree.root.get_node("Archive")
	var ship: Node = tree.get_first_node_in_group("ship")
	if ship and ship.traveling:
		return [0, "Pelicarn is flying. Enjoy the view!", null]
	var here: String = ship.current_anchor.island_id if ship and ship.current_anchor else ""

	var progress: Node = tree.root.get_node("Progress")
	var best: Array = [100, "", null]
	for c in tree.get_nodes_in_group("creature"):
		var g := _goal_for(c, archive, ship, here)
		if g[0] < best[0]:
			best = g
	for g in _progress_goals(progress, tree, ship):
		if g[0] < best[0]:
			best = g
	# The guided opening: while Archivist Wren walks with you, follow her.
	var guide: Node = tree.get_first_node_in_group("wren_guide")
	if guide and guide.has_method("goal") and not guide.is_queued_for_deletion():
		var gg: Array = guide.goal()
		if not gg.is_empty() and int(gg[0]) <= int(best[0]):
			best = gg
	if best[1] != "":
		return best
	return [100, "Explore! Find animals you haven't met yet.", null]


## Returns [priority, text, target]; lower priority numbers are more urgent.
static func _goal_for(c: Node, archive: Node, ship: Node, here: String) -> Array:
	var name: String = c.species_short_name()
	var id: String = c.species_id
	var island := _island_of(c, ship)
	var island_name := _island_name(island, ship)
	var on_this_island := island == here
	var helm := _ship_node(ship, "Helm")

	if c.state == Creature.State.READY:
		if c.carrier != null:
			if on_this_island:
				return [1, "Set the %s free anywhere on %s (step off the ship first)." % [name, island_name], null]
			return [1, "The %s is ready to go home. Fly to %s from the helm." % [name, island_name], helm]
		if on_this_island:
			return [1, "The %s is ready! Carry it off the ship and set it free on its island." % name, c]
		return [1, "The %s is ready to go home. Fly to %s from the helm." % [name, island_name], helm]

	# On the treatment table: say so (everyone, the player treating included).
	if c.get("in_treatment"):
		return [2, "The %s is being treated at the table." % name, _treat_table(c.get_tree())]

	if c.state == Creature.State.WILD:
		if c.carrier != null and not c.registered:
			# While Wren walks the opening, every machine says the same (her
			# puppet exists on clients too): playtest round 4, B13.
			var guide: Node = c.get_tree().get_first_node_in_group("wren_guide")
			if guide and not guide.is_queued_for_deletion():
				return [2, "Carry the %s aboard with Wren." % name, guide]
			return [2, "Carry the %s up Pelicarn's beak to Wren." % name, _ship_node(ship, "Archivist")]
		var pens := c.get_tree().get_nodes_in_group("enclosure")
		var free: Array = pens.filter(func(pen): return pen.is_free() if pen.has_method("is_free") else pen.patient() == null)
		if free.is_empty():
			if c.carrier:
				return [2, "All enclosures are full. Put the basket down, or order another enclosure at Nell's workbench.",
					_ship_node(ship, "Workbench")]
			return [99, "", null]
		if c.registered:
			if c.carrier:
				if c.get("treatments") == 0:
					return [2, "Put the %s in a free enclosure (treat it at the table first to heal faster)." % name, _nearest(free, c.global_position)]
				return [2, "Put the %s down inside a free enclosure on deck." % name, _nearest(free, c.global_position)]
			return [2, "Pick up the %s and put it in a free enclosure on deck." % name, c]
		# A legend caught in wreckage: calm it with the crew, then free it.
		if on_this_island and c.has_meta("spotted") and c.has_meta("legend_tangled") and bool(c.get_meta("legend_tangled")):
			var rest: Node = c.get_tree().root.get_node_or_null("Restoration")
			if rest:
				return [4, str(rest.call("legend_goal", c)), c]
		# Too big to carry yet: say so first, wherever it is (never send the
		# crew flying to an animal they can't bring home).
		if (on_this_island or c.has_meta("spotted")) and c.has_method("missing_tool") and c.missing_tool() != "":
			var tool: Dictionary = UpgradesDB.upgrade(c.missing_tool())
			return [5, "The %s is too big for a basket. Build the %s at Nell's workbench (%d supplies)." % [name, tool.name.to_lower(), tool.supplies],
				_ship_node(ship, "Workbench")]
		# You have to find hurt animals yourself: until someone has seen it up
		# close, the goal only says something is hurt somewhere, and the
		# marker shows nothing.
		var spotted: bool = c.has_meta("spotted")
		if on_this_island:
			# First aid done but nobody holds it yet (round 8, B2): say so.
			if c.get("aided") and c.carrier == null:
				return [2, "Pick up the %s gently, then carry it aboard." % name, c]
			if not spotted:
				return [4, "Something is hurt somewhere on %s. Look and listen." % island_name, null]
			# Tips on catching only once it has run off from you.
			var brain: Node = c.get_node_or_null("Brain")
			if brain and int(brain.get("scares")) > 0:
				var catch_tip := _catch_hint(c, tree_players(c))
				if catch_tip != "":
					return [4, catch_tip, c]
			var words: String = str(c.call("injury_words")) if c.has_method("injury_words") else ""
			if words != "" and c.get("in_aid"):
				return [4, "First aid for the %s, then carry it aboard." % name, c]
			if words != "":
				return [4, "A %s %s. Help it, then carry it aboard." % [name, words], c]
			return [4, "Catch the hurt %s and bring it aboard." % name, c]
		var anchor: Node = ship.find_anchor(island) if ship else null
		if not spotted:
			return [99, "", null]
		if anchor and not anchor.is_reachable():
			return [9, "A hurt %s is on %s. %s" % [name, island_name, anchor.locked_reason()], _ship_node(ship, "Workbench")]
		var case_words: String = str(c.call("injury_words")) if c.has_method("injury_words") else ""
		if case_words != "":
			return [6, "A %s %s is on %s. Fly there from the helm." % [name, case_words, island_name], helm]
		return [6, "A hurt %s is on %s. Fly there from the helm." % [name, island_name], helm]

	# In care.
	var pen: Node = c.enclosure
	if c.carrier != null:
		# Round 9: carrying it to its check-up is the plan, not a mistake.
		if c.has_method("treatment_due") and c.treatment_due() != "":
			return [2, "Lay the %s on the treatment table for its %s." % [name, "check-up" if c.treatment_due() == "mid" else "treatment"],
				_treat_table(c.get_tree())]
		return [2, "Put the %s back in its enclosure." % name, pen]
	if not c.fed_today:
		return [2, "Feed the %s: take food from the pantry crate and put it in the bowl." % name, _station(pen, "food_type")]
	var met: Array = c.needs_met()
	for need_id in SpeciesDB.need_ids(id):
		if (archive.has_note(id, need_id) or archive.knows(id, need_id)) and need_id not in met:
			var setting: String = SpeciesDB.need(id, need_id).setting
			return [3, "Set up the %s's enclosure to match your notes (watch its bubble)." % name,
				_station(pen, "food_type" if setting == "food" else setting)]
	if c.has_method("treatment_due") and c.treatment_due() == "mid":
		return [4, "The %s is due a check-up: carry it to the treatment table, then back." % name, _treat_table(c.get_tree())]
	if not archive.unknown_needs(id).is_empty():
		return [5, "The %s heals slowly until you know all it needs: watch wild ones on %s, or look for signs." % [name, island_name], null]
	# Daytime: it heals overnight, so the day is yours to explore.
	var clock := c.get_tree().root.get_node_or_null("GameClock")
	var hour: float = float(clock.get("time_of_day")) if clock else 20.0
	if hour >= 6.0 and hour < 18.0:
		return [8, "The %s is resting (%d%%). The day is yours: explore, and sleep in the hammock tonight." % [name, int(c.recovery)], null]
	return [7, "The %s is resting (%d%%). Sleep in the hammock to pass the night." % [name, int(c.recovery)],
		_ship_node(ship, "Hammock")]


## Crew jobs and upgrades, for when nothing more urgent is going on.
static func _progress_goals(progress: Node, tree: SceneTree, ship: Node) -> Array:
	var goals := []
	# Jobs already under way.
	var nell: Dictionary = progress.job("nell")
	if nell.state == "active":
		var left: int = progress.job_points_left("nell")
		if left > 0:
			goals.append([6, "Nell's job: tighten the loose fittings (blue sparkles). %d left." % left, _open_job_point(tree)])
		else:
			goals.append([6, "All fittings tight. Tell Nell in the workshop cabin.", _npc(tree, "nell")])
	if progress.is_built("galley"):
		var bo: Dictionary = progress.job("bo")
		if bo.state == "active":
			goals.append([6, "Bo's job: fetch the fish bucket from Old Maren on Puffin Isle.", _npc(tree, "maren")])
		elif bo.state == "ready":
			goals.append([6, "Bring Maren's fish to Bo in the galley.", _npc(tree, "bo")])
	# Things to start.
	var u: Dictionary = progress.affordable_upgrade()
	if not u.is_empty():
		var verb := "Order" if UpgradesDB.is_overnight(str(u.id)) else "Build"
		goals.append([8, "You can afford the %s. %s it at Nell's workbench." % [u.name.to_lower(), verb],
			_ship_node(ship, "Workbench")])
	elif progress.has_method("next_reputation_line"):
		# Supplies piling up but every card wants more reputation: name the step.
		var rep_line: String = progress.next_reputation_line()
		if rep_line != "":
			goals.append([8, rep_line, null])
	if str(progress.order) != "":
		var o: Dictionary = UpgradesDB.upgrade(str(progress.order))
		goals.append([9, "Nell is building the %s tonight. It'll be ready in the morning." % str(o.get("name", "")).to_lower(), null])
	var fetchers := {"ada": ["Dr. Ada", "Agnes's seaweed salve on Gullrock Skerries", "the sick bay"],
		"juno": ["Juno", "Tam's log page in Saltmere Harbour", "the map room"]}
	for crew_id in fetchers:
		if not progress.crew_has_joined(crew_id):
			continue
		var f: Array = fetchers[crew_id]
		var j: Dictionary = progress.job(crew_id)
		if j.state == "active":
			goals.append([6, "%s's job: fetch %s." % [f[0], f[1]], null])
		elif j.state == "ready":
			goals.append([6, "Bring it back to %s in %s." % [f[0], f[2]], _npc(tree, crew_id)])
	match progress.crew_with_open_job():
		"nell":
			goals.append([8, "Nell has a job for you in the workshop cabin. Jobs pay supplies.", _npc(tree, "nell")])
		"bo":
			goals.append([8, "Bo the cook has a job for you in the galley.", _npc(tree, "bo")])
		"ada":
			goals.append([8, "Dr. Ada has a job for you in the sick bay (aft deck).", _npc(tree, "ada")])
		"juno":
			goals.append([8, "Juno has a job for you in the map room (aft deck).", _npc(tree, "juno")])
	# The long goal: discover every species.
	var total := SpeciesDB.all_ids().size()
	var done: int = progress.discovered_count()
	if progress.completed:
		goals.append([9, "Your notebook is complete! Keep exploring and helping whoever needs it.", null])
	elif done < total:
		goals.append([9, "%d of %d species discovered. Explore, or fly somewhere new." % [done, total], null])
	else:
		goals.append([9, "Every species discovered! Build the last sea upgrades to finish the notebook.", _ship_node(ship, "Workbench")])
	return goals


# --- Target helpers -------------------------------------------------------------

## The treatment table in use: the sick bay's, or the one near Wren.
static func _treat_table(tree: SceneTree) -> Node3D:
	for t in tree.get_nodes_in_group("treatment_table"):
		if t.is_in_group("interactable"):
			return t as Node3D
	return null


static func _ship_node(ship: Node, path: String) -> Node3D:
	return ship.get_node_or_null(path) as Node3D if ship else null


## A care station of an enclosure by kind ("food", "food_type", "nook", "basin", "lamp").
static func _station(pen: Node, kind: String) -> Node3D:
	if pen == null:
		return null
	for child in pen.get_children():
		if child.get("kind") == kind:
			return child
	return pen as Node3D


static func _nearest(nodes: Array, from: Vector3) -> Node3D:
	var best: Node3D = null
	for n in nodes:
		if best == null or n.global_position.distance_to(from) < best.global_position.distance_to(from):
			best = n
	return best


## The nearest clue spot for this creature that can be found right now.
static func _nearest_clue(c: Node) -> Node3D:
	var spots := []
	for n in c.get_tree().get_nodes_in_group("interactable"):
		if n.has_method("is_found") and n.has_method("is_active") and n.get("species_id") == c.species_id \
				and n.is_inside_tree() and n.is_active() and not n.is_found():
			spots.append(n)
	var player := _me(c.get_tree())
	return _nearest(spots, player.global_position if player else c.found_position)


## The player on this machine (co-op: not the host's player on a client).
## Autoload names can't be used here (tests compile this file), so Net is looked up.
static func _me(tree: SceneTree) -> Node3D:
	var net := tree.root.get_node_or_null("Net")
	if net and net.has_method("local_player"):
		var p: Node3D = net.local_player()
		if p:
			return p
	return tree.get_first_node_in_group("player") as Node3D


static func _open_job_point(tree: SceneTree) -> Node3D:
	var points := []
	for n in tree.get_nodes_in_group("interactable"):
		if n.get("crew_id") == "nell" and n.has_method("_is_open") and n._is_open():
			points.append(n)
	var player := _me(tree)
	return _nearest(points, player.global_position) if player else null


static func _npc(tree: SceneTree, npc_id: String) -> Node3D:
	for n in tree.get_nodes_in_group("interactable"):
		if n is Node3D and n.get("npc_id") == npc_id and n.is_inside_tree():
			return n
	return null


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


## The catching tip for a loose creature when a player is within 25 m, else "".
static func _catch_hint(c: Node, players: Array) -> String:
	var brain: Node = c.get_node_or_null("Brain")
	if brain == null or not brain.call("is_active"):
		return ""
	var near := false
	for pl in players:
		if (pl as Node3D).global_position.distance_to((c as Node3D).global_position) < 25.0:
			near = true
	if not near:
		return ""
	return CreatureFamilies.keys(str(brain.call("hint")))


static func tree_players(c: Node) -> Array:
	return c.get_tree().get_nodes_in_group("player")
