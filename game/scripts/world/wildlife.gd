extends Node
## Island wildlife and the field notebook (autoload "Wildlife").
##
## Every island is a set of zones (IslandsDB.ZONES), each home to groups of
## healthy wild animals: a few of each common species, fewer of the rare
## ones, and on some days a legendary one. They live their daily routine with
## the shared creature brain (wander, forage, nest, bathe, sleep at bedtime)
## and react to players and treats. Hurt animals (patients, spawned by the
## islands' own spawners) turn up among them, and you have to spot them.
##
## Watching (host, for every player):
##   - Seeing an animal close up for a moment discovers its species in the
##     archive (Archive.discover). Discovering every species completes the game.
##   - Stopping close by and watching while it forages, nests, bathes or
##     sleeps at its bedtime writes a field note about that need
##     (Archive.add_note), the same as finding a habitat clue. Not while
##     Wren still leads the first rescue.
##   - Only what a player is looking at counts: nothing while their panel or
##     mini-game is open, and the animal must be in front of their camera
##     (synced player.busy / look_yaw, so the host decides for every player).
##   - Seeing a hurt animal marks it "spotted": only then does the goal line
##     name it and the objective marker point at it.
##
## Populations exist only near players: they appear when someone comes within
## SPAWN_RANGE of an island and go away when everyone is past DESPAWN_RANGE.
## They are not saved; each day rolls which rare and legendary animals are out.
##
## Co-op: only the host spawns and watches. Clients get the list through the
## Net section "wildlife" and the animals' movement with the other loose
## creatures (Net._creature_motion).

signal discovered(species_id: String)
signal noted(species_id: String, need_id: String)

## How many animals per group, by rarity, and the chance a group is out today.
const COUNT := {"common": 4, "uncommon": 3, "rare": 2, "legendary": 1}
const PRESENT := {"common": 1.0, "uncommon": 1.0, "rare": 0.7, "legendary": 0.4}
## Big animals come in smaller groups.
const SIZE_CAP := {"small": 6, "medium": 4, "large": 2, "huge": 1}
const SPAWN_RANGE := 190.0
const DESPAWN_RANGE := 300.0
## Islands' centres are this far from their anchor (towards -z).
const ANCHOR_OFFSET := Vector3(0, 0, 80)
## Discovering: within this many metres, in plain view, for SIGHT_TIME seconds
## of one player looking (round 5 video review: was 1 s, too easy to get
## species for free).
const SIGHT_RANGE := 18.0
const SIGHT_TIME := 2.0
## SIGHT_RANGE times this per species size: small animals must be closer
## to make out (guesses, round 5 video review).
const SIGHT_SIZE := {"small": 0.6, "medium": 0.8, "large": 1.0, "huge": 1.2}
## Writing a field note: this close while it shows a need, for WATCH_TIME s,
## standing (nearly) still: slower than WATCH_STILL m/s (walking or creeping
## past doesn't count). Guesses (playtest round 3, B4).
const WATCH_RANGE := 11.0
const WATCH_TIME := 4.0
const WATCH_STILL := 1.5
## Watching means looking (playtest round 4, B7): nothing is seen or noted
## while that player has a panel or mini-game open (synced `busy`), and the
## animal must be within these many degrees of where the player's camera looks
## (synced `look_yaw`): SIGHT_CONE to discover it, WATCH_CONE to write a note.
## Within NOTICE_NEAR m an animal is seen whatever the view. Guesses.
## Round 7 video review: 75 found a seal pup while you looked at bones
## beside it; now it must be near the middle of the view.
const SIGHT_CONE := 40.0
const WATCH_CONE := 50.0
const NOTICE_NEAR := 3.0
## Binoculars (a tool upgrade) let you see and watch from further away.
const BINOCULAR_MULT := 1.8
## Wild groups (see CreatureNatures.SOCIAL): once a second the host looks for
## calm pairs of the same kind within SOCIAL_RANGE m of each other; each pair
## starts something together with this chance (times how keen they are).
const SOCIAL_RANGE := 8.0
const SOCIAL_CHANCE := 0.05
## Seconds each activity lasts once the two have met.
const SOCIAL_TIME := {"groom": Vector2(7.0, 10.0), "play": Vector2(6.0, 9.0), "squabble": Vector2(3.5, 5.0)}
## Who wins a squabble: the bolder nature (plus luck).
const BOLDNESS := {"grumpy": 1.0, "brave": 0.7, "greedy": 0.5, "playful": 0.3, "sleepy": 0.1, "shy": -0.3}

