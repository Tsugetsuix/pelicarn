extends Node
## What the crew keeps from their rescues (autoload "Keepsakes").
##
##   cabins:   one small cabin per player (up to 4) on Pelicarn's deck. Each has
##             light personal touches you change by hand (E on the blanket,
##             pennant, rug, lamp or plant cycles it). No free placement.
##             Cabins belong to a player's name, so the same friend gets the
##             same cabin back next time. More choices unlock with trophies.
##   trophies: a keepsake for every animal set free (a feather, a shell, an
##             acorn...), earned by every player who was there. Each cabin's
##             shelf shows its owner's keepsakes.
##   friends:  the animals you set free. They live on their island, and when you
##             visit they recognise you and come over to say hello
##             (CreatureBrain GREET/FOLLOW). They never visit the ship.
##
## Host decides everything (interact() runs on the host in co-op); clients get
## the Net section "keepsakes". Saved by SaveGame under "keepsakes". The cabin
## models are built by scripts/ship/crew_cabins.gd, which listens to `changed`.

signal changed

const CABIN_COUNT := 4
## Keepsakes within this distance of a release are earned by everyone there.
const SHARE_RADIUS := 60.0
## How many friends turn up on one island visit (the most recent ones).
const FRIENDS_PER_ISLAND := 3
const MAX_FRIENDS := 80

## Personal touches: key -> [label, [[option name, trophies needed], ...]].
## Option 0 is what a new cabin starts with. (Numbers are guesses: tune after a playtest.)
const TOUCHES := {
	"blanket": ["Blanket", [["Sea blue", 0], ["Rust red", 0], ["Moss green", 0], ["Sunflower", 2], ["Lavender", 4], ["Patchwork", 7]]],
	"pennant": ["Pennant", [["Pelicarn crest", 0], ["Stripes", 0], ["Wave", 1], ["Star", 3], ["Puffin", 5], ["Golden sun", 9]]],
	"rug": ["Rug", [["Plain", 0], ["Braided", 0], ["Striped", 2], ["Checked", 5]]],
	"lamp": ["Lamp", [["Warm", 0], ["Rose", 0], ["Sea-glass", 3], ["Moonlight", 6]]],
	"plant": ["Plant", [["None", 0], ["Fern", 0], ["Flowers", 2], ["Herbs", 4], ["Little tree", 8]]],
}
const TOUCH_KEYS := ["blanket", "pennant", "rug", "lamp", "plant"]

## Keepsake shape for each behaviour family (and its colour).
const KEEPSAKE := {
	"hopper": ["feather", Color(0.95, 0.95, 0.92)],
	"burrower": ["acorn", Color(0.62, 0.42, 0.22)],
	"runner": ["pawprint", Color(0.78, 0.6, 0.4)],
	"swimmer": ["shell", Color(0.96, 0.82, 0.74)],
	"climber": ["pinecone", Color(0.55, 0.36, 0.2)],
	"shell": ["shell", Color(0.85, 0.9, 0.95)],
	"night": ["moon", Color(0.75, 0.8, 1.0)],
	"legendary": ["star", Color(1.0, 0.82, 0.3)],
}

var cabins: Array = []
var trophies: Array = []
var friends: Array = []
var _next_friend: int = 1
var _assign_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	reset()
	var net := get_node_or_null("/root/Net")
	if net:
		net.register_section("keepsakes", _net_get, _net_set)


func reset() -> void:
	cabins = []
	for i in CABIN_COUNT:
		cabins.append(_new_cabin(""))
	trophies = []
	friends = []
	_next_friend = 1


func _new_cabin(owner: String) -> Dictionary:
	var c := {"owner": owner}
	for k in TOUCH_KEYS:
		c[k] = 0
	return c


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_assign_t -= delta
	if _assign_t <= 0.0:
		_assign_t = 1.0
		assign_cabins()


# --- Names ------------------------------------------------------------------------

## The name a player goes by (their profile name; kept across sessions).
func name_of(player: Node) -> String:
	if player == null:
		return ""
	var peer := player.get_multiplayer_authority()
	var social := get_node_or_null("/root/Social")
	if social and social.has_method("display_name"):
		return str(social.display_name(peer))
	return "Deckhand"


# --- Cabins (host decides) -----------------------------------------------------------

