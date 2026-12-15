extends Node
## Mending damaged island habitats, and the legendary creatures that come back
## to thriving islands (autoload "Restoration"; design in
## "Pelicarn legends and restoration.md", data in RestoreDB).
##
## Patches (RestoreDB.SITES): "wreckage" pieces are care items of kind "junk"
## carried to the salvage crate at the landing (RestorePost); "trampled" patches
## have holes to plant "seedling" care items in (from the same post);
## "blocked" water has a trunk or rockfall heaved aside with E.
## When every patch of an island is mended the island "thrives": Wildlife
## puts one more animal in each group, its rare animals are out every day,
## and its legends (RestoreDB.LEGENDS) start leaving signs.
##
## Legends: signs -> tangled (after SIGNS_TO_REVEAL signs the legend is a hurt
## creature caught in wreckage, held in place: `brain.held`) -> calmed by the
## whole crew near it -> snags cut with the right tool -> freed (caught and
## cared for as usual) -> home (released; healthy ones live on the island).
##
## Building: when a player comes near an island the host works out where its
## patches, post and legend signs go (`_geo`), then every machine builds the
## same nodes under the world's "Restoration" node from that (clients get it in
## the Net section "restoration"). Interactions go through RestoreSpot nodes,
## which call back here; on a client they reach the host via
## Net.request_interact like everything else.

signal site_mended(site_id: String)
signal island_thriving(island_id: String)
signal legend_freed(species_id: String)

const SiteScript := preload("res://scripts/world/restore_site.gd")
const PostScript := preload("res://scripts/world/restore_post.gd")
const LegendScript := preload("res://scripts/world/legend_site.gd")
const HideScript := preload("res://scripts/world/bird_hide.gd")
## Keep a bird hide this far (m) from the salvage post, spawn spots, anything
## you press E on, and the landing (content plan feature 2).
const HIDE_CLEAR := 6.0
const HIDE_LANDING_CLEAR := 10.0
const CareItemScript := preload("res://scripts/care/care_item.gd")

## Patches are worked out and built when a player is this close to an island.
const BUILD_RANGE := 230.0
const ANCHOR_OFFSET := Vector3(0, 0, 80)
## Heaves by two players this close together in time count as "together".
const TOGETHER_TIME := 1.5

## site id -> {done, hauled, planted (bitmask), heave}
var sites: Dictionary = {}
## species id -> {stage, signs (bitmask), snags (bitmask), cuts [n, n, n]}
## stage: "dormant", "signs", "tangled", "freed", "home"
var legends: Dictionary = {}
## Islands the crew has set foot near (so the map can show their patches).
var visited: Array = []
## Runtime only: island id -> geometry (positions), species id -> calm 0..1,
## species id -> calm ring open (latched until it empties).
var _geo: Dictionary = {}
var calm: Dictionary = {}
var calm_open: Dictionary = {}
var _tick: float = 0.0
var _last_heave: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	reset()
	var net := get_node_or_null("/root/Net")
	if net:
		net.register_section("restoration", _net_get, _net_set)


func reset() -> void:
	sites = {}
	for id in RestoreDB.all_site_ids():
		sites[id] = {"done": false, "hauled": 0, "planted": 0, "heave": 0.0}
	legends = {}
	for sid in RestoreDB.LEGENDS:
		legends[sid] = {"stage": "dormant", "signs": 0, "snags": 0, "cuts": [0, 0, 0]}
	visited = []
	_geo = {}
	calm = {}
	calm_open = {}
	_last_heave = {}
	var root := _root(false)
	if root:
		for c in root.get_children():
			c.queue_free()


# --- Questions anyone can ask ------------------------------------------------------

func is_mended(site_id: String) -> bool:
	return bool(sites.get(site_id, {}).get("done", false))


func mended_count(island_id: String) -> int:
	return RestoreDB.sites_of(island_id).filter(func(s): return is_mended(s.id)).size()


func patch_count(island_id: String) -> int:
	return RestoreDB.sites_of(island_id).size()


## True once every damaged patch of the island is mended (or it had none).
func is_thriving(island_id: String) -> bool:
	return mended_count(island_id) == patch_count(island_id)


func thriving_count() -> int:
	return RestoreDB.SITES.keys().filter(func(i): return is_thriving(i)).size()


func mended_total() -> int:
	return sites.keys().filter(func(id): return is_mended(id)).size()


func legend_stage(species_id: String) -> String:
	return str(legends.get(species_id, {}).get("stage", "dormant"))


## Freed from its snags at some point (freed or already home).
func legends_freed() -> int:
	return legends.keys().filter(func(s): return legend_stage(s) in ["freed", "home"]).size()