## False stops populations (tests that need an island to themselves).
var enabled: bool = true:
	set(v):
		enabled = v
		if not v:
			for id in _pops.keys():
				clear_population(id)
## island id -> Array of the animals spawned there (host).
var _pops: Dictionary = {}
var _pop_tick: float = 0.0
var _watch_tick: float = 0.0
## "peer:iid" -> seconds that player has looked at it; "peer:iid:setting" ->
## seconds watched. Kept per player, so two players looking together don't
## count double.
var _seen_t: Dictionary = {}
var _watch_t: Dictionary = {}
var _social_tick: float = 0.0
## "peer:kind" -> seconds a player has watched a group activity.
var _social_seen: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var net := get_node_or_null("/root/Net")
	if net:
		net.register_section("wildlife", _net_get, _net_set)


func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_in_group("world") else null


func _process(delta: float) -> void:
	var world := _world()
	if world == null:
		_pops.clear()
		return
	if not multiplayer.is_server():
		return
	_pop_tick -= delta
	if _pop_tick <= 0.0 and enabled:
		_pop_tick = 0.5
		_update_populations(world)
	_watch_tick -= delta
	if _watch_tick <= 0.0:
		_watch_tick = 0.25
		_watch(0.25)
	_social_tick -= delta
	if _social_tick <= 0.0:
		_social_tick = 1.0
		pair_up()


# --- Populations (host) -------------------------------------------------------------

## Each island's centre (from its anchor) by island id.
func island_centres() -> Dictionary:
	var out := {}
	for a in get_tree().get_nodes_in_group("anchor"):
		var anchor := a as Node3D
		if anchor and IslandsDB.ZONES.has(str(anchor.get("island_id"))):
			out[str(anchor.get("island_id"))] = anchor.global_position - ANCHOR_OFFSET
	return out


func _update_populations(world: Node) -> void:
	var players := get_tree().get_nodes_in_group("player")
	var centres := island_centres()
	for island_id in centres:
		var centre: Vector3 = centres[island_id]
		var near := INF
		for pl in players:
			near = minf(near, (pl as Node3D).global_position.distance_to(centre))
		var have := _pops.has(island_id)
		if not have and near < SPAWN_RANGE:
			_pops[island_id] = spawn_population(world, island_id, centre, _island_node(island_id))
		elif have and near > DESPAWN_RANGE:
			clear_population(island_id)
	for island_id in _pops.keys():
		_pops[island_id] = (_pops[island_id] as Array).filter(func(c): return is_instance_valid(c))


## The island node that owns an anchor (generated islands make their own
## anchor; hand-made ones keep theirs under "Anchors"), or null.
func _island_node(island_id: String) -> Node:
	for a in get_tree().get_nodes_in_group("anchor"):
		if str(a.get("island_id")) == island_id and a.get_parent() and str(a.get_parent().get("island_id")) == island_id:
			return a.get_parent()
	return null


