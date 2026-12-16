extends Node
## The pilot's side of flying Pelicarn (node "HelmControl" on the ship, made
## by pelicarn_ship.gd). Runs on every machine for that machine's own player:
## when the host says our player is at the helm (Flight.pilot_peer), this
## reads the controls, shows the helm HUD and a chase camera, and freezes our
## player at the wheel (through Events.ui_open, so no player.gd changes).
##
## Controls (all existing actions except helm_map):
##   move_forward / move_back   throttle telegraph one step up / down (stays set)
##   move_left / move_right     turn the wheel
##   jump / crouch              climb / sink
##   helm_map (M)               the world map: let the autopilot fly
##   interact (E)               dock when close to an anchor, else leave the helm
##   Esc                        leave the helm
##   mouse                      look around the ship a little
##
## Also: anyone who falls overboard far from land is fished back onto the deck.

const FlightScript := preload("res://scripts/ship/ship_flight.gd")
const CAM_DISTANCE := 92.0
const CAM_PITCH := 0.32
const SEND_INTERVAL := 0.05
## Where the pilot stands (ship space), just behind the wheel.
const PILOT_SPOT := Vector3(5.0, 8.35, -1.6)

var piloting: bool = false
var camera: Camera3D
var _throttle: int = 0
## The flight's throttle_serial last seen: when the host stops her (a sea
## barrier), the telegraph here follows.
var _throttle_serial: int = 0
var _turn: float = 0.0
var _lift: float = 0.0
var _orbit := Vector2.ZERO  # x = yaw offset, y = pitch offset
var _orbit_idle: float = 0.0
## False while the stick (or key) is still held from the last throttle step.
var _throttle_armed: bool = true
var _send_timer: float = 0.0
var _overboard: float = 0.0
## Seconds left to ignore "we're the pilot" after letting go (until the host agrees).
var _letting_go: float = 0.0
var _hud: CanvasLayer
var _panel: PanelContainer
var _top: Label
var _mid: Label
var _dock: Label
var _hint: RichTextLabel
## Round 7: the dock line is ready to use (big, green, pulsing) or says what
## docking still needs (amber); the island we last said "close enough" for.
const DOCK_READY_SIZE := 27
var _dock_ready: bool = false
var _dock_told: Node3D = null
## The dock hint line this helm put up (round 10: cleared when it stops being true).
var _dock_hint := ""

@onready var ship: Node3D = get_parent()


func _flight() -> Node:
	return ship.get_node_or_null("Flight")


func _net() -> Node:
	return get_node_or_null("/root/Net")


func _local_player() -> Node3D:
	var net := _net()
	return net.local_player() if net else get_tree().get_first_node_in_group("player") as Node3D


func _local_peer() -> int:
	var net := _net()
	return net.local_peer_id() if net else 1


func _ready() -> void:
	_build_hud()


# --- Entering and leaving -------------------------------------------------------

func _process(delta: float) -> void:
	var flight := _flight()
	if flight == null:
		return
	var want: bool = flight.pilot_peer != 0 and flight.pilot_peer == _local_peer() and _local_player() != null
	if _letting_go > 0.0:
		_letting_go = 0.0 if not want else _letting_go - delta
		want = false
	if want != piloting:
		if want:
			_enter()
		else:
			_exit()
	_check_overboard(delta)
	if not piloting:
		return
	if not _hud_busy():
		Events.ui_open = true  # our player stands still at the wheel
	_update_camera(delta)
	_update_hud()
	# Round 5 video review: the helm panel sat over the open map. Any HUD
	# screen (map, workshop, notebook...) hides it until it closes.
	_hud.visible = not _hud_busy()


func _enter() -> void:
	piloting = true
	var flight := _flight()
	_throttle = int(flight.throttle)
	_throttle_serial = int(flight.throttle_serial)
	_turn = 0.0
	_lift = 0.0
	_orbit = Vector2.ZERO
	var p := _local_player()
	if p:
		p.global_position = ship.to_global(PILOT_SPOT)
		p.velocity = Vector3.ZERO
		var vis := p.get_node_or_null("Visual") as Node3D
		if vis:
			vis.global_rotation = Vector3(0, ship.global_rotation.y, 0)
	if camera == null:
		camera = Camera3D.new()
		camera.name = "HelmCamera"
		camera.far = 4000.0
		camera.fov = 62.0
		add_child(camera)
	camera.global_transform = _camera_target()
	camera.make_current()
	_panel.visible = true
	Events.ui_open = true
	if HudStyle.using_gamepad():
		Events.notify(HudStyle.keys_plain("You take the wheel. Left stick up/down throttle, left/right steer, {jump} climb, {crouch} sink."))
	else:
		Events.notify("You take the wheel. %s/%s throttle, %s/%s steer, %s climb, %s sink." % [HudStyle.key_name("move_forward"),
			HudStyle.key_name("move_back"), HudStyle.key_name("move_left"), HudStyle.key_name("move_right"),
			HudStyle.key_name("jump"), HudStyle.key_name("crouch")])