## Healthy ones of this legend may live on its island (it was helped home).
func legend_home(species_id: String) -> bool:
	return legend_stage(species_id) == "home"


## Wildlife: may this species turn up in the wild today? Legends only after
## the crew brought one home.
func wild_allowed(species_id: String) -> bool:
	return not RestoreDB.is_legend(species_id) or legend_home(species_id)


func signs_found(species_id: String) -> int:
	var mask := int(legends.get(species_id, {}).get("signs", 0))
	var n := 0
	for i in 3:
		if mask & (1 << i):
			n += 1
	return n


func snags_left(species_id: String) -> int:
	var mask := int(legends.get(species_id, {}).get("snags", 0))
	var n := 0
	for i in RestoreDB.SNAGS:
		if not (mask & (1 << i)):
			n += 1
	return n


## "Mended 1 of 2" for the map ("" for islands not visited or without patches).
func island_line(island_id: String) -> String:
	var total := patch_count(island_id)
	if total == 0 or not (island_id in visited or mended_count(island_id) > 0):
		return ""
	if is_thriving(island_id):
		return "Habitat: thriving"
	return "Habitat: %d of %d damaged patches mended" % [mended_count(island_id), total]


# --- Host: building near players ----------------------------------------------------

func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_in_group("world") else null


func _root(make: bool = true) -> Node3D:
	var world := _world()
	if world == null:
		return null
	var r := world.get_node_or_null("Restoration") as Node3D
	if r == null and make:
		r = Node3D.new()
		r.name = "Restoration"
		world.add_child(r)
	return r