## Spawns the island's animals now. Returns them. On islands with generated
## terrain, groups live in their zone's named area (IslandTerrain areas).
func spawn_population(world: Node, island_id: String, centre: Vector3, island: Node = null) -> Array:
	var out: Array = []
	var day: int = GameClock.day
	var terrain: Node = IslandTerrain.terrain_of(island) if island else null
	var areas: Dictionary = terrain.get_areas() if terrain else {}
	# Mended islands (Restoration) thrive: bigger groups, rare ones always out.
	# Legends live wild only once the crew has helped one home.
	var rest := get_node_or_null("/root/Restoration")
	var thriving: bool = rest != null and rest.is_thriving(island_id) and rest.patch_count(island_id) > 0
	for zone in IslandsDB.ZONES.get(island_id, []):
		for species_id in zone.species:
			var sp := SpeciesDB.get_species(species_id)
			var scene_path := str(sp.get("scene", ""))
			if scene_path == "" or not ResourceLoader.exists(scene_path):
				continue
			var rarity := str(sp.get("rarity", "common"))
			if rest != null and not rest.wild_allowed(species_id):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s/%s/%d" % [island_id, species_id, day])
			var sighted := _happenings_sighted(island_id, species_id)
			var present := float(PRESENT.get(rarity, 1.0))
			if thriving and rarity == "rare":
				present = 1.0
			if rng.randf() > present and not sighted:
				continue
			var count: int = mini(int(COUNT.get(rarity, 2)) + (1 if thriving else 0), int(SIZE_CAP.get(str(sp.get("size", "small")), 4)))
			# The group's home: somewhere in its zone, the same all day.
			var at: Vector2 = zone.at
			var r := float(zone.r)
			var home := centre + Vector3(at.x + rng.randf_range(-r, r) * 0.5, 0.0, at.y + rng.randf_range(-r, r) * 0.5)
			var swims: bool = CreatureFamilies.params(species_id).get("style", "") == "swim"
			var area := str(zone.get("area", ""))
			if areas.has(area):
				var home_l: Vector3 = terrain.random_point(area, rng)
				var spread := RandomNumberGenerator.new()
				spread.randomize()
				for i in count:
					var spot: Vector3 = terrain.to_global(home_l)
					# Members gather near the group's home, inside the area.
					for k in 6:
						var p: Vector3 = terrain.random_point(area, spread)
						if p.distance_to(home_l) < 7.0 + i * 1.5:
							spot = terrain.to_global(p)
							break
					var c2 := _make(world, species_id, scene_path, spot, island_id)
					c2.found_position = clear_of_hurt(terrain.to_global(home_l))
					out.append(c2)
				continue
			for i in count:
				var spot: Variant = ground_near(home, 4.0 + i, centre.y, swims)
				if spot == null:
					continue
				var c := _make(world, species_id, scene_path, spot, island_id)
				c.found_position = clear_of_hurt(ground_or(home, spot, centre.y, swims))
				out.append(c)
	out.append_array(spawn_friends(world, island_id, centre.y))
	return out


## Today's rare sighting (Happenings) is this species on this island.
func _happenings_sighted(island_id: String, species_id: String) -> bool:
	var hap := get_node_or_null("/root/Happenings")
	return hap != null and hap.is_sighted(island_id, species_id)


# --- Wild groups (host) -------------------------------------------------------------------

## Host: calm group mates near each other now and then do something together
## (groom, play, squabble). `chance` overrides SOCIAL_CHANCE (tests use 1.0).
## Returns how many pairs started.
func pair_up(chance: float = SOCIAL_CHANCE) -> int:
	var free: Array = []
	for c in animals():
		var b: Node = c.get("brain")
		if b and b.has_method("can_socialize") and b.can_socialize():
			free.append(c)
	free.shuffle()
	var used := {}
	var started := 0
	for a in free:
		if used.has(a):
			continue
		var mate: Node3D = null
		var best := SOCIAL_RANGE
		for b in free:
			if b == a or used.has(b) or str(b.get("species_id")) != str(a.get("species_id")):
				continue
			var d := (a as Node3D).global_position.distance_to((b as Node3D).global_position)
			if d < best and absf((a as Node3D).global_position.y - (b as Node3D).global_position.y) < 2.0:
				mate = b
				best = d
		if mate == null:
			continue
		var kind := _pick_activity(a, mate, chance)
		if kind == "":
			continue
		used[a] = true
		used[mate] = true
		start_pair(a, mate, kind)
		started += 1
	return started


## Which activity a pair starts ("" = nothing this time).
func _pick_activity(a: Node, b: Node, chance: float) -> String:
	var fam := CreatureFamilies.family_of(str(a.get("species_id")))
	var weights := {}
	var total := 0.0
	for act in CreatureNatures.ACTIVITIES:
		var w := (CreatureNatures.social_weight(fam, str(a.get("nature")), act) \
			+ CreatureNatures.social_weight(fam, str(b.get("nature")), act)) * 0.5
		if w > 0.0:
			weights[act] = w
			total += w
	if total <= 0.0 or randf() >= chance * minf(total, 2.5):
		return ""
	var roll := randf() * total
	for act in weights:
		roll -= float(weights[act])
		if roll <= 0.0:
			return act
	return str(weights.keys()[0])