func _exit() -> void:
	piloting = false
	_clear_dock_hint()
	_panel.visible = false
	if camera:
		camera.current = false
	var p := _local_player()
	if p and p.get("camera") is Camera3D:
		(p.camera as Camera3D).make_current()
	if not _hud_busy():
		Events.ui_open = false


## Takes down the "Close enough to dock" hint this helm showed, if it still shows.
func _clear_dock_hint() -> void:
	if _dock_hint == "":
		return
	var hud := get_tree().get_first_node_in_group("hud")
	var obj: Variant = hud.get("objective") if hud else null
	if obj is Node and (obj as Node).has_method("clear_hint"):
		(obj as Node).call("clear_hint", _dock_hint)
	_dock_hint = ""


## Ask to leave the helm (the host decides; we let go here at once).
func leave() -> void:
	_action("leave")
	_letting_go = 2.0
	_exit()


func _action(what: String) -> void:
	var flight := _flight()
	if multiplayer.is_server():
		flight.helm_action(_local_peer(), what)
	else:
		_net().request_helm(what)


# --- Controls ------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not piloting or _hud_busy():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		_orbit.x = clampf(_orbit.x - rel.x * 0.004, -1.2, 1.2)
		_orbit.y = clampf(_orbit.y + rel.y * 0.003, -0.25, 0.6)
		_orbit_idle = 0.0
	elif event.is_action_pressed("interact"):
		var flight := _flight()
		if flight.dock_candidate() != null:
			_action("dock")
		else:
			leave()
	elif event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("pause"):
		leave()
	elif InputMap.has_action("helm_map") and event.is_action_pressed("helm_map"):
		Events.request_map()
	else:
		return
	get_viewport().set_input_as_handled()


func _set_throttle(v: int) -> void:
	_throttle = clampi(v, -1, FlightScript.max_throttle())
	_send(true)


func _physics_process(delta: float) -> void:
	if not piloting:
		return
	var fl := _flight()
	if fl and int(fl.throttle_serial) != _throttle_serial:
		_throttle_serial = int(fl.throttle_serial)
		_throttle = int(fl.throttle)
	if _hud_busy():
		_turn = 0.0
		_lift = 0.0
	else:
		# One throttle step per push: keys tap, the stick has to come back
		# towards the middle before it steps again.
		var t := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		if _throttle_armed and absf(t) >= 0.6:
			_throttle_armed = false
			_set_throttle(_throttle + (1 if t > 0.0 else -1))
		elif absf(t) < 0.3:
			_throttle_armed = true
		# The right stick looks around the ship (like the mouse).
		if InputMap.has_action("look_left"):
			var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
			if look.length() > 0.15:
				_orbit.x = clampf(_orbit.x - look.x * 1.6 * delta, -1.2, 1.2)
				_orbit.y = clampf(_orbit.y + look.y * 1.0 * delta, -0.25, 0.6)
				_orbit_idle = 0.0
		_turn = Input.get_axis("move_left", "move_right")
		var up := 1.0 if Input.is_action_pressed("jump") else 0.0
		var down := 1.0 if InputMap.has_action("crouch") and Input.is_action_pressed("crouch") else 0.0
		_lift = up - down
	_send_timer -= delta
	_send(_send_timer <= 0.0)


func _send(now: bool) -> void:
	var flight := _flight()
	if flight == null:
		return
	if _throttle == 4:
		var ach := get_node_or_null("/root/Achievements")
		if ach and ach.has_method("unlock"):
			ach.unlock("full_steam")  # this machine's pilot; unlock() ignores repeats
	if multiplayer.is_server():
		flight.set_input(_local_peer(), _throttle, _turn, _lift)
	elif now:
		_send_timer = SEND_INTERVAL
		_net().send_helm_input(_throttle, _turn, _lift)


## Test helper: steer as if keys were held (throttle step, wheel, lift).
func test_controls(throttle_step: int, wheel: float, climb: float) -> void:
	_throttle = clampi(throttle_step, -1, FlightScript.max_throttle())
	_turn = wheel
	_lift = climb
	_send(true)