func _process(delta: float) -> void:
	var world := _world()
	if world == null:
		_geo.clear()
		return
	if multiplayer.is_server():
		_decay_heaves(delta)
		_update_calm(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if multiplayer.is_server():
		_build_near_players()
		_keep_legends()


func _centres() -> Dictionary:
	var out := {}
	for a in get_tree().get_nodes_in_group("anchor"):
		var id := str(a.get("island_id"))
		if RestoreDB.SITES.has(id) or not RestoreDB.legends_of(id).is_empty():
			out[id] = (a as Node3D).global_position - ANCHOR_OFFSET
	return out


func _build_near_players() -> void:
	var centres := _centres()
	for island_id in centres:
		if _geo.has(island_id):
			continue
		var near := INF
		for pl in get_tree().get_nodes_in_group("player"):
			near = minf(near, (pl as Node3D).global_position.distance_to(centres[island_id]))
		if near > BUILD_RANGE:
			continue
		var geo := _work_out(island_id, centres[island_id])
		if geo.is_empty():
			continue
		_geo[island_id] = geo
		if island_id not in visited:
			visited.append(island_id)
		_build_island(island_id)
		_spawn_pieces(island_id)
		_push()


## Host: where an island's post, patches and legend signs go (global points).
func _work_out(island_id: String, centre: Vector3) -> Dictionary:
	var island := _island_node(island_id)
	var terrain: Node3D = IslandTerrain.terrain_of(island) if island else null
	var areas: Dictionary = terrain.call("get_areas") if terrain else {}
	var geo := {"post": null, "sites": {}, "legends": {}}
	# The salvage crate and seedling basket at the landing.
	if areas.has("Landing"):
		var land: Dictionary = areas.Landing
		geo.post = _vec(terrain.to_global(terrain.call("random_point", "Landing", _rng(island_id + "/post"))))
		if (land.global as Vector3).distance_to(_unvec(geo.post)) > 14.0:
			geo.post = _vec(land.global)
	else:
		for k in 12:
			var g: Variant = _ground(centre + Vector3(7.0, 0, 38.0 - k * 3.0), centre.y, 2.0)
			if g != null:
				geo.post = _vec(g)
				break
	if geo.post == null:
		return {}
	for s in RestoreDB.sites_of(island_id):
		var rng := _rng(str(s.id))
		var c: Variant = null
		if terrain and areas.has(str(s.get("area", ""))):
			c = terrain.to_global(terrain.call("random_point", s.area, rng))
		else:
			var at: Vector2 = s.at
			c = _ground(centre + Vector3(at.x, 0, at.y), centre.y, 6.0)
		if c == null:
			continue
		var spots: Array = []
		var count: int = RestoreDB.PIECES if s.kind == "wreckage" else (RestoreDB.HOLES if s.kind == "trampled" else 1)
		for i in count:
			var ang := TAU * (float(i) + rng.randf() * 0.5) / count
			var d := 0.0 if s.kind == "blocked" else rng.randf_range(2.0, 4.5)
			var g: Variant = _ground((c as Vector3) + Vector3(sin(ang) * d, 0, cos(ang) * d), centre.y, 1.5)
			spots.append(_vec(g if g != null else c))
		geo.sites[s.id] = {"c": _vec(c), "spots": spots}
	for sid in RestoreDB.legends_of(island_id):
		var rng := _rng(sid)
		var zone := IslandsDB.zone_of(island_id, sid)
		var home: Variant = null
		if terrain and areas.has(str(zone.get("area", ""))):
			home = terrain.to_global(terrain.call("random_point", zone.area, rng))
		elif not zone.is_empty():
			var at: Vector2 = zone.at
			home = _ground(centre + Vector3(at.x, 0, at.y), centre.y, 6.0)
		if home == null:
			continue
		# Signs lie in other parts of the island: you have to look around.
		var names: Array = areas.keys().filter(func(n): return n != "Landing" and n != str(zone.get("area", "")))
		var signs: Array = []
		for i in 3:
			var p: Variant = null
			if terrain and not names.is_empty():
				var pick: String = names[rng.randi_range(0, names.size() - 1)]
				names.erase(pick)
				p = terrain.to_global(terrain.call("random_point", pick, rng))
			else:
				var ang := rng.randf() * TAU
				p = _ground(centre + Vector3(sin(ang) * 22.0, 0, cos(ang) * 22.0), centre.y, 8.0)
			signs.append(_vec(p if p != null else home))
		geo.legends[sid] = {"home": _vec(home), "signs": signs}
	var hides := {}
	for s in RestoreDB.sites_of(island_id):
		if RestoreDB.HIDES.has(s.id) and geo.sites.has(s.id):
			var h: Variant = _hide_spot(island_id, str(s.id), centre, geo)
			if h != null:
				hides[s.id] = h
	geo["hides"] = hides
	return geo


## Host: where a site's bird hide stands ({at, yaw}: the screen's front faces
## the zone's middle), clear of the post, wreckage spots, spawn spots, things
## you press E on and the landing; or null when no spot is free.
func _hide_spot(island_id: String, site_id: String, centre: Vector3, geo: Dictionary) -> Variant:
	var info: Dictionary = RestoreDB.HIDES[site_id]
	var zone := {}
	for z in IslandsDB.ZONES.get(island_id, []):
		if str(z.get("name", "")) == str(info.zone):
			zone = z
	var mid: Vector3 = _unvec(geo.sites[site_id].c)
	if not zone.is_empty() and zone.has("at"):
		var g0: Variant = _ground(centre + Vector3(zone.at.x, 0, zone.at.y), centre.y, 4.0)
		if g0 != null:
			mid = g0
	var avoid: Array = []  # [point, radius]
	if geo.post != null:
		avoid.append([_unvec(geo.post), HIDE_CLEAR])
	for sp in geo.sites[site_id].spots:
		avoid.append([_unvec(sp), 2.5])
	for a in get_tree().get_nodes_in_group("anchor"):
		avoid.append([(a as Node3D).global_position - ANCHOR_OFFSET * 0.5, HIDE_LANDING_CLEAR])
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Node3D and (n as Node3D).global_position.distance_to(mid) < 40.0:
			avoid.append([(n as Node3D).global_position, HIDE_CLEAR * 0.7])
	for m in get_tree().current_scene.find_children("*", "Marker3D", true, false) if get_tree().current_scene else []:
		if m.get_parent() and m.get_parent().get("creature_scene") != null:
			avoid.append([(m as Node3D).global_position, HIDE_CLEAR])
	var best: Variant = null
	var best_score := -INF
	var dist: float = float(info.get("dist", 8.5))
	for k in 16:
		var ang := TAU * k / 16.0
		var g: Variant = _ground(mid + Vector3(sin(ang), 0, cos(ang)) * dist, centre.y, 1.0)
		if g == null or (g as Vector3).y < 0.4 or absf((g as Vector3).y - mid.y) > 2.5:
			continue
		var clear := INF
		for av in avoid:
			var d: float = Vector2((g as Vector3).x - av[0].x, (g as Vector3).z - av[0].z).length() - float(av[1])
			clear = minf(clear, d)
		if clear < 0.0:
			continue
		# Prefer the landward side (looking out over the beach) and room around.
		var inland := -Vector2(sin(ang), cos(ang)).dot(Vector2(mid.x - centre.x, mid.z - centre.z).normalized())
		var score := minf(clear, 6.0) + inland * 2.0
		if score > best_score:
			best_score = score
			var to_mid := mid - (g as Vector3)
			best = {"at": _vec(g), "yaw": atan2(to_mid.x, to_mid.z)}
	return best


func _rng(key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("restore/" + key)
	return r


func _island_node(island_id: String) -> Node:
	for a in get_tree().get_nodes_in_group("anchor"):
		if str(a.get("island_id")) == island_id and a.get_parent() and str(a.get_parent().get("island_id")) == island_id:
			return a.get_parent()
	return null


## Solid ground near a point (searching from above), or null.
func _ground(around: Vector3, base_y: float, radius: float) -> Variant:
	var wild := get_node_or_null("/root/Wildlife")
	if wild == null:
		return null
	var g: Variant = wild.ground_at(around, base_y, false)
	if g != null:
		return g
	return wild.ground_near(around, radius, base_y, false)


## Every machine: make the nodes of an island from its geometry.
func _build_island(island_id: String) -> void:
	var root := _root()
	var geo: Dictionary = _geo.get(island_id, {})
	if root == null or geo.is_empty():
		return
	var post_name := "Post_" + island_id
	if geo.post != null and not root.has_node(post_name):
		var post: Node3D = PostScript.new()
		post.name = post_name
		post.island_id = island_id
		root.add_child(post)
		post.global_position = _unvec(geo.post)
	for site_id in geo.sites:
		var node_name := "Site_" + str(site_id)
		if root.has_node(node_name):
			continue
		var g: Dictionary = geo.sites[site_id]
		var site: Node3D = SiteScript.new()
		site.name = node_name
		site.site_id = site_id
		site.spots = (g.spots as Array).map(func(v): return _unvec(v))
		root.add_child(site)
		site.global_position = _unvec(g.c)
	for site_id in geo.get("hides", {}):
		var node_name := "Hide_" + str(site_id)
		if root.has_node(node_name):
			continue
		var h: Dictionary = geo.hides[site_id]
		var hide: Node3D = HideScript.new()
		hide.name = node_name
		hide.site_id = site_id
		root.add_child(hide)
		hide.global_position = _unvec(h.at)
		hide.global_rotation = Vector3(0, float(h.yaw), 0)
	for sid in geo.legends:
		var node_name := "Legend_" + str(sid)
		if root.has_node(node_name):
			continue
		var g: Dictionary = geo.legends[sid]
		var leg: Node3D = LegendScript.new()
		leg.name = node_name
		leg.species_id = sid
		leg.sign_spots = (g.signs as Array).map(func(v): return _unvec(v))
		root.add_child(leg)
		leg.global_position = _unvec(g.home)


## Host: wreckage pieces still out there (not yet in the crate), placed once
## per session; a piece left somewhere else stays where it was put.
func _spawn_pieces(island_id: String) -> void:
	var world := _world()
	var geo: Dictionary = _geo.get(island_id, {})
	for s in RestoreDB.sites_of(island_id):
		if s.kind != "wreckage" or is_mended(s.id) or not geo.sites.has(s.id):
			continue
		var out_there := 0
		for it in get_tree().get_nodes_in_group("care_item"):
			if it.get("kind") == "junk" and it.call("junk_site") == s.id:
				out_there += 1
		var left: int = RestoreDB.PIECES - int(sites[s.id].hauled) - out_there
		var spots: Array = geo.sites[s.id].spots
		var looks: Array = s.get("look", ["crate"])
		for i in left:
			var k: int = (int(sites[s.id].hauled) + out_there + i) % spots.size()
			var item: Node3D = CareItemScript.make("junk", "%s|%s" % [s.id, looks[k % looks.size()]])
			world.add_child(item)
			item.global_position = _unvec(spots[k]) + Vector3.UP * 0.05
			item.rotation.y = float(k) * 1.7


# --- Host: patches -------------------------------------------------------------------

## A player at the island's post with a piece of wreckage in their hands.
func deliver_junk(player: Node3D, item: Node3D) -> void:
	if not multiplayer.is_server() or item == null:
		return
	var site_id: String = item.call("junk_site")
	var what: String = item.call("describe")
	item.call("consume")
	if not sites.has(site_id) or is_mended(site_id):
		Events.notify("Into the salvage crate it goes.")
		return
	sites[site_id].hauled = int(sites[site_id].hauled) + 1
	var n := int(sites[site_id].hauled)
	if n % RestoreDB.SUPPLY_PER_PIECES == 0:
		Progress.add_supplies(1)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("putdown", player.global_position)
	if n >= RestoreDB.PIECES:
		_mend(site_id, player)
	else:
		Events.notify("The %s goes in the salvage crate (%d of %d from %s)." % [what, n, RestoreDB.PIECES, RestoreDB.site(site_id).name])
	_push()


## A player at the post with empty hands: a seedling for a trampled patch.
func give_seedling(player: Node3D, island_id: String) -> void:
	if not multiplayer.is_server() or Held.of(player) != null:
		return
	var plant := needs_seedling(island_id)
	if plant == "":
		return
	var item: Node3D = CareItemScript.make("seedling", plant)
	_world().add_child(item)
	item.global_position = player.global_position + Vector3.UP
	player.call("pick_up", item)
	_push()


## The plant an island's unfinished trampled patch wants ("" if none).
func needs_seedling(island_id: String) -> String:
	for s in RestoreDB.sites_of(island_id):
		if s.kind == "trampled" and not is_mended(s.id):
			return str(s.get("plant", "oak"))
	return ""


func hole_planted(site_id: String, index: int) -> bool:
	return int(sites.get(site_id, {}).get("planted", 0)) & (1 << index) != 0


func plant(site_id: String, index: int, player: Node3D) -> void:
	var item := Held.of(player)
	if not multiplayer.is_server() or item == null or item.get("kind") != "seedling" or hole_planted(site_id, index) or is_mended(site_id):
		return
	item.call("consume")
	sites[site_id].planted = int(sites[site_id].planted) | (1 << index)
	var n := 0
	for i in RestoreDB.HOLES:
		if hole_planted(site_id, i):
			n += 1
	InteractFX.float_text(player, "Planted!")
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("bush_rustle", player.global_position)
	if n >= RestoreDB.HOLES:
		_mend(site_id, player)
	_push()


func heave(site_id: String, player: Node3D) -> void:
	if not multiplayer.is_server() or is_mended(site_id):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var peer := player.get_multiplayer_authority()
	var together := false
	var times: Dictionary = _last_heave.get(site_id, {})
	for other in times:
		if int(other) != peer and now - float(times[other]) < TOGETHER_TIME:
			together = true
	times[peer] = now
	_last_heave[site_id] = times
	# Pushing together moves it further than pushing alone.
	sites[site_id].heave = float(sites[site_id].heave) + (1.6 if together else 1.0)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("prop_knock", player.global_position)
	if float(sites[site_id].heave) >= RestoreDB.HEAVE_GOAL:
		if together:
			_award_recent(site_id, now)
		_mend(site_id, player)
	_push()


## Heave Ho: everyone who pushed in the last moment.
func _award_recent(site_id: String, now: float) -> void:
	var ach := get_node_or_null("/root/Achievements")
	var net := get_node_or_null("/root/Net")
	if ach == null:
		return
	var times: Dictionary = _last_heave.get(site_id, {})
	for peer in times:
		if now - float(times[peer]) < TOGETHER_TIME * 2.0:
			var pl: Node = net.player_for_peer(int(peer)) if net else null
			if pl:
				ach.award("heave_ho", pl)


func heave_amount(site_id: String) -> float:
	if is_mended(site_id):
		return 1.0
	return clampf(float(sites.get(site_id, {}).get("heave", 0.0)) / RestoreDB.HEAVE_GOAL, 0.0, 1.0)


func _decay_heaves(delta: float) -> void:
	for id in sites:
		var h := float(sites[id].heave)
		if h > 0.0 and not bool(sites[id].done):
			sites[id].heave = maxf(0.0, h - RestoreDB.HEAVE_DECAY * delta)


func _mend(site_id: String, player: Node3D) -> void:
	sites[site_id].done = true
	var s := RestoreDB.site(site_id)
	var island_id := str(s.island)
	Progress.reputation += RestoreDB.REP_PER_PATCH
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_stinger"):
		audio.play_stinger("discovery")
	if player:
		InteractFX.float_text(player, "Mended!")
	site_mended.emit(site_id)
	if is_thriving(island_id):
		Progress.reputation += RestoreDB.REP_PER_ISLAND
		var legend := RestoreDB.legends_of(island_id)
		var text := "%s is thriving again! More wildlife will come back. Reputation +%d." % [_island_name(island_id), RestoreDB.REP_PER_PATCH + RestoreDB.REP_PER_ISLAND]
		if not legend.is_empty():
			text += " And something big has been seen..."
		# Everyone hears this one.
		var net := get_node_or_null("/root/Net")
		if net:
			net.run_for_peer(0, func() -> void: Events.notify(text))
		else:
			Events.notify(text)
		for sid in legend:
			if legend_stage(sid) == "dormant":
				legends[sid].stage = "signs"
		island_thriving.emit(island_id)
	else:
		Events.notify("%s is mended (%d of %d on %s). Reputation +%d." % [str(s.name).capitalize(), mended_count(island_id), patch_count(island_id), _island_name(island_id), RestoreDB.REP_PER_PATCH])
	Progress.changed.emit()
	_push()


func _island_name(island_id: String) -> String:
	for a in get_tree().get_nodes_in_group("anchor"):
		if str(a.get("island_id")) == island_id:
			return str(a.get("island_name"))
	return island_id.capitalize()


# --- Host: legends -----------------------------------------------------------------

func sign_found(species_id: String, index: int) -> bool:
	return int(legends.get(species_id, {}).get("signs", 0)) & (1 << index) != 0


func sign_visible(species_id: String, index: int) -> bool:
	return legend_stage(species_id) != "dormant" and not sign_found(species_id, index)


func find_sign(species_id: String, index: int, player: Node3D) -> void:
	if not multiplayer.is_server() or not sign_visible(species_id, index):
		return
	legends[species_id].signs = int(legends[species_id].signs) | (1 << index)
	var need_id: String = RestoreDB.LEGENDS[species_id].signs[index]
	Archive.add_note(species_id, need_id)
	var need := SpeciesDB.need(species_id, need_id)
	Events.notify("Field note: %s" % str(need.get("clue", "Something huge passed this way.")))
	InteractFX.float_text(player, "Noted!")
	if signs_found(species_id) == 3:
		var ach := get_node_or_null("/root/Achievements")
		if ach:
			ach.award("on_the_trail", player)
	if legend_stage(species_id) == "signs" and signs_found(species_id) >= RestoreDB.SIGNS_TO_REVEAL:
		legends[species_id].stage = "tangled"
		Events.notify("Whatever made these is close by, and it sounds stuck.")
		_keep_legends()
	_push()


## The legend's creature (hurt, wild or in care), or null.
func legend_creature(species_id: String) -> Node3D:
	for c in get_tree().get_nodes_in_group("creature"):
		if str(c.get("species_id")) == species_id and is_instance_valid(c) and not c.is_queued_for_deletion():
			return c
	return null


## Host: make sure a tangled or freed legend is out there and held as it should be.
func _keep_legends() -> void:
	var world := _world()
	if world == null:
		return
	for sid in legends:
		var stage := legend_stage(sid)
		if stage != "tangled" and stage != "freed":
			continue
		var c := legend_creature(sid)
		if c == null:
			if Archive.data.get(sid, {}).get("rescues", 0) > 0:
				legends[sid].stage = "home"
				_push()
				continue
			var island_id: String = RestoreDB.LEGENDS[sid].island
			var g: Dictionary = _geo.get(island_id, {}).get("legends", {}).get(sid, {})
			if g.is_empty():
				continue
			c = _spawn_legend(world, sid, _unvec(g.home))
			if c == null:
				continue
		var brain: Node = c.get_node_or_null("Brain")
		if brain:
			var hold: bool = stage == "tangled" and int(c.get("state")) == 0 and c.get("carrier") == null
			if bool(brain.get("held")) != hold:
				brain.set("held", hold)
		c.set_meta("legend_tangled", stage == "tangled")
		# Freeing it from the wreckage is its first aid: no field game after.
		if "aided" in c and not bool(c.get("aided")):
			c.set("aided", true)


func _spawn_legend(world: Node, species_id: String, at: Vector3) -> Node3D:
	var scene_path := str(SpeciesDB.get_species(species_id).get("scene", ""))
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		return null
	var c: Node3D = (load(scene_path) as PackedScene).instantiate()
	c.name = "Legend_%s" % species_id
	world.add_child(c, true)
	c.global_position = at
	c.set("found_position", at)
	c.rotation.y = randf() * TAU
	return c


## Host: the calm ring under each tangled legend.
func _update_calm(delta: float) -> void:
	for sid in legends:
		if legend_stage(sid) != "tangled":
			continue
		var c := legend_creature(sid)
		if c == null or not c.is_inside_tree():
			continue
		var brain: Node = c.get_node_or_null("Brain")
		var near := 0
		var close := 0
		var loud := false
		for n in get_tree().get_nodes_in_group("player"):
			var pl := n as Node3D
			var d := Vector2(pl.global_position.x - c.global_position.x, pl.global_position.z - c.global_position.z).length()
			if d > RestoreDB.SCENE_RANGE or absf(pl.global_position.y - c.global_position.y) > 12.0:
				continue
			near += 1
			var noise: float = brain.call("noise_of", pl) if brain else 0.3
			if d <= RestoreDB.LOUD_RANGE and noise > RestoreDB.LOUD_NOISE:
				loud = true
			if d <= RestoreDB.CALM_RANGE and noise < RestoreDB.QUIET_NOISE:
				close += 1
		var v := float(calm.get(sid, 0.0))
		if loud:
			v -= RestoreDB.LOUD_DRAIN * delta
		elif near > 0 and close == near:
			v += delta / RestoreDB.CALM_TIME
		else:
			v -= 0.12 * delta
		v = clampf(v, 0.0, 1.0)
		calm[sid] = v
		var was := bool(calm_open.get(sid, false))
		if v >= 1.0 and not was:
			calm_open[sid] = true
			_tell_near(c, "It's calm and lets you near. Free it!")
			_push()
		elif v <= 0.0 and was:
			calm_open[sid] = false
			_tell_near(c, "It thrashes in the wreckage. Everyone close, and quiet!")
			_push()


## How many players are near and how many of them are close and quiet (HUD).
func calm_counts(species_id: String) -> Vector2i:
	var c := legend_creature(species_id)
	if c == null:
		return Vector2i.ZERO
	var brain: Node = c.get_node_or_null("Brain")
	var near := 0
	var close := 0
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		var d := Vector2(pl.global_position.x - c.global_position.x, pl.global_position.z - c.global_position.z).length()
		if d > RestoreDB.SCENE_RANGE:
			continue
		near += 1
		var noise: float = brain.call("noise_of", pl) if brain else 0.3
		if d <= RestoreDB.CALM_RANGE and noise < RestoreDB.QUIET_NOISE:
			close += 1
	return Vector2i(close, near)


func snag_cut(species_id: String, index: int) -> bool:
	return int(legends.get(species_id, {}).get("snags", 0)) & (1 << index) != 0


## What a snag says to this player right now.
func snag_prompt(species_id: String, index: int, player: Node3D) -> String:
	var info: Dictionary = RestoreDB.LEGENDS[species_id]
	if not Progress.is_built(str(info.tool)):
		return "Needs the %s (Nell's workbench)" % UpgradesDB.upgrade(str(info.tool)).name.to_lower()
	if not bool(calm_open.get(species_id, false)):
		var cc := calm_counts(species_id)
		if cc.y > 1:
			return "Too upset. Everyone close and quiet (%d of %d)" % [cc.x, cc.y]
		return "Too upset. Crouch close and keep still"
	var cuts: int = int((legends[species_id].cuts as Array)[index])
	return "E: %s (%d/%d)" % [info.verb, cuts, RestoreDB.CUTS_PER_SNAG]


func cut_snag(species_id: String, index: int, player: Node3D) -> void:
	if not multiplayer.is_server() or legend_stage(species_id) != "tangled" or snag_cut(species_id, index):
		return
	var info: Dictionary = RestoreDB.LEGENDS[species_id]
	if not Progress.is_built(str(info.tool)):
		Events.notify("You need the %s for this. Nell can make one at the workbench." % UpgradesDB.upgrade(str(info.tool)).name.to_lower())
		return
	if not bool(calm_open.get(species_id, false)):
		Events.notify("It's too frightened to let you work. Get everyone close, crouched and quiet.")
		return
	var cuts: Array = legends[species_id].cuts
	cuts[index] = int(cuts[index]) + 1
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("chain" if info.snag == "chain" else "ratchet", player.global_position)
	if int(cuts[index]) >= RestoreDB.CUTS_PER_SNAG:
		legends[species_id].snags = int(legends[species_id].snags) | (1 << index)
		InteractFX.float_text(player, "Snag free!")
		if snags_left(species_id) == 0:
			_free_legend(species_id)
	_push()


func _free_legend(species_id: String) -> void:
	legends[species_id].stage = "freed"
	calm.erase(species_id)
	calm_open.erase(species_id)
	var c := legend_creature(species_id)
	var name := str(SpeciesDB.get_species(species_id).get("name", species_id))
	var crew: Array = []
	if c:
		var brain: Node = c.get_node_or_null("Brain")
		if brain:
			brain.set("held", false)
			brain.call("settle", 600.0)
		c.set_meta("legend_tangled", false)
		for n in get_tree().get_nodes_in_group("player"):
			if (n as Node3D).global_position.distance_to(c.global_position) <= RestoreDB.SCENE_RANGE:
				crew.append(n)
	var tip := " Lead it home with the lure satchel." if not Progress.is_built("lure_satchel") else " It's exhausted. Bring it aboard, gently."
	var net := get_node_or_null("/root/Net")
	var text := "The %s is free!%s" % [name, tip]
	if net:
		net.run_for_peer(0, func() -> void: Events.notify(text))
	else:
		Events.notify(text)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		if audio.has_method("play_stinger"):
			audio.play_stinger("discovery")
		if c:
			audio.play_creature_call(species_id, c.global_position)
	var ach := get_node_or_null("/root/Achievements")
	if ach and crew.size() >= 4:
		for pl in crew:
			ach.award("all_hands", pl)
	legend_freed.emit(species_id)
	_push()


## The goal line for a tangled legend that someone has seen.
func legend_goal(c: Node) -> String:
	var sid := str(c.get("species_id"))
	var name: String = c.call("species_short_name")
	var info: Dictionary = RestoreDB.LEGENDS.get(sid, {})
	if info.is_empty():
		return ""
	if not Progress.is_built(str(info.tool)):
		return "The %s is caught in wreckage. Build the %s at Nell's workbench to free it." % [name, UpgradesDB.upgrade(str(info.tool)).name.to_lower()]
	if not bool(calm_open.get(sid, false)):
		return CreatureFamilies.keys("The %s is caught fast and frightened. Everyone near: come close and crouch ({crouch})." % name)
	return "Free the %s: %s (%d snags left)." % [name, str(info.verb).to_lower(), snags_left(sid)]


func _tell_near(c: Node3D, text: String) -> void:
	var net := get_node_or_null("/root/Net")
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		if pl.global_position.distance_to(c.global_position) > RestoreDB.SCENE_RANGE:
			continue
		if net and net.is_online():
			net.run_for_peer(pl.get_multiplayer_authority(), func() -> void: Events.notify(text))
		else:
			Events.notify(text)
			return


# --- Save and co-op ----------------------------------------------------------------

func _push() -> void:
	var net := get_node_or_null("/root/Net")
	if net and net.is_online() and multiplayer.is_server():
		net.push_now()


func to_dict() -> Dictionary:
	return {"sites": sites.duplicate(true), "legends": legends.duplicate(true), "visited": visited.duplicate()}


func from_dict(d: Dictionary) -> void:
	reset()
	var saved: Dictionary = d.get("sites", {})
	for id in saved:
		if sites.has(id):
			var s: Dictionary = saved[id]
			sites[id] = {"done": bool(s.get("done", false)), "hauled": int(s.get("hauled", 0)),
				"planted": int(s.get("planted", 0)), "heave": float(s.get("heave", 0.0))}
	var leg: Dictionary = d.get("legends", {})
	for sid in leg:
		if legends.has(sid):
			var l: Dictionary = leg[sid]
			var cuts: Array = []
			for v in l.get("cuts", [0, 0, 0]):
				cuts.append(int(v))
			while cuts.size() < RestoreDB.SNAGS:
				cuts.append(0)
			legends[sid] = {"stage": str(l.get("stage", "dormant")), "signs": int(l.get("signs", 0)),
				"snags": int(l.get("snags", 0)), "cuts": cuts}
	for i in d.get("visited", []):
		visited.append(str(i))


func _net_get() -> Variant:
	var d := to_dict()
	d["geo"] = _geo.duplicate(true)
	var c := {}
	for sid in calm:
		c[sid] = snappedf(float(calm[sid]), 0.05)
	d["calm"] = c
	d["open"] = calm_open.duplicate()
	return d


func _net_set(v: Variant) -> void:
	if not (v is Dictionary):
		return
	var keep_geo: Dictionary = (v.get("geo", {}) as Dictionary)
	var root := _root(false)
	var had: Dictionary = _geo
	# from_dict clears the nodes; keep them when the islands are the same.
	sites = {}
	for id in RestoreDB.all_site_ids():
		sites[id] = {"done": false, "hauled": 0, "planted": 0, "heave": 0.0}
	var saved: Dictionary = v.get("sites", {})
	for id in saved:
		if sites.has(id):
			sites[id] = (saved[id] as Dictionary).duplicate()
	var leg: Dictionary = v.get("legends", {})
	for sid in leg:
		legends[sid] = (leg[sid] as Dictionary).duplicate(true)
	visited = (v.get("visited", []) as Array).duplicate()
	calm = (v.get("calm", {}) as Dictionary).duplicate()
	calm_open = (v.get("open", {}) as Dictionary).duplicate()
	_geo = keep_geo.duplicate(true)
	if _world() == null:
		return
	for island_id in _geo:
		if not had.has(island_id) or root == null or not root.has_node("Post_" + str(island_id)):
			_build_island(island_id)


func _vec(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


func _unvec(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
