extends Node
## "Make the ship yours" (autoload "Livery"): the crew's picks for the Pelicarn's
## look (hull paint, feathers, balloon pattern and colours, figurehead, deck
## lights; options in LiveryDB) and the photo pinned in each crew cabin.
##
## Host decides: a client's pick goes to the host (`choose` -> `_request_choose`),
## which checks the player is near the paint locker and the option is unlocked,
## then every machine repaints from the Net section "livery" (`changed`).
## Saved by SaveGame under "livery". The ship is painted by
## scripts/ship/ship_look.gd; the picker is scripts/ui/livery_screen.gd; photo
## mode is scripts/ui/photo_mode.gd (this machine only, added here when a world
## with a ship is running).

signal changed
## The paint locker was opened by this machine's player (the picker listens).
signal locker_opened

## Thumbnails pinned in cabins: JPEG bytes at most this big (co-op check).
const PHOTO_MAX_BYTES := 24000
const THUMB_SIZE := Vector2i(192, 108)

## Picks: part -> option index ("figurehead" -> kind string, see LiveryDB).
var picks: Dictionary = {}
## Cabin photos: owner name -> Marshalls.raw_to_base64 of a small JPEG.
var cabin_photos: Dictionary = {}

var _photo_mode: Node = null
var _screen: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset()
	var net := get_node_or_null("/root/Net")
	if net:
		net.register_section("livery", _net_get, _net_set)


func reset() -> void:
	picks = {"hull": 0, "feathers": 0, "balloon": 0, "balloon_paint": 0, "lights": 0, "figurehead": "none"}
	cabin_photos = {}
	changed.emit()


func _process(_delta: float) -> void:
	# Photo mode lives with the world: added once a ship exists, gone with it.
	if _photo_mode == null or not is_instance_valid(_photo_mode):
		var ship := get_tree().get_first_node_in_group("ship")
		if ship == null:
			return
		var world: Node = get_tree().current_scene
		if world == null or not world.is_ancestor_of(ship):
			world = ship.get_parent()
		_photo_mode = load("res://scripts/ui/photo_mode.gd").new()
		_photo_mode.name = "PhotoMode"
		world.add_child(_photo_mode)
		if _screen and is_instance_valid(_screen):
			_screen.queue_free()
		_screen = load("res://scripts/ui/livery_screen.gd").new()
		_screen.name = "LiveryScreen"
		world.add_child(_screen)


# --- What is unlocked -------------------------------------------------------------

## Species the crew has set free (oldest first, each once).
func released_species() -> Array:
	var out: Array = []
	var k := get_node_or_null("/root/Keepsakes")
	if k:
		for t in k.trophies:
			var id := str(t.species)
			if id not in out:
				out.append(id)
	return out


## Animals set free by the whole crew (unlocks paints).
func released_count() -> int:
	var k := get_node_or_null("/root/Keepsakes")
	return k.trophies.size() if k else 0


func options(part: String) -> Array:
	return LiveryDB.options(part, released_species())


func is_unlocked(part: String, index: int) -> bool:
	var opts := options(part)
	if index < 0 or index >= opts.size():
		return false
	return released_count() >= int(opts[index][2])


## The option index currently picked for a part.
func current(part: String) -> int:
	if part == "figurehead":
		var kind := str(picks.get("figurehead", "none"))
		var opts := options("figurehead")
		for i in opts.size():
			if str(opts[i][1]) == kind:
				return i
		return 0
	return clampi(int(picks.get(part, 0)), 0, options(part).size() - 1)


func option_name(part: String, index: int) -> String:
	var opts := options(part)
	return str(opts[clampi(index, 0, opts.size() - 1)][0]) if not opts.is_empty() else ""


## The value of the picked option (colour, pattern number, kind...).
func value(part: String) -> Variant:
	if part == "figurehead":
		return str(picks.get("figurehead", "none"))
	var opts := options(part)
	return opts[current(part)][1] if not opts.is_empty() else null


# --- Choosing (host decides) ----------------------------------------------------------

## This machine's player picked an option in the paint locker.
func choose(part: String, index: int) -> void:
	if multiplayer.is_server():
		_apply(part, index, _net().local_player() if _net() else null)
	else:
		_request_choose.rpc_id(1, part, index)


@rpc("any_peer", "call_remote", "reliable")
func _request_choose(part: String, index: int) -> void:
	if not multiplayer.is_server():
		return
	var net := _net()
	var p: Node3D = net.player_for_peer(multiplayer.get_remote_sender_id()) if net else null
	if p == null or not near_locker(p):
		return
	net.run_for_peer(p.get_multiplayer_authority(), func() -> void: _apply(part, index, p))


## Host: set a part's option. Returns true if it changed.
func _apply(part: String, index: int, player: Node) -> bool:
	if not multiplayer.is_server() or not LiveryDB.PARTS.has(part) or not is_unlocked(part, index):
		return false
	if current(part) == index:
		return false
	if part == "figurehead":
		picks.figurehead = LiveryDB.figure_kind(index, released_species())
	else:
		picks[part] = index
	_changed()
	var ach := get_node_or_null("/root/Achievements")
	if ach and player and part in ["hull", "balloon", "feathers"]:
		ach.award("fresh_coat", player)
	if ach and player and part == "figurehead" and str(picks.figurehead).begins_with("species:"):
		ach.award("in_brass", player)
	return true