func _hud_busy() -> bool:
	var hud := get_tree().current_scene.get_node_or_null("HUD") if get_tree().current_scene else null
	if hud == null:
		return false
	for key in ["_map_panel", "_dialogue_panel", "_options_panel", "_workshop_panel", "_archive_panel"]:
		var c: Variant = hud.get(key)
		if c is Control and (c as Control).visible:
			return true
	var menus := get_node_or_null("/root/Menus")
	return menus != null and menus.has_method("is_open") and menus.is_open()


# --- Chase camera ------------------------------------------------------------------

func _camera_target() -> Transform3D:
	var yaw := ship.global_rotation.y + _orbit.x
	var pitch := CAM_PITCH + _orbit.y
	var look := ship.global_position + Vector3(0, 16, 0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var pos := look + dir * CAM_DISTANCE
	pos.y = maxf(pos.y, 3.0)
	return Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)


func _update_camera(delta: float) -> void:
	_orbit_idle += delta
	if _orbit_idle > 2.5:
		_orbit = _orbit.lerp(Vector2.ZERO, 1.0 - exp(-1.2 * delta))
	var want := _camera_target()
	var k := 1.0 - exp(-4.0 * delta)
	var pos := camera.global_position.lerp(want.origin, k)
	var look := ship.global_position + Vector3(0, 16, 0)
	camera.global_transform = Transform3D(Basis.looking_at(look - pos, Vector3.UP), pos)


# --- Helm HUD ------------------------------------------------------------------------

## Screen pixels the helm panel takes at the bottom while it shows, so the
## HUD's toasts and subtitles sit above it (playtest round 4, B15).
func screen_gap() -> float:
	if _panel == null or not _panel.visible or not _hud.visible:
		return 0.0
	return _panel.size.y + 30.0


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HelmHUD"
	_hud.layer = 4
	add_child(_hud)
	_panel = HudStyle.panel(HudStyle.PANEL_BG, 16, 2, 12)
	_panel.name = "HelmPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -430
	_panel.offset_right = 430
	_panel.offset_top = -24
	_panel.offset_bottom = -24
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.visible = false
	_hud.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)
	_top = HudStyle.label("", 24, true, HudStyle.GOLD)
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_top)
	_mid = HudStyle.label("", 21)  # round 6: one size up (was 19)
	_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_mid)
	_dock = HudStyle.label("", 21, true, HudStyle.GREEN)
	_dock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_dock)
	_hint = HudStyle.rich(19, 820)  # control legend; round 6: one size up (was 16, "especially small")
	box.add_child(_hint)
	FlightArt.style_helm(_hud, _panel, self)  # art: brass frame, compass and telegraph dials


const COMPASS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]


static func compass(deg: float) -> String:
	return COMPASS[int(round(fposmod(deg, 360.0) / 45.0)) % 8]


func _update_hud() -> void:
	var flight := _flight()
	var bars := ""
	for i in range(1, FlightScript.max_throttle() + 1):
		bars += "■" if _throttle >= i else "□"
	var tname: String = FlightScript.THROTTLE_NAMES.get(_throttle, "")
	var hdg: float = flight.heading()
	_top.text = "%s  %s     Altitude %d m     Heading %03d° %s     %d m/s" % [tname, bars if _throttle >= 0 else "◄",
		int(ship.global_position.y), int(hdg), compass(hdg), int(absf(float(flight.speed)))]
	var near: Node3D = flight.nearest_anchor()
	var where := ""
	if near:
		var to := near.global_position - ship.global_position
		var bearing := fposmod(rad_to_deg(atan2(to.x, -to.z)), 360.0)
		where = "%s: %d m %s" % [near.island_name, int(Vector2(to.x, to.z).length()), compass(bearing)]
		if not near.is_reachable():
			where += " (locked)"
	if flight.in_stream:
		where += "     Riding a wind stream!"
	if not flight.free_flight and ship.current_anchor:
		where = "Anchored at %s. Throttle or climb to cast off." % ship.current_anchor.island_name
	_mid.text = where
	var cand: Node3D = flight.dock_candidate()
	var line := _dock_line(flight, near, cand)
	_dock.text = line[0]
	_dock_ready = bool(line[1])
	_dock.add_theme_color_override("font_color", HudStyle.GREEN if _dock_ready else HudStyle.CORAL)
	_dock.add_theme_font_size_override("font_size", DOCK_READY_SIZE if _dock_ready else 21)
	# Round 7: "you can dock now" pulses so it can't be missed, and the hint
	# line says so once when it first becomes possible near an island (this
	# machine's HUD only).
	_dock.modulate.a = (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)) if cand else 1.0
	if cand and cand != _dock_told:
		_dock_told = cand
		var hud := get_tree().get_first_node_in_group("hud")
		var obj: Variant = hud.get("objective") if hud else null
		if obj is Node and (obj as Node).has_method("show_hint"):
			_dock_hint = "Close enough to dock at %s: {interact}" % cand.island_name
			(obj as Node).call("show_hint", _dock_hint, false, 6.0)
	if cand == null and _dock_hint != "":
		_clear_dock_hint()  # round 10 (B2): drifted off, the hint is no longer true
	if cand == null and near and Vector2(near.global_position.x - ship.global_position.x, near.global_position.z - ship.global_position.z).length() > FlightScript.DOCK_HINT_RANGE:
		_dock_told = null
	_dock.visible = _dock.text != ""
	var esc := "{pause}" if HudStyle.using_gamepad() else "Esc"
	var leave_key := ("{interact} / %s leave" % esc) if cand == null else ("%s leave" % esc)
	var map_key := "  {helm_map} map (autopilot)" if InputMap.has_action("helm_map") else ""
	var steer := "{move_forward}{move_back} throttle  {move_left}{move_right} wheel"
	if HudStyle.using_gamepad():
		steer = "{move} throttle and wheel  {look} look"
	var hint := "[center]" + HudStyle.keyify(steer + "  {jump} climb  {crouch} sink" + map_key + "  " + leave_key) + "[/center]"
	if _hint.text != hint:
		_hint.text = hint


