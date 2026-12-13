extends Node
## Crew profiles, chat and emotes (autoload "Social").
##
## - Profiles: every player has a name and a look (colours for coat, cap,
##   scarf, trousers, skin and hair). Your own lives in Settings; the host
##   collects everyone's and shares them as the Net section "profiles".
## - Chat and emotes: a client asks the host, the host checks and relays them
##   to everyone (call_local, so the host sees its own too). Emotes also work
##   offline (a speech bubble over your own head).
## - Starting a game from the menus: `host_after_load(port)` and
##   `join_after_load(address, port)` wait until the world scene is up, then
##   call Net (the world must exist before players spawn).

const CrewLook := preload("res://scripts/art/crew_look.gd")

signal profiles_changed
## A chat line arrived: who (peer id), shown name, their colour and the text.
signal chat_received(peer_id: int, name: String, color: Color, text: String)
## Something for the chat log that isn't a player line (joins, errors).
signal chat_notice(text: String)
signal emote_received(peer_id: int, emote: String)

const MAX_NAME := 16
const MAX_CHAT := 140
## Per player, at most this many chat lines / emotes in CHAT_WINDOW seconds.
const CHAT_BURST := 5
const CHAT_WINDOW := 6.0
const EMOTE_COOLDOWN := 0.8

## Wheel order. id -> [label, bubble text, colour].
## id -> [label, bubble text, colour, body animation (character_anim EMOTES)].
const EMOTES := {
	"wave": ["Wave", "Hello!", Color(1.0, 0.85, 0.45), "wave"],
	"cheer": ["Cheer", "Hooray!", Color(1.0, 0.7, 0.3), "cheer"],
	"here": ["Over here", "Over here!", Color(0.55, 0.85, 1.0), "point"],
	"help": ["Need a hand", "Need a hand!", Color(1.0, 0.55, 0.5), "shrug"],
	"thanks": ["Thanks", "Thanks!", Color(0.6, 0.95, 0.6), "wave"],
	"laugh": ["Laugh", "Ha ha!", Color(1.0, 0.9, 0.6), "clap"],
	"dance": ["Dance", "La la la!", Color(0.85, 0.65, 1.0), "dance"],
	"sleepy": ["Sit down", "Zzz...", Color(0.75, 0.75, 1.0), "sit"],
}

## Parts of the player model that can be recoloured: material name -> label
## and palette. Index 0 is the model's own colour.
const LOOK_PARTS := {
	"coat": ["Coat", [Color(0.1216, 0.4549, 0.502), Color(0.62, 0.2, 0.18), Color(0.2, 0.34, 0.6),
		Color(0.32, 0.46, 0.22), Color(0.48, 0.3, 0.56), Color(0.82, 0.58, 0.2), Color(0.25, 0.25, 0.28)]],
	"cap": ["Cap", [Color(0.5412, 0.3098, 0.1725), Color(0.2, 0.22, 0.3), Color(0.7, 0.18, 0.2),
		Color(0.3, 0.45, 0.3), Color(0.85, 0.75, 0.55), Color(0.45, 0.32, 0.6)]],
	"scarf": ["Scarf", [Color(0.8471, 0.2627, 0.1843), Color(0.95, 0.75, 0.25), Color(0.3, 0.6, 0.85),
		Color(0.45, 0.75, 0.4), Color(0.9, 0.5, 0.7), Color(0.95, 0.95, 0.9)]],
	"trousers": ["Trousers", [Color(0.3569, 0.2902, 0.2353), Color(0.22, 0.26, 0.38), Color(0.5, 0.45, 0.35),
		Color(0.2, 0.2, 0.2), Color(0.42, 0.3, 0.22)]],
	"skin": ["Skin", [Color(0.949, 0.7608, 0.6078), Color(1.0, 0.84, 0.72), Color(0.82, 0.6, 0.45),
		Color(0.62, 0.42, 0.3), Color(0.45, 0.3, 0.22), Color(0.3, 0.2, 0.15)]],
	"hair": ["Hair", [Color(0.4784, 0.2667, 0.149), Color(0.15, 0.1, 0.08), Color(0.85, 0.65, 0.3),
		Color(0.7, 0.3, 0.15), Color(0.85, 0.85, 0.82), Color(0.35, 0.3, 0.6)]],
}

## Headgear choices ("hat" in a look): the four crew looks, see CrewLook.
const HATS := 4

const DEFAULT_NAMES := ["Deckhand", "Wanderer", "Skylark", "Puffin Pal", "Tinker", "Keeper", "Drifter", "Sparrow"]

## Host-kept: peer id -> {"name": String, "look": Dictionary}. Synced.
var profiles: Dictionary = {}

