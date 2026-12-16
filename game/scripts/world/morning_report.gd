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
	# Animals nobody has seen yet, by island: one folded "lookout" line.
	var lookout: Array = []  # [name, island]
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
				var island := GoalsScript._island_name(island_id, ship)
				# Not seen yet: the lookout's news, folded into one line below.
				if not c.has_meta("spotted"):
					lookout.append([name, island])
					continue
				spotted += 1
				if c.has_meta("spotted"):
					var words: String = str(c.call("injury_words")) if c.has_method("injury_words") else ""
					if words != "":
						out.append(["patient", "The %s %s is still out on %s." % [name, words, island]])
					else:
						out.append(["patient", "The hurt %s is still out on %s." % [name, island]])
		elif c.state == 2:
			out.append(["home", "The %s is ready to go home!" % name])
		elif c.get("days_unfed") and int(c.days_unfed) > 0:
			out.append(["heart", "The %s went hungry yesterday. Feed it first thing." % name])
		elif c.recovery >= 50.0:
			out.append(["heart", "The %s is nearly well (%d%%)." % [name, int(c.recovery)]])
		elif c.has_method("pen_wrong_count") and int(c.pen_wrong_count()) > 0:
			# Round 10: say when it heals slowly, and why.
			out.append(["heart", "The %s is healing slowly (%d%%): something in its pen is still wrong." % [name, int(c.recovery)]])
		else:
			out.append(["heart", "The %s is recovering (%d%%)." % [name, int(c.recovery)]])
	if not lookout.is_empty():
		out.push_front(["patient", lookout_line(lookout)])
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


## "The lookout spotted hurt animals: a pelican on Gullrock, a crab on Shell
## Cay and 3 more." Replaces the old one-toast-per-animal messages (round 8 B3).
static func lookout_line(found: Array, shown := 2) -> String:
	if found.size() == 1:
		return "The lookout spotted a hurt %s on %s." % [found[0][0], found[0][1]]
	var parts: Array = []
	for i in mini(shown, found.size()):
		parts.append("%s on %s" % [_a(found[i][0]), found[i][1]])
	var text := "The lookout spotted hurt animals: " + ", ".join(parts)
	if found.size() > shown:
		return text + " and %d more." % (found.size() - shown)
	return text.replace(", " + parts[-1], " and " + parts[-1]) + "."


static func _a(word: String) -> String:
	return ("an " if word.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + word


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