## Host: starts `kind` for two animals (a waits, b walks over).
func start_pair(a: Node3D, b: Node3D, kind: String) -> void:
	var span: Vector2 = SOCIAL_TIME.get(kind, Vector2(6.0, 8.0))
	var secs := randf_range(span.x, span.y)
	var a_bold := float(BOLDNESS.get(str(a.get("nature")), 0.0)) + randf()
	var b_bold := float(BOLDNESS.get(str(b.get("nature")), 0.0)) + randf()
	a.brain.start_social(kind, b, 0, secs, a_bold < b_bold)
	b.brain.start_social(kind, a, 1, secs, b_bold <= a_bold)


## Round 8 (B1): healthy animals keep this far from a hurt creature nobody
## has helped yet, so the patient is easy to pick out.
const HURT_CLEAR := 14.0


## `spot` pushed out of the clear zone around any unaided hurt creature.
func clear_of_hurt(spot: Vector3) -> Vector3:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.get("wild_healthy") == true or bool(c.get("aided")) or int(c.get("state")) != 0:
			continue
		if str(c.get("injury")) == "" or c.get("carrier") != null:
			continue
		var from: Vector3 = (c as Node3D).global_position
		var away := Vector3(spot.x - from.x, 0.0, spot.z - from.z)
		if away.length() >= HURT_CLEAR:
			continue
		if away.length() < 0.1:
			away = Vector3.RIGHT
		# Try the straight-out direction first, then turn round it, for ground.
		for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]:
			var moved: Vector3 = from + away.normalized().rotated(Vector3.UP, turn) * (HURT_CLEAR + 1.0)
			var g: Variant = ground_at(moved, spot.y - 3.0, false)
			if g != null:
				return g as Vector3
	return spot


func _make(world: Node, species_id: String, scene_path: String, spot: Vector3, island_id: String) -> Node3D:
	spot = clear_of_hurt(spot)
	var c: Node3D = (load(scene_path) as PackedScene).instantiate()
	c.set("wild_healthy", true)
	c.set_meta("wild_island", island_id)
	c.name = "Wild_%s" % species_id
	world.add_child(c, true)
	c.global_position = spot
	c.rotation.y = randf() * TAU
	return c


## Host: a patient was set free at `spot`. It stays in the world as a healthy
## wild animal and heads back to a group of its kind on that island (or makes
## its home right there), so everyone sees it go home. Returns the animal, or
## null when it can't be placed (tests with Wildlife off, no world).
func add_released(species_id: String, scene_path: String, spot: Vector3) -> Node3D:
	var world := _world()
	if world == null or not enabled or scene_path == "" or not ResourceLoader.exists(scene_path):
		return null
	var island_id := island_at(spot)
	var home := spot
	var best := INF
	for c in animals():
		if str(c.get("species_id")) == species_id and (c as Node3D).global_position.distance_to(spot) < best:
			best = (c as Node3D).global_position.distance_to(spot)
			home = c.get("found_position")
	var animal := _make(world, species_id, scene_path, spot, island_id)
	animal.found_position = home
	animal.set_meta("released", true)
	if island_id != "":
		if not _pops.has(island_id):
			_pops[island_id] = []
		(_pops[island_id] as Array).append(animal)
	return animal


## The island whose centre is nearest to a point ("" when there are none).
func island_at(spot: Vector3) -> String:
	var centres := island_centres()
	var island_id := ""
	for id in centres:
		if island_id == "" or (centres[id] as Vector3).distance_to(spot) < (centres[island_id] as Vector3).distance_to(spot):
			island_id = id
	return island_id


