extends CanvasLayer
## Local close-up and controls. The host owns the turn, including its clock.
var job: String
var dirs := DirInput.new()
var page: PanelContainer
var title: Label
var hint: RichTextLabel
var board: Control
var camera: Camera3D
var previous: Camera3D
var player_model: Node3D
var was_visible := true
@onready var jobs: Node = get_parent()


func _ready() -> void:
	layer = 20
	Events.ui_open = true
	add_to_group("care_strip")
	page = HudStyle.page(22)
	add_child(page)
	page.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	page.offset_left = 0
	page.offset_right = 0
	page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	page.grow_vertical = Control.GROW_DIRECTION_BEGIN
	page.offset_top = -32
	page.offset_bottom = -32
	var box := VBoxContainer.new()
	page.add_child(box)
	title = HudStyle.ink_label("", 26, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	board = Control.new()
	board.custom_minimum_size = Vector2(680, 43)
	board.draw.connect(_draw_board)
	box.add_child(board)
	hint = HudStyle.ink_rich(21, 680)
	box.add_child(hint)
	HudStyle.open_anim(page)
	previous = get_viewport().get_camera_3d()
	player_model = Net.local_player().get_node("Visual")
	was_visible = player_model.visible
	player_model.hide()
	camera = Camera3D.new()
	jobs.ship.add_child(camera)
	var spot := jobs.get_node_or_null(job) as Node3D
	var focus: Vector3
	if spot:
		var offset := 0.53 if job == "coal" else 0.0
		focus = spot.to_global(Vector3(offset, 0.62, 0.12))
		camera.global_position = spot.to_global(Vector3(offset - 0.46, 1.64, 2.12))
		if job == "coal":
			# Stay on the near side of the greenhouse ribs.
			focus = spot.to_global(Vector3(0.52, 0.59, 0.22))
			camera.global_position = spot.to_global(Vector3(0.18, 2.25, 1.42))
	else:
		var pen := jobs.ship.get_node(jobs.escape_pen) as Node3D
		focus = pen.to_global(Vector3(0, 0.16, -7.3))
		camera.global_position = pen.to_global(Vector3(0, 1.1, -9.35))
	camera.look_at(focus, jobs.ship.global_basis.y)
	camera.fov = 67 if job == "coal" else 58
	camera.make_current()


func screen_gap() -> float:
	return page.size.y + 42


func close() -> void:
	if is_instance_valid(previous):
		previous.make_current()
	if is_instance_valid(player_model):
		player_model.visible = was_visible
	camera.queue_free()
	Events.ui_open = false
	hide()
	queue_free()


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion():
		return
	var key := dirs.pressed(event)
	if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("ui_cancel"):
		key = 5
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		key = 4
	if key >= 0:
		jobs.move_hand(job, key)
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not jobs.rounds.has(job):
		return
	var r: Dictionary = jobs.rounds[job]
	var text := ""
	match job:
		"coal":
			text = "{move}  Down to scoop, up to tip in the green"
		"bellows": text = "{interact}  Pump as the needle crosses green"
		"patch": text = "{move}  Aim at the leak    {interact}  Hammer"
		"catch": text = "{move}  Left or right to follow    {interact}  Scoop"
	var units: String = {"coal": "loads", "bellows": "pumps", "patch": "rivets", "catch": "gentle scoops"}[job]
	title.text = "%s     ·     %ds     ·     %s  %d" % [jobs.TITLES[job], ceili(jobs.SECONDS - r.t), units, r.hits]
	hint.text = "[center]" + HudStyle.keyify(text + "      {back}  Leave") + "[/center]"
	board.queue_redraw()


func _draw_board() -> void:
	if not jobs.rounds.has(job):
		return
	var r: Dictionary = jobs.rounds[job]
	var t: float = jobs.display_time(r)
	var mid := board.size / 2
	var aim := mid.x
	var target := mid.x
	var width := 158.0
	match job:
		"coal":
			aim += (jobs.coal_phase(t) - 0.5) * 440
			target += 103
			width = 234
		"bellows":
			aim += jobs.pressure(t) * 220
			width = 202
		"patch":
			width = 79
			target += (jobs.leak(int(t / 1.5)) - 1.5) * 112
			aim += (r.aim - 1.5) * 112
		"catch":
			target += jobs.scamper(t) * 110
			aim += r.aim * 110
			width = 187
	board.draw_line(mid - Vector2(220, 0), mid + Vector2(220, 0), HudStyle.BRASS_INK, 5)
	board.draw_rect(Rect2(target - width/2, mid.y - 10, width, 20), HudStyle.VERDIGRIS)
	board.draw_circle(Vector2(aim, mid.y), 13, HudStyle.INK)
	board.draw_circle(Vector2(aim, mid.y), 8, HudStyle.PAPER)
	if job == "patch":
		for i in 4:
			var p := mid + Vector2((i - 1.5) * 112, 0)
			var d := Vector2.UP.rotated(i * PI / 2)
			board.draw_line(p - d * 6, p + d * 6, HudStyle.INK, 2)
			for side: int in [-1, 1]:
				board.draw_line(p + d * 6, p + d.orthogonal() * side * 5, HudStyle.INK, 2)
