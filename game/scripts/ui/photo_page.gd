extends VBoxContainer
## Local, read-only notebook spread. One outstanding read across page turns,
## never more than six displayed textures. The worker never touches the tree.
signal closed

const PER_PAGE := 6
var files: Array[String] = []
var index := 0
var large := false
var grid := GridContainer.new()
var count := HudStyle.ink_label("", 17, true)
var back := HudStyle.paper_button("Field notes")
var prev := HudStyle.paper_button("Previous")
var next := HudStyle.paper_button("Next")
var hint := HudStyle.ink_label("", 16, false, HudStyle.INK_MUTED)
var job: ReadPrint
var task := -1
var pending: Array[ReadPrint] = []
var generation := 0

class ReadPrint:
	var path := ""
	var slot := 0
	var generation := 0
	var full := false
	var image: Image
	var listing: Array[String] = []

	func read() -> void:
		if path.is_empty():
			listing = PhotoAlbum.list()
			listing.reverse()
			return
		var file := FileAccess.open(path, FileAccess.READ)
		# Generous decode limits (guesses) for damaged or unrelated PNGs.
		if not file or file.get_length() < 45 or file.get_length() > 128*1024*1024:
			return
		file.big_endian = true
		if file.get_32() != 0x89504e47 or file.get_32() != 0x0d0a1a0a:
			return
		file.seek(16)
		var w := file.get_32()
		var h := file.get_32()
		if w < 1 or h < 1 or w > 16384 or h > 16384 or w*h > 64000000:
			return
		file.seek(0)
		var img := Image.new()
		if img.load_png_from_buffer(file.get_buffer(file.get_length())) != OK or img.is_empty():
			return
		var scale := minf(1.0, (1920.0 if full else 448.0) / maxi(w,h))
		if scale < 1.0:
			img.resize(maxi(1,roundi(w*scale)), maxi(1,roundi(h*scale)), Image.INTERPOLATE_BILINEAR)
		image = img

func _ready() -> void:
	add_theme_constant_override("separation", 14)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 16)
	add_child(bar)
	bar.add_child(back)
	var title := HudStyle.ink_label("Photographs", 28, true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(title)
	bar.add_child(prev)
	bar.add_child(count)
	bar.add_child(next)
	back.pressed.connect(step_back)
	prev.pressed.connect(turn.bind(-1))
	next.pressed.connect(turn.bind(1))
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 22)
	add_child(grid)
	add_child(hint)
	visibility_changed.connect(_visibility)
	set_process(false)

func _visibility() -> void:
	if not is_visible_in_tree():
		reset()

func reset() -> void:
	generation += 1
	pending.clear()
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

func open() -> void:
	show()
	reset()
	files.clear()
	index = 0
	large = false
	back.text = "Field notes"
	count.text = ""
	prev.hide()
	next.hide()
	hint.text = "Finding photographs…"
	queue_read("",0)
	_pad_focus(back)

func queue_read(path: String, slot: int) -> void:
	var request := ReadPrint.new()
	request.generation = generation
	request.path = path
	request.slot = slot
	request.full = large
	pending.append(request)
	set_process(true)

func _process(_delta: float) -> void:
	if task >= 0:
		if not WorkerThreadPool.is_task_completed(task):
			return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		if job.generation == generation:
			if job.path.is_empty():
				files = job.listing
				display(0,false)
			else:
				var tile := grid.get_child(job.slot) as Button
				if job.image:
					var print_image := tile.get_node("Print") as TextureRect
					print_image.texture = ImageTexture.create_from_image(job.image)
					tile.text = ""
				else:
					tile.text = "Photo unavailable"
		job = null
	if pending.is_empty():
		set_process(false)
	else:
		job = pending.pop_front()
		task = WorkerThreadPool.add_task(job.read, true)

func _exit_tree() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)

func turn(dir: int) -> void:
	if files.is_empty():
		return
	var step := 1 if large else PER_PAGE
	var pages := ceili(float(files.size()) / step)
	display(wrapi(index / step + dir,0,pages)*step,large)

func step_back() -> void:
	if large:
		display(index,false)
	else:
		hide()
		closed.emit()

func display(which: int, full: bool) -> void:
	reset()
	index = which
	large = full
	grid.columns = 1 if large else 3
	var step := 1 if large else PER_PAGE
	var start := (index / step)*step
	var pages := ceili(float(files.size())/step)
	back.text = "All photos" if large else "Field notes"
	count.text = "%d of %d" % [1+index/step,pages] if pages else ""
	prev.visible = pages > 1
	next.visible = pages > 1
	var controls := "{tab_prev} / {tab_next}  Turn page      " if pages > 1 and HudStyle.using_gamepad() else ""
	hint.text = HudStyle.keys_plain(controls + ("{back}  All photos" if large else "{accept}  Enlarge      {back}  Field notes"))
	if files.is_empty():
		grid.columns = 1
		var empty := HudStyle.ink_label("No photographs yet", 26, true)
		empty.size_flags_horizontal = SIZE_EXPAND_FILL
		empty.size_flags_vertical = SIZE_EXPAND_FILL
		empty.add_theme_color_override("font_color",HudStyle.INK_MUTED)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(empty)
		hint.text = HudStyle.keys_plain("Out in the world, use {photo} to raise the camera and {interact} to take a photo.")
		_pad_focus(back)
		return
	for i in range(start, mini(start+step,files.size())):
		var tile := make_print(files[i])
		grid.add_child(tile)
		if large:
			tile.pressed.connect(step_back)
		else:
			tile.pressed.connect(display.bind(i,true))
		queue_read(files[i],i-start)
	_pad_focus(grid.get_child(index-start))

func _pad_focus(control: Control) -> void:
	if is_visible_in_tree():
		control.grab_focus()

func make_print(path: String) -> Button:
	var tile := HudStyle.paper_button("Developing…",16)
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.size_flags_vertical = SIZE_EXPAND_FILL
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#fffcf4")
	paper.shadow_color = Color(HudStyle.LEATHER,0.28)
	paper.shadow_size = 4
	paper.shadow_offset = Vector2(1,3)
	tile.add_theme_stylebox_override("normal",paper)
	var preview := TextureRect.new()
	preview.name = "Print"
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tile.add_child(preview)
	preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,10)
	preview.offset_bottom = -32
	var name_parts := path.get_file().get_basename().trim_prefix("pelicarn_").split("_")
	var caption := name_parts[0]
	if name_parts.size() > 1 and name_parts[1].length() == 6 and name_parts[1].is_valid_int():
		caption += "    " + name_parts[1].left(2) + ":" + name_parts[1].substr(2,2)
	else:
		caption = path.get_file().get_basename().replace("_"," ").capitalize()
	var label := HudStyle.ink_label(caption,15,true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.add_child(label)
	label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	label.offset_bottom = -5
	label.offset_top = -29
	var tape := ColorRect.new()
	tape.mouse_filter = MOUSE_FILTER_IGNORE
	tape.color = Color("e6c789bb")
	tile.add_child(tape)
	tape.set_anchors_preset(PRESET_CENTER_TOP)
	tape.size = Vector2(82,17)
	tape.position = Vector2(tile.size.x/2-41,-6)
	tape.rotation = -0.035
	return tile