## Host: the animals the crew set free on this island come back for each
## visit (Keepsakes.friends_on), near where they were let go. They know you.
func spawn_friends(world: Node, island_id: String, base_y: float = 0.0) -> Array:
	var out: Array = []
	var keepsakes := get_node_or_null("/root/Keepsakes")
	if keepsakes == null:
		return out
	for f in keepsakes.friends_on(island_id):
		var sp := SpeciesDB.get_species(str(f.species))
		var scene_path := str(sp.get("scene", ""))
		if scene_path == "" or not ResourceLoader.exists(scene_path):
			continue
		var at := Vector3(float(f.at[0]), float(f.at[1]), float(f.at[2]))
		var swims: bool = CreatureFamilies.params(str(f.species)).get("style", "") == "swim"
		var spot: Variant = ground_near(at, 5.0, base_y, swims)
		var c := _make(world, str(f.species), scene_path, spot if spot != null else at + Vector3.UP * 0.2, island_id)
		c.found_position = at
		c.set_meta("friend_id", int(f.id))
		if str(f.get("nature", "")) != "":
			c.nature = str(f.nature)
		c.name = "Friend_%s" % str(f.species)
		out.append(c)
	return out


func clear_population(island_id: String) -> void:
	for c in _pops.get(island_id, []):
		if is_instance_valid(c):
			c.remove_from_group("wildlife")
			c.queue_free()
	_pops.erase(island_id)


## All healthy wild animals around now (host and clients).
func animals() -> Array:
	return get_tree().get_nodes_in_group("wildlife")


## Ground to stand on within `radius` of `around` (a few tries), or null.
func ground_near(around: Vector3, radius: float, base_y: float, swims: bool) -> Variant:
	for i in 10:
		var ang := randf() * TAU
		var d := radius * sqrt(randf())
		var pt := around + Vector3(sin(ang) * d, 0.0, cos(ang) * d)
		var g: Variant = ground_at(pt, base_y, swims)
		if g != null:
			return g
	return null


func ground_or(pt: Vector3, fallback: Vector3, base_y: float, swims: bool) -> Vector3:
	var g: Variant = ground_at(pt, base_y, swims)
	return g if g != null else fallback


## The ground under a point (searching from well above the island), or null
## for open sea, cliffs too steep to stand on and (unless it swims) water.
func ground_at(pt: Vector3, base_y: float, swims: bool) -> Variant:
	var world := _world()
	if world == null or not (world is Node3D):
		return null
	var space := (world as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(pt.x, base_y + 60.0, pt.z), Vector3(pt.x, base_y - 8.0, pt.z))
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var col: Object = hit.collider
	if col is Node and ((col as Node).is_in_group("player") or (col as Node).is_in_group("creature") \
			or (col as Node).is_in_group("wildlife") or (col as Node).is_in_group("ship")):
		return null
	var p: Vector3 = hit.position
	if (hit.normal as Vector3).y < 0.6:
		return null
	if p.y < base_y + 0.1 and not swims:
		return null
	return p


# --- Watching (host) ------------------------------------------------------------------