## The helm's dock line: [text, ready]. Round 7 (video 4:03-4:27, 3:13): near
## an island it always says what docking needs (closer, lower, slower), and a
## locked island or a sea's wall names the upgrade that opens it.
func _dock_line(flight: Node, near: Node3D, cand: Node3D) -> Array:
	if flight.docking:
		return ["Docking at %s..." % flight.docking.island_name, true]
	if cand:
		return ["%s: Dock at %s (the gangway comes down)" % [HudStyle.key_name("interact"), cand.island_name], true]
	if not flight.free_flight or ship.traveling:
		return ["", false]
	var sea: String = flight.barrier_sea if flight.barrier_stopping() else ""
	if sea != "":
		var info: Dictionary = UpgradesDB.SEAS.get(sea, {})
		var up: Dictionary = UpgradesDB.upgrade(str(info.get("upgrade", "")))
		return ["%s turns her back: the %s needs the %s (Nell builds it at the workbench)." % [str(info.get("barrier", "The weather")).capitalize(),
			str(info.get("name", "sea")), str(up.get("name", "right upgrade")).to_lower()], false]
	if near == null:
		return ["", false]
	var to := near.global_position - ship.global_position
	var flat := Vector2(to.x, to.z).length()
	var problem: String = flight.dock_problem(near)
	if problem == "locked":
		if flat > SkyDB.BARRIER_RADIUS + 190.0:
			return ["", false]
		return ["%s is locked. %s Nell builds it at the workbench." % [near.island_name, near.locked_reason()], false]
	if flat > FlightScript.DOCK_HINT_RANGE:
		return ["", false]
	match problem:
		"far":
			var bearing := fposmod(rad_to_deg(atan2(to.x, -to.z)), 360.0)
			return ["To dock at %s: fly to its anchor, %d m %s (dock within %d m)." % [near.island_name, int(flat), compass(bearing), int(FlightScript.DOCK_RANGE)], false]
		"high":
			return ["To dock at %s: sink lower (%s), %d m above the anchor." % [near.island_name, HudStyle.key_name("crouch"), int(ship.global_position.y - near.global_position.y)], false]
		"fast":
			return ["To dock at %s: slow down to %d m/s or less (throttle to Slow or Stop)." % [near.island_name, int(FlightScript.DOCK_MAX_SPEED)], false]
	return ["", false]


# --- Overboard ----------------------------------------------------------------------

## Our own player fell into the open sea far from any island: the crew fishes
## them out with a net (funny, never a fail state).
func _check_overboard(delta: float) -> void:
	var p := _local_player()
	if p == null or not bool(p.get("is_swimming")):
		_overboard = 0.0
		return
	# Far from every island (centres are 80 m in front of their anchors).
	var far := true
	for a in get_tree().get_nodes_in_group("anchor"):
		var c: Vector3 = (a as Node3D).global_transform * Vector3(0, 0, -80)
		if Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length() < 220.0:
			far = false
			break
	if not far:
		_overboard = 0.0
		return
	_overboard += delta
	if _overboard > 2.5:
		_overboard = 0.0
		p.global_position = ship.to_global(Vector3(-2, 8.6, 6))
		p.velocity = Vector3.ZERO
		Events.notify("Splash! The crew fishes you out with a big net and plonks you back on deck.")
		var ach := get_node_or_null("/root/Achievements")
		if ach:
			ach.unlock("man_overboard")