## True if this player stands near the paint locker (or no locker exists: tests).
func near_locker(player: Node3D) -> bool:
	var locker := get_tree().get_first_node_in_group("paint_locker") as Node3D
	if locker == null or player == null:
		return locker == null
	return locker.global_position.distance_to(player.global_position) <= LiveryDB.LOCKER_RANGE


## Host: the paint locker was used by `player`: open the picker on their machine.
func open_locker_for(player: Node) -> void:
	var net := _net()
	var peer := player.get_multiplayer_authority() if player else 1
	if net and net.is_online() and peer != multiplayer.get_unique_id():
		_open_locker.rpc_id(peer)
	else:
		locker_opened.emit()


@rpc("authority", "call_remote", "reliable")
func _open_locker() -> void:
	locker_opened.emit()


# --- Cabin photos -----------------------------------------------------------------------

## This machine's player pins `jpg` (a small JPEG) in their own cabin.
func pin_photo(jpg: PackedByteArray) -> void:
	if jpg.is_empty() or jpg.size() > PHOTO_MAX_BYTES:
		return
	if multiplayer.is_server():
		var net := _net()
		_set_photo(net.local_player() if net else null, jpg)
	else:
		_request_pin.rpc_id(1, jpg)


@rpc("any_peer", "call_remote", "reliable")
func _request_pin(jpg: PackedByteArray) -> void:
	if not multiplayer.is_server() or jpg.size() > PHOTO_MAX_BYTES or jpg.is_empty():
		return
	var net := _net()
	var p: Node3D = net.player_for_peer(multiplayer.get_remote_sender_id()) if net else null
	if p:
		net.run_for_peer(p.get_multiplayer_authority(), func() -> void: _set_photo(p, jpg))


## Host: the cabin frame asks this player's machine for its newest photo.
func ask_photo(player: Node) -> void:
	var net := _net()
	var peer := player.get_multiplayer_authority() if player else 1
	if net and net.is_online() and peer != multiplayer.get_unique_id():
		_send_newest_photo.rpc_id(peer)
	else:
		_send_newest_photo()


@rpc("authority", "call_remote", "reliable")
func _send_newest_photo() -> void:
	var jpg := newest_thumbnail()
	if jpg.is_empty():
		Events.notify("No photos yet. Press {photo} to take one, then pin it here.".replace(
			"{photo}", HudStyle.keys_plain("{photo}")))
		return
	pin_photo(jpg)


func _set_photo(player: Node, jpg: PackedByteArray) -> void:
	var k := get_node_or_null("/root/Keepsakes")
	if player == null or k == null:
		return
	var owner: String = k.name_of(player)
	if owner == "" or k.cabin_of(owner) < 0:
		return
	# Must decode as an image (nothing else is kept).
	var img := Image.new()
	if img.load_jpg_from_buffer(jpg) != OK or img.get_width() > 512 or img.get_height() > 512:
		return
	cabin_photos[owner] = Marshalls.raw_to_base64(jpg)
	_changed()
	Events.notify("Your photo is pinned up in your cabin.")
	var ach := get_node_or_null("/root/Achievements")
	if ach:
		ach.award("on_the_wall", player)


## The photo pinned in this owner's cabin (null if none).
func cabin_photo(owner: String) -> ImageTexture:
	var b64 := str(cabin_photos.get(owner, ""))
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_jpg_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	return ImageTexture.create_from_image(img)


## A small JPEG of the newest photo this machine took ("" if none).
func newest_thumbnail() -> PackedByteArray:
	var path := PhotoAlbum.newest()
	if path == "":
		return PackedByteArray()
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return PackedByteArray()
	return PhotoAlbum.thumbnail_jpg(img, THUMB_SIZE)


# --- Save and co-op -------------------------------------------------------------------

func _net() -> Node:
	return get_node_or_null("/root/Net")


func _changed() -> void:
	changed.emit()
	var net := _net()
	if net and net.is_online() and multiplayer.is_server():
		net.push_now()


func to_dict() -> Dictionary:
	return {"picks": picks.duplicate(true), "cabin_photos": cabin_photos.duplicate()}


func from_dict(d: Dictionary) -> void:
	picks = {"hull": 0, "feathers": 0, "balloon": 0, "balloon_paint": 0, "lights": 0, "figurehead": "none"}
	var p: Dictionary = d.get("picks", {})
	for key in picks:
		if p.has(key):
			picks[key] = str(p[key]) if key == "figurehead" else int(p[key])
	cabin_photos = {}
	var photos: Dictionary = d.get("cabin_photos", {})
	for owner in photos:
		cabin_photos[str(owner)] = str(photos[owner])
	changed.emit()


func _net_get() -> Variant:
	return to_dict()


func _net_set(v: Variant) -> void:
	if v is Dictionary:
		from_dict(v)