func _watch(dt: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var far := BINOCULAR_MULT if Progress.is_built("binoculars") else 1.0
	# While Wren walks the first rescue, notes wait: learning needs is for after.
	var notes_ok := not _opening_leads()
	var seen_now := {}
	var watched_now := {}
	var subjects: Array = animals() + get_tree().get_nodes_in_group("creature")
	for c in subjects:
		var animal := c as Node3D
		if animal == null or not animal.is_inside_tree() or not animal.has_method("is_loose") or not animal.is_loose():
			continue
		var sid := str(animal.get("species_id"))
		# Wren's opening: nothing is found while she greets and leads, and the
		# hurt animal she leads you to is the first species you find.
		if _opening_holds(sid):
			continue
		var brain: Node = animal.get("brain")
		var setting: String = brain.call("showing_need") if brain and brain.has_method("showing_need") else ""
		var size_mult := sight_size_mult(sid)
		var iid := animal.get_instance_id()
		for pl in players:
			var player := pl as Node3D
			var d := player.global_position.distance_to(animal.global_position)
			# At night you can't make animals out from as far (a lantern helps).
			var night := _sight_mult(player)
			if _busy(player):
				continue  # a panel or mini-game is open: not looking about
			var off := _view_angle(player, animal)
			if d > NOTICE_NEAR and off > SIGHT_CONE:
				continue
			if d > maxf(NOTICE_NEAR, SIGHT_RANGE * far * night * size_mult) or not _in_view(player, animal):
				continue
			var pkey := "%d:%d" % [player.get_multiplayer_authority(), iid]
			seen_now[pkey] = true
			_seen_t[pkey] = float(_seen_t.get(pkey, 0.0)) + dt
			if float(_seen_t[pkey]) >= SIGHT_TIME:
				_on_seen(animal, sid)
			var still := _is_still(player) and off <= WATCH_CONE
			if notes_ok and still:
				_watch_social(player, animal, d, far, dt)
			if notes_ok and still and setting != "" and d <= WATCH_RANGE * far * maxf(night, 0.7):
				var key := "%s:%s" % [pkey, setting]
				watched_now[key] = true
				_watch_t[key] = float(_watch_t.get(key, 0.0)) + dt
				if float(_watch_t[key]) >= WATCH_TIME:
					_on_watched(animal, sid, setting)
					_watch_t[key] = -INF  # once per player, animal and need
	# Forget what nobody is looking at any more (watching must be in one go).
	for k in _seen_t.keys():
		if not seen_now.has(k):
			_seen_t.erase(k)
	for k in _watch_t.keys():
		if not watched_now.has(k) and float(_watch_t[k]) > -1.0:
			_watch_t.erase(k)


## This player has a panel or mini-game open on their machine (synced).
func _busy(player: Node3D) -> bool:
	return bool(player.get("busy"))


## Degrees between where the player's camera looks (synced look_yaw) and the
## animal; 0 for players without one.
func _view_angle(player: Node3D, animal: Node3D) -> float:
	if not player.has_method("look_dir"):
		return 0.0
	var to := animal.global_position - player.global_position
	to.y = 0.0
	if to.length() < 0.01:
		return 0.0
	return rad_to_deg((player.call("look_dir") as Vector3).angle_to(to.normalized()))


## Standing (nearly) still: watching, not walking past.
func _is_still(player: Node3D) -> bool:
	var v: Variant = player.get("velocity")
	if not v is Vector3:
		return true
	var flat := Vector3((v as Vector3).x, 0.0, (v as Vector3).z)
	return flat.length() < WATCH_STILL


## SIGHT_RANGE multiplier for this species' size (SIGHT_SIZE).
static func sight_size_mult(species_id: String) -> float:
	var size := str(SpeciesDB.get_species(species_id).get("size", "small"))
	return float(SIGHT_SIZE.get(size, 1.0))


## True while Wren's opening holds sightings of this species back
## (Tutorial.discovery_held).
func _opening_holds(species_id: String) -> bool:
	var tut := get_node_or_null("/root/Tutorial")
	return tut != null and tut.has_method("discovery_held") and bool(tut.discovery_held(species_id))


## True while Wren's guided opening is still leading (before her goodbye).
func _opening_leads() -> bool:
	var tut := get_node_or_null("/root/Tutorial")
	return tut != null and tut.has_method("guide_leading") and bool(tut.guide_leading())


## A player watching two wild animals groom, play or squabble for a moment
## earns "Nature Watcher" (once per player and kind per session).
func _watch_social(player: Node3D, animal: Node3D, d: float, far: float, dt: float) -> void:
	var brain: Node = animal.get("brain")
	if brain == null or not bool(brain.get("social_on")) or d > WATCH_RANGE * far:
		return
	var kind := str(brain.get("social_kind"))
	if kind not in CreatureNatures.ACTIVITIES:
		return
	var key := "%d:%s" % [player.get_multiplayer_authority(), kind]
	var t := float(_social_seen.get(key, 0.0))
	if t < 0.0:
		return
	t += dt
	_social_seen[key] = t
	if t >= WATCH_TIME:
		_social_seen[key] = -1.0
		var ach := get_node_or_null("/root/Achievements")
		if ach:
			ach.award("nature_watcher", player)
			if kind == "squabble":
				ach.award("ruffled_feathers", player)


func _sight_mult(player: Node) -> float:
	var hap := get_node_or_null("/root/Happenings")
	return hap.sight_mult(player) if hap else 1.0


## A clear line from the player's eyes to the animal.
func _in_view(player: Node3D, animal: Node3D) -> bool:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.5, animal.global_position + Vector3.UP * 0.35)
	var excl: Array[RID] = []
	for n in [player, animal]:
		if n is CollisionObject3D:
			excl.append((n as CollisionObject3D).get_rid())
	q.exclude = excl
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return true
	var col: Object = hit.collider
	# Other animals and players don't block the view.
	return col is Node and ((col as Node).is_in_group("wildlife") or (col as Node).is_in_group("creature") \
		or (col as Node).is_in_group("player"))