var _pending: Callable = Callable()
var _chat_times: Dictionary = {}
var _emote_times: Dictionary = {}
var _net: Node
var _world: Node = null
var _looks_dirty := true
var _ui: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Settings.player_name.strip_edges() == "":
		Settings.player_name = DEFAULT_NAMES[randi() % DEFAULT_NAMES.size()]
		Settings.save_settings()
	_net = get_node_or_null("/root/Net")
	if _net:
		_net.register_section("profiles", func() -> Variant: return profiles.duplicate(true),
			func(v: Variant) -> void:
				profiles = (v as Dictionary).duplicate(true)
				_profiles_updated())
		_net.roster_changed.connect(_on_roster_changed)
		_net.player_joined.connect(func(id: int) -> void:
			chat_notice.emit("%s came aboard." % display_name(id)))
		_net.player_left.connect(func(id: int) -> void:
			profiles.erase(id)
			_profiles_updated())
		multiplayer.connected_to_server.connect(func() -> void: _send_profile())
	_reset_profiles()
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is CharacterBody3D:
			_looks_dirty = true)


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _world and scene != null and scene.is_in_group("world"):
		_world = scene
		_attach_ui(scene)
		if _pending.is_valid():
			var run := _pending
			_pending = Callable()
			run.call_deferred()
		_looks_dirty = true
	if _looks_dirty:
		_looks_dirty = false
		apply_looks.call_deferred()


# --- Starting a co-op game from the menus ------------------------------------------------

## Load a slot first (SaveGame.load_slot / start_new), then call this: the
## world opens and starts hosting.
func host_after_load(port: int) -> void:
	Settings.last_port = port
	Settings.save_settings()
	_pending = func() -> void:
		if _net:
			var err: Error = _net.host(port)
			if err != OK:
				Events.notify("Couldn't open the ship to friends: %s" % _net.status)
			else:
				Events.notify("Your ship is open to friends on port %d." % port)


## Opens the world without loading a save and joins a host there.
func join_after_load(address: String, port: int) -> void:
	Settings.last_address = address
	Settings.last_port = port
	Settings.save_settings()
	var save_game := get_node_or_null("/root/SaveGame")
	if save_game:
		save_game.joining = true
		save_game.reset_state()
	_pending = func() -> void:
		if _net:
			_net.join(address, port)
	var menus := get_node_or_null("/root/Menus")
	if menus:
		menus.change_scene("res://scenes/world/test_island.tscn", "Joining your friends...")
	else:
		get_tree().change_scene_to_file("res://scenes/world/test_island.tscn")


# --- Profiles ---------------------------------------------------------------------------

func my_profile() -> Dictionary:
	return {"name": clean_name(Settings.player_name), "look": Settings.look.duplicate()}


func set_my_name(text: String) -> void:
	Settings.player_name = clean_name(text)
	Settings.save_settings()
	_send_profile()


func set_my_look(part: String, index: int) -> void:
	Settings.look[part] = index
	Settings.save_settings()
	_send_profile()


static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		# Plain printable characters only; no BBCode in names.
		if ch.unicode_at(0) >= 32 and ch not in ["[", "]"]:
			out += ch
	out = out.substr(0, MAX_NAME).strip_edges()
	return out if out != "" else "Deckhand"


func display_name(peer_id: int) -> String:
	var p: Dictionary = profiles.get(peer_id, {})
	if p.has("name"):
		return str(p.name)
	if _net and _net.is_online():
		return _net.player_label(peer_id)
	return clean_name(Settings.player_name)


func color_of(peer_id: int) -> Color:
	if _net and _net.is_online():
		return _net.slot_color(peer_id)
	return Color(1.0, 0.82, 0.45)


func _send_profile() -> void:
	var mine := my_profile()
	if _net == null or not _net.is_online() or multiplayer.is_server():
		profiles[multiplayer.get_unique_id()] = mine
		_profiles_updated()
		if _net and _net.is_online():
			_net.push_now()
	else:
		_submit_profile.rpc_id(1, mine)


