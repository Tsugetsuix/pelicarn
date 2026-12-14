class_name MorningReport
extends RefCounted
## The daily hook: a short summary card each morning at 07:00 (also after
## sleeping). Lists new patients the lookout spotted, who is close to ready,
## an upgrade you can now afford and one rumour. Shown by the HUD.

const GoalsScript := preload("res://scripts/world/goals.gd")

const RUMOURS := [
	"Nell swears the engine purrs louder when there are animals aboard.",
	"Bo is experimenting with seaweed biscuits. Nobody has volunteered to taste them.",
	"The lookout saw a flock of something shimmering far to the west.",
	"Wren found an old archive page with half a drawing of a creature nobody recognises.",
	"Fishers say the fog past Hearthwater hides islands that aren't on any chart.",
]


## [icon kind, text] lines for this morning's card.
static func lines(tree: SceneTree) -> Array:
	var out: Array = []
	var ship: Node = tree.get_first_node_in_group("ship")
	var progress: Node = tree.root.get_node_or_null("Progress")
	var archive: Node = tree.root.get_node_or_null("Archive")
	var spotted := 0
	# Supplies piling up but nothing to order: the next reputation step takes
	# the rumour's place (the note shows the last line, so it is always seen).
	var rep_line := ""
	for c in tree.get_nodes_in_group("creature"):
		var name: String = c.species_short_name()
		if c.state == 0:
			if not c.registered and c.carrier == null and spotted < 2:
				var island_id := GoalsScript._island_of(c, ship)
				var anchor: Node = ship.find_anchor(island_id) if ship else null
				if anchor and anchor.has_method("is_reachable") and not anchor.is_reachable():
					continue  # no news from seas the ship can't reach yet
				spotted += 1
				var island := GoalsScript._island_name(island_id, ship)
				# Seen it already: name it. Otherwise only a vague report.
				if c.has_meta("spotted"):
					var words: String = str(c.call("injury_words")) if c.has_method("injury_words") else ""
					if words != "":
						out.append(["patient", "The %s %s is still out on %s." % [name, words, island]])
					else:
						out.append(["patient", "The hurt %s is still out on %s." % [name, island]])
				else:
					out.append(["patient", "Word from %s: an animal there seems to be hurt." % island])
		elif c.state == 2:
			out.append(["home", "The %s is ready to go home!" % name])
		elif c.get("days_unfed") and int(c.days_unfed) > 0:
			out.append(["heart", "The %s went hungry yesterday. Feed it first thing." % name])
		elif c.recovery >= 50.0:
			out.append(["heart", "The %s is nearly well (%d%%)." % [name, int(c.recovery)]])
		else:
			out.append(["heart", "The %s is recovering (%d%%)." % [name, int(c.recovery)]])
	if progress and str(progress.finished) != "" and int(progress.finished_day) == _day(tree):
		var f: Dictionary = UpgradesDB.upgrade(str(progress.finished))
		out.push_front(["upgrade", "Nell finished the %s overnight. Go and have a look!" % str(f.get("name", "")).to_lower()])
	if progress:
		var u: Dictionary = progress.affordable_upgrade()
		if not u.is_empty():
			out.append(["upgrade", "You can afford the %s at Nell's workbench." % u.name.to_lower()])
		elif progress.has_method("next_reputation_line"):
			rep_line = progress.next_reputation_line()
	# Daily happenings: the weather news and a rare sighting (which replaces
	# the usual rumour). Never a job: no markers, no goals.
	var hap: Node = tree.root.get_node_or_null("Happenings")
	var news: Array = hap.news_lines() if hap else []
	var has_sighting := false
	for line in news:
		if line[0] == "rumour":
			has_sighting = true
	out = news.filter(func(l): return l[0] == "weather") + out
	if has_sighting:
		out.append(news.filter(func(l): return l[0] == "rumour")[0])
	elif rep_line != "":
		out.append(["reputation", rep_line])
	else:
		out.append(["rumour", rumour(tree, ship, archive)])
	return out


static func _day(tree: SceneTree) -> int:
	return tree.root.get_node("GameClock").day if tree.root.has_node("GameClock") else 1


## One rumour line: usually about a species not yet in the archive.
static func rumour(tree: SceneTree, ship: Node, archive: Node) -> String:
	var day: int = tree.root.get_node("GameClock").day if tree.root.has_node("GameClock") else 1
	if ship and archive and day % 3 != 0:
		var options: Array = []
		for a in ship.anchors():
			for id in IslandsDB.pool_of(a.island_id):
				if not archive.is_discovered(id):
					options.append([id, a])
		if not options.is_empty():
			var pick: Array = options[(day * 7) % options.size()]
			var sp: Dictionary = SpeciesDB.get_species(pick[0])
			var who := "Sailors whisper" if sp.get("rarity", "common") in ["rare", "legendary"] else "Rumour has it"
			return "%s a %s was seen around %s." % [who, str(sp.get("name", pick[0])).to_lower(), pick[1].island_name]
	return RUMOURS[day % RUMOURS.size()]