func _on_seen(animal: Node3D, sid: String) -> void:
	if not animal.has_meta("spotted"):
		animal.set_meta("spotted", true)
		if animal.is_in_group("creature") and int(animal.get("state")) == 0 and not bool(animal.get("registered")):
			# The case's own words ("That puffin is covered in oil!").
			var line := str(InjuryDB.get_case(str(animal.get("injury"))).get("spotted", "That %s looks hurt!"))
			Events.notify(line % animal.call("species_short_name"))
	if Archive.discover(sid):
		var sp := SpeciesDB.get_species(sid)
		var total := SpeciesDB.all_ids().size()
		# Round 6 video review: no stamp or stinger while Wren walks the first
		# rescue; it still goes in the notebook.
		var quiet := not get_tree().get_nodes_in_group("wren_guide").is_empty()
		if not quiet:
			Events.notify("New species discovered: %s! (%d of %d in your notebook)" % [sp.get("name", sid), Archive.discovered_count(), total])
			InteractFX.float_text(animal, "New species!")
		var audio := get_node_or_null("/root/Audio")
		if audio:
			if audio.has_method("play_stinger") and not quiet:
				audio.play_stinger("discovery")
			audio.play_creature_call(sid, animal.global_position)
		discovered.emit(sid)
		Progress.check_milestones()


func _on_watched(animal: Node3D, sid: String, setting: String) -> void:
	for need_id in SpeciesDB.need_ids(sid):
		var need := SpeciesDB.need(sid, need_id)
		if str(need.get("setting", "")) != setting:
			continue
		if Archive.add_note(sid, need_id):
			var text := str(need.get("clue", ""))
			if text == "":
				text = str(need.get("archive", ""))
			Events.notify("Field note, %s (%s): %s" % [animal.call("species_short_name"), str(need.get("label", need_id)).to_lower(), text])
			InteractFX.float_text(animal, "Noted!")
			noted.emit(sid, need_id)
		return


## True once some player has seen this (hurt) animal up close.
static func is_spotted(animal: Node) -> bool:
	return animal != null and animal.has_meta("spotted")


# --- Co-op ---------------------------------------------------------------------------

func _net_get() -> Variant:
	var net := get_node_or_null("/root/Net")
	var out: Array = []
	for c in animals():
		out.append([net.call("_net_id", c), str(c.get("species_id")), (c as Node).scene_file_path,
			net.call("_vec", c.get("found_position")), str(c.get_meta("wild_island", "")), str(c.get("nature"))])
	return out


func _net_set(v: Variant) -> void:
	var world := _world()
	if world == null:
		return
	var net := get_node_or_null("/root/Net")
	var mine := {}
	for c in animals():
		if c.has_meta("net_id"):
			mine[int(c.get_meta("net_id"))] = c
		else:
			c.remove_from_group("wildlife")
			c.queue_free()
	var keep := {}
	for r in v:
		var rec: Array = r
		var id := int(rec[0])
		keep[id] = true
		if mine.has(id) and is_instance_valid(mine[id]):
			if rec.size() > 5 and str(mine[id].get("nature")) != str(rec[5]):
				mine[id].nature = str(rec[5])
			continue
		var scene_path := str(rec[2])
		if scene_path == "" or not ResourceLoader.exists(scene_path):
			continue
		var home: Vector3 = net.call("_unvec", rec[3])
		var c := _make(world, str(rec[1]), scene_path, home, str(rec[4]))
		c.set_meta("net_id", id)
		c.found_position = home
		if rec.size() > 5:
			c.nature = str(rec[5])
	for id in mine:
		if not keep.has(id) and is_instance_valid(mine[id]):
			mine[id].remove_from_group("wildlife")
			mine[id].queue_free()