@rpc("any_peer", "call_remote", "reliable")
func _submit_profile(p: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	var look := {}
	var raw: Dictionary = p.get("look", {}) if typeof(p.get("look")) == TYPE_DICTIONARY else {}
	if raw.has("hat"):
		look["hat"] = clampi(int(raw.hat), 0, HATS - 1)
	for part in LOOK_PARTS:
		if raw.has(part):
			look[part] = clampi(int(raw[part]), 0, (LOOK_PARTS[part][1] as Array).size() - 1)
	profiles[sender] = {"name": clean_name(str(p.get("name", ""))), "look": look}
	_profiles_updated()
	if _net:
		_net.push_now()


func _reset_profiles() -> void:
	profiles = {multiplayer.get_unique_id(): my_profile()}
	_profiles_updated()


func _on_roster_changed() -> void:
	if _net == null:
		return
	if not _net.is_online():
		_reset_profiles()
	elif multiplayer.is_server():
		for id in profiles.keys():
			if not _net.slots.has(id):
				profiles.erase(id)
		profiles[1] = my_profile()
		_profiles_updated()


func _profiles_updated() -> void:
	_looks_dirty = true
	profiles_changed.emit()
	# Name tags come from Net.player_label, which asks us.
	for p in get_tree().get_nodes_in_group("player"):
		var tag := p.get_node_or_null("NetTag") as Label3D
		if tag:
			tag.text = display_name(p.get_multiplayer_authority())


## Recolours every player model from its owner's look.
func apply_looks() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		var peer: int = p.get_multiplayer_authority()
		var prof: Dictionary = profiles.get(peer, {})
		if prof.is_empty() and peer == multiplayer.get_unique_id():
			prof = my_profile()
		apply_look_to(p, prof.get("look", {}))


## Applies a look to a player (or the bare player model in the menu preview).
## The model's own character_anim.gd does it when present (hat = one of the
## four crew looks, other parts recolour); otherwise CrewLook directly.
static func apply_look_to(root: Node, look: Dictionary) -> void:
	var palettes := {}
	for part in LOOK_PARTS:
		palettes[part] = LOOK_PARTS[part][1]
	var model: Node = root.get_node_or_null("Visual/Model")
	if model == null:
		model = root
	if model.has_method("apply_look"):
		model.apply_look(look, palettes)
	elif CrewLook.has_looks(model):
		CrewLook.apply_profile(model, look, palettes)


# --- Chat -------------------------------------------------------------------------------

func can_chat() -> bool:
	return _net != null and _net.is_online()


func send_chat(text: String) -> void:
	text = _clean_chat(text)
	if text == "":
		return
	if not can_chat():
		chat_notice.emit("Chat works when you play together (pause menu: Play together).")
		return
	if multiplayer.is_server():
		_host_chat(multiplayer.get_unique_id(), text)
	else:
		_request_chat.rpc_id(1, text)


static func _clean_chat(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		if ch.unicode_at(0) >= 32:
			out += ch
	return out.substr(0, MAX_CHAT)


@rpc("any_peer", "call_remote", "reliable")
func _request_chat(text: String) -> void:
	if multiplayer.is_server():
		_host_chat(multiplayer.get_remote_sender_id(), _clean_chat(text))


func _host_chat(sender: int, text: String) -> void:
	if text == "" or not _allow(_chat_times, sender):
		return
	_chat.rpc(sender, text)


@rpc("authority", "call_local", "reliable")
func _chat(sender: int, text: String) -> void:
	chat_received.emit(sender, display_name(sender), color_of(sender), text)
	var audio := get_node_or_null("/root/Audio")
	if audio and sender != multiplayer.get_unique_id():
		audio.play_ui("hover")


func _allow(times: Dictionary, sender: int) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var list: Array = times.get(sender, [])
	list = list.filter(func(t: float) -> bool: return now - t < CHAT_WINDOW)
	if list.size() >= CHAT_BURST:
		times[sender] = list
		return false
	list.append(now)
	times[sender] = list
	return true


# --- Emotes -----------------------------------------------------------------------------

func send_emote(emote: String) -> void:
	if not EMOTES.has(emote):
		return
	if multiplayer.is_server():
		_host_emote(multiplayer.get_unique_id(), emote)
	else:
		_request_emote.rpc_id(1, emote)


@rpc("any_peer", "call_remote", "reliable")
func _request_emote(emote: String) -> void:
	if multiplayer.is_server():
		_host_emote(multiplayer.get_remote_sender_id(), emote)


func _host_emote(sender: int, emote: String) -> void:
	if not EMOTES.has(emote):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_emote_times.get(sender, -10.0)) < EMOTE_COOLDOWN:
		return
	_emote_times[sender] = now
	if _net and _net.is_online():
		_emote.rpc(sender, emote)
	else:
		_emote(sender, emote)


@rpc("authority", "call_local", "reliable")
func _emote(sender: int, emote: String) -> void:
	emote_received.emit(sender, emote)
	var player: Node3D = _net.player_for_peer(sender) if _net else null
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
	if player:
		show_bubble(player, EMOTES[emote][1], EMOTES[emote][2])
		# The body acts it out (every machine runs this, so no extra sync).
		var model := player.get_node_or_null("Visual/Model")
		if model and model.has_method("play_emote"):
			model.play_emote(EMOTES[emote][3])
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.play_sfx("ui_confirm", player.global_position + Vector3.UP * 2.0, -4.0)


## A floating speech bubble over a player's head that pops in and fades.
func show_bubble(player: Node3D, text: String, color: Color) -> void:
	var old := player.get_node_or_null("EmoteBubble")
	if old:
		old.queue_free()
	var l := Label3D.new()
	l.name = "EmoteBubble"
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.005
	l.font_size = 64
	l.outline_size = 18
	l.modulate = color
	l.outline_modulate = Color(0.12, 0.07, 0.03)
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/Fredoka.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	l.font = font
	l.position = Vector3(0, 2.75, 0)
	l.scale = Vector3.ONE * 0.4
	player.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", 2.95, 2.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(1.6)
	tw.tween_callback(l.queue_free)


# --- UI ---------------------------------------------------------------------------------

func _attach_ui(world: Node) -> void:
	var hud := world.get_node_or_null("HUD")
	var parent: Node = hud if hud else world
	if parent.has_node("SocialUI"):
		return
	_ui = load("res://scripts/ui/social_ui.gd").new()
	_ui.name = "SocialUI"
	parent.add_child(_ui)