## Host: every player present gets a cabin: their own from before, else a
## spare one, else one whose owner isn't aboard this session.
func assign_cabins() -> void:
	var present: Array = []
	for p in get_tree().get_nodes_in_group("player"):
		var n := name_of(p)
		if n != "" and n not in present:
			present.append(n)
	var changed_any := false
	for n in present:
		if cabin_of(n) >= 0:
			continue
		var pick := -1
		for i in cabins.size():
			if str(cabins[i].owner) == "":
				pick = i
				break
		if pick < 0:
			for i in cabins.size():
				if not str(cabins[i].owner) in present:
					pick = i
					break
		if pick < 0:
			continue
		cabins[pick] = _new_cabin(n)
		changed_any = true
	if changed_any:
		_changed()


## The cabin index that belongs to this name (-1 if none).
func cabin_of(owner: String) -> int:
	for i in cabins.size():
		if str(cabins[i].owner) == owner and owner != "":
			return i
	return -1


func owner_of(cabin: int) -> String:
	return str(cabins[cabin].owner) if cabin >= 0 and cabin < cabins.size() else ""


## True if this player may change this cabin's touches (it's theirs).
func can_change(cabin: int, player: Node) -> bool:
	return owner_of(cabin) != "" and owner_of(cabin) == name_of(player)


## The option index a cabin shows for a touch.
func touch(cabin: int, key: String) -> int:
	return int(cabins[cabin].get(key, 0)) if cabin >= 0 and cabin < cabins.size() else 0


func option_name(key: String, index: int) -> String:
	var opts: Array = TOUCHES[key][1]
	return str(opts[clampi(index, 0, opts.size() - 1)][0])


## Options of a touch this owner has unlocked (indexes).
func unlocked(key: String, owner: String) -> Array:
	var have := trophy_count(owner)
	var out: Array = []
	var opts: Array = TOUCHES[key][1]
	for i in opts.size():
		if have >= int(opts[i][1]):
			out.append(i)
	return out


## Host: the owner pressed E on a touch: the next unlocked option.
## Returns the new option's name ("" if nothing changed).
func cycle(cabin: int, key: String, player: Node) -> String:
	if not multiplayer.is_server() or not can_change(cabin, player) or not TOUCHES.has(key):
		return ""
	var owner := owner_of(cabin)
	var opts := unlocked(key, owner)
	var now := touch(cabin, key)
	var pos := opts.find(now)
	var next: int = opts[(pos + 1) % opts.size()] if pos >= 0 else opts[0]
	cabins[cabin][key] = next
	_changed()
	var locked: int = (TOUCHES[key][1] as Array).size() - opts.size()
	var text := "%s: %s" % [TOUCHES[key][0], option_name(key, next)]
	if locked > 0 and pos == opts.size() - 1:
		text += " (more to unlock with rescues)"
	Events.notify(text)
	return option_name(key, next)


# --- Trophies ----------------------------------------------------------------------

## Keepsakes earned by this name, newest first.
func trophies_of(owner: String) -> Array:
	var out: Array = []
	for i in range(trophies.size() - 1, -1, -1):
		if owner in (trophies[i].by as Array):
			out.append(trophies[i])
	return out


func trophy_count(owner: String) -> int:
	return trophies_of(owner).size()


## [shape, colour] of a species' keepsake.
static func keepsake_look(species_id: String) -> Array:
	var fam := CreatureFamilies.family_of(species_id)
	return KEEPSAKE.get(fam, KEEPSAKE.hopper)


## "puffin" for "Atlantic puffin" (as creatures call themselves).
static func short_name(species_id: String) -> String:
	return str(SpeciesDB.get_species(species_id).get("name", species_id)).split(" ")[-1].to_lower()


## "a puffin feather", "an acorn from the badger".
static func with_article(text: String) -> String:
	return ("an " if text.substr(0, 1) in ["a", "e", "i", "o", "u"] else "a ") + text


static func keepsake_name(species_id: String) -> String:
	var shape: String = keepsake_look(species_id)[0]
	var short := short_name(species_id)
	match shape:
		"feather":
			return "%s feather" % short
		"acorn":
			return "acorn from the %s" % short
		"pawprint":
			return "%s pawprint token" % short
		"shell", "moon", "star":
			return "%s %s" % [short, {"shell": "shell", "moon": "moon charm", "star": "star charm"}[shape]]
		"pinecone":
			return "pinecone from the %s" % short
	return "%s keepsake" % short


# --- Releases and friends (host) ------------------------------------------------------

## Host: an animal was set free at `spot`. Everyone nearby earns its keepsake,
## and it becomes a friend on its island. Returns the friend's id.
func on_release(species_id: String, spot: Vector3, player: Node, island_id: String) -> int:
	if not multiplayer.is_server():
		return 0
	var by: Array = []
	if player:
		by.append(name_of(player))
	for p in get_tree().get_nodes_in_group("player"):
		var n := name_of(p)
		if n not in by and (p as Node3D).global_position.distance_to(spot) <= SHARE_RADIUS:
			by.append(n)
	var day: int = GameClock.day
	trophies.append({"species": species_id, "day": day, "by": by})
	var id := _next_friend
	_next_friend += 1
	friends.append({"id": id, "species": species_id, "island": island_id,
		"at": [snappedf(spot.x, 0.01), snappedf(spot.y, 0.01), snappedf(spot.z, 0.01)], "day": day, "by": by})
	while friends.size() > MAX_FRIENDS:
		friends.pop_front()
	_changed()
	for p in get_tree().get_nodes_in_group("player"):
		if name_of(p) in by:
			_tell(p, "A keepsake for your cabin shelf: %s." % with_article(keepsake_name(species_id)))
	return id


## The friends who turn up on an island visit (most recent first).
func friends_on(island_id: String) -> Array:
	var out: Array = []
	for i in range(friends.size() - 1, -1, -1):
		if str(friends[i].island) == island_id:
			out.append(friends[i])
			if out.size() >= FRIENDS_PER_ISLAND:
				break
	return out


func friend(id: int) -> Dictionary:
	for f in friends:
		if int(f.id) == id:
			return f
	return {}


## Host: a friend just said hello to a player (CreatureBrain).
func on_greeted(animal: Node, player: Node) -> void:
	var f := friend(int(animal.get_meta("friend_id", 0)))
	if f.is_empty():
		return
	var short := short_name(str(f.species))
	var text: String
	if name_of(player) in (f.by as Array):
		text = "The %s you set free on day %d remembers you!" % [short, int(f.day)]
	else:
		var who: Array = f.by
		text = "The %s %s set free comes over to say hello." % [short, str(who[0]) if who.size() > 0 else "your crew"]
	_tell(player, text)


## A message for one player (in co-op only they see it).
func _tell(player: Node, text: String) -> void:
	var net := get_node_or_null("/root/Net")
	if net and net.is_online() and player:
		net.run_for_peer(player.get_multiplayer_authority(), func() -> void: Events.notify(text))
	else:
		Events.notify(text)


# --- Save and co-op ------------------------------------------------------------------

func _changed() -> void:
	changed.emit()
	var net := get_node_or_null("/root/Net")
	if net and net.is_online() and multiplayer.is_server():
		net.push_now()


func to_dict() -> Dictionary:
	return {"cabins": cabins.duplicate(true), "trophies": trophies.duplicate(true),
		"friends": friends.duplicate(true), "next_friend": _next_friend}


func from_dict(d: Dictionary) -> void:
	reset()
	var saved: Array = d.get("cabins", [])
	for i in mini(saved.size(), CABIN_COUNT):
		var c: Dictionary = saved[i]
		cabins[i].owner = str(c.get("owner", ""))
		for k in TOUCH_KEYS:
			cabins[i][k] = int(c.get(k, 0))
	for t in d.get("trophies", []):
		trophies.append({"species": str(t.species), "day": int(t.day), "by": (t.by as Array).duplicate()})
	for f in d.get("friends", []):
		friends.append({"id": int(f.id), "species": str(f.species), "island": str(f.island),
			"at": (f.at as Array).duplicate(), "day": int(f.day), "by": (f.by as Array).duplicate(),
			"nature": str(f.get("nature", ""))})
	_next_friend = int(d.get("next_friend", friends.size() + 1))
	changed.emit()


func _net_get() -> Variant:
	# Copies: Net compares with what it sent last time.
	return {"cabins": cabins.duplicate(true), "trophies": trophies.duplicate(true)}


func _net_set(v: Variant) -> void:
	if not (v is Dictionary):
		return
	var keep_friends := friends
	var keep_next := _next_friend
	from_dict(v)
	friends = keep_friends
	_next_friend = keep_next
