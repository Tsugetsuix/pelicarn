class_name InteractFX
extends RefCounted
## Small "feel" effects for interactions: the focus glow, squash and pop
## tweens, easing a thing's looks from one place to another, and floating
## text. Everything here only touches looks (visual children, overlays,
## temporary labels), never game state, so tests and saves are unaffected.

const HIGHLIGHT_SHADER := preload("res://shaders/interact_highlight.gdshader")
const OUTLINE_SHADER := preload("res://shaders/interact_outline.gdshader")

const _META_PREV_OVERLAY := &"_fx_prev_overlay"
const _META_BASE_POS := &"_fx_base_pos"
const _META_BASE_SCALE := &"_fx_base_scale"
const _META_POS_TWEEN := &"_fx_pos_tween"
const _META_SCALE_TWEEN := &"_fx_scale_tween"

static var _highlight_material: ShaderMaterial = null


## The shared focus material (one for everything, so it costs almost nothing).
## Romke's playtest: the warm rim glow washed things out and hid faces, so
## focus is now only a thin brass outline behind the object; its own colours
## stay untouched. (HIGHLIGHT_SHADER, the old glow, is kept but unused.)
static func highlight_material() -> ShaderMaterial:
	if _highlight_material == null or not is_instance_valid(_highlight_material):
		_highlight_material = ShaderMaterial.new()
		_highlight_material.shader = OUTLINE_SHADER
	return _highlight_material


## People (NPCs, crew, guides) get no outline at all: their faces must stay
## clear while you talk to them; the floating prompt says you can.
static func is_person(target: Node) -> bool:
	var sc: Script = target.get_script() as Script
	return sc != null and sc.resource_path.begins_with("res://scripts/npc/")


# --- Focus glow -----------------------------------------------------------

## Turns the rim glow on or off for everything drawn under `target`.
## Whatever overlay a mesh had before is remembered and put back. Turning it
## on again is harmless: only meshes that aren't lit yet are touched.
static func set_highlight(target: Node, on: bool) -> void:
	if target == null or not is_instance_valid(target):
		return
	var newly_lit := 0
	for g in highlight_geometry(target):
		if on:
			if g.has_meta(_META_PREV_OVERLAY):
				continue
			newly_lit += 1
			# Wrapped in an array: set_meta(null) would delete the meta.
			g.set_meta(_META_PREV_OVERLAY, [g.material_overlay])
			g.material_overlay = highlight_material()
		elif g.has_meta(_META_PREV_OVERLAY):
			var prev: Array = g.get_meta(_META_PREV_OVERLAY)
			g.material_overlay = prev[0] as Material
			g.remove_meta(_META_PREV_OVERLAY)
	# Take the glow off if the thing leaves the world while lit (e.g. when
	# the game closes), so no mesh is freed still wearing it.
	var cleanup := Callable(InteractFX, "_on_lit_exiting").bind(target)
	if on:
		if not target.tree_exiting.is_connected(cleanup):
			target.tree_exiting.connect(cleanup, CONNECT_ONE_SHOT)
	elif target.tree_exiting.is_connected(cleanup):
		target.tree_exiting.disconnect(cleanup)
	if newly_lit > 0 and target is Node3D:
		pop(target as Node3D)


static func _on_lit_exiting(target: Node) -> void:
	set_highlight(target, false)


## True if any mesh under `target` currently shows the glow.
static func is_highlighted(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	for g in highlight_geometry(target):
		if g.material_overlay == highlight_material():
			return true
	return false


## Meshes that should glow: drawn geometry, not text, particles, or other
## interactable things that happen to sit inside this one.
static func highlight_geometry(target: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	if is_person(target):
		return out
	for n in target.find_children("*", "GeometryInstance3D", true, false):
		if n is Label3D or n is SpriteBase3D or n is GPUParticles3D or n is CPUParticles3D:
			continue
		if _inside_other_interactable(n, target):
			continue
		out.append(n as GeometryInstance3D)
	return out


static func _inside_other_interactable(n: Node, target: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != target:
		if p.is_in_group("interactable"):
			return true
		p = p.get_parent()
	return false


# --- Squash, pop and press ------------------------------------------------

## Direct children that make up how a thing looks: safe to move and scale.
## Skips collision, labels, hidden placeholders and CSG (which may carry
## collision of its own).
static func visual_children(target: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in target.get_children():
		var n := c as Node3D
		if n == null or n is CollisionShape3D or n is Label3D or n is SpriteBase3D or n is CSGShape3D:
			continue
		if not n.visible or n.is_in_group("interactable") or n.top_level:
			continue
		out.append(n)
	return out


## A quick friendly "boing" when something comes into focus.
static func pop(target: Node3D, amount: float = 0.06, time: float = 0.22) -> void:
	squash(visual_children(target), Vector3.ONE * (1.0 + amount), time)


## A little press-down when a station is used.
static func press(target: Node3D) -> void:
	squash(visual_children(target), Vector3(1.07, 0.86, 1.07), 0.26)


## Scales each node to its rest scale times `peak`, then springs back.
## The rest scale is remembered, so overlapping calls never drift.
static func squash(nodes: Array[Node3D], peak: Vector3, time: float) -> void:
	for n in nodes:
		var base := _begin_scale(n)
		var tw := n.create_tween()
		n.set_meta(_META_SCALE_TWEEN, tw)
		tw.tween_property(n, "scale", base * peak, time * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "scale", base, time * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_end_scale.bind(n))


## A hop: up a little and back down, with a stretch then a squash.
static func hop(n: Node3D, height: float = 0.16, time: float = 0.34) -> void:
	if n == null:
		return
	var base_pos := _begin_pos(n)
	var base_scale := _begin_scale(n)
	var tw := n.create_tween()
	n.set_meta(_META_POS_TWEEN, tw)
	tw.tween_property(n, "position", base_pos + Vector3.UP * height, time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position", base_pos, time * 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_end_pos.bind(n))
	var ts := n.create_tween()
	n.set_meta(_META_SCALE_TWEEN, ts)
	ts.tween_property(n, "scale", base_scale * Vector3(0.88, 1.18, 0.88), time * 0.3)
	ts.tween_property(n, "scale", base_scale * Vector3(1.12, 0.86, 1.12), time * 0.35)
	ts.tween_property(n, "scale", base_scale, time * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ts.tween_callback(_end_scale.bind(n))


## Makes `target` look like it starts at `from_global` and eases into place.
## The node itself is already where it belongs; only its visual children
## slide in, so the game state is final straight away.
static func ease_visual_from(target: Node3D, from_global: Vector3, time: float = 0.18,
		trans: Tween.TransitionType = Tween.TRANS_CUBIC, ease_type: Tween.EaseType = Tween.EASE_OUT) -> void:
	var offset := target.to_local(from_global)
	if offset.length() < 0.01:
		return
	for n in visual_children(target):
		var base := _begin_pos(n)
		n.position = base + offset
		var tw := n.create_tween()
		n.set_meta(_META_POS_TWEEN, tw)
		tw.tween_property(n, "position", base, time).set_trans(trans).set_ease(ease_type)
		tw.tween_callback(_end_pos.bind(n))


## Stops any running look-tweens on `target`'s children and puts them back.
static func settle(target: Node3D) -> void:
	for n in visual_children(target):
		_begin_pos(n)
		_begin_scale(n)
		_end_pos(n)
		_end_scale(n)


static func _begin_pos(n: Node3D) -> Vector3:
	var tw: Tween = n.get_meta(_META_POS_TWEEN) as Tween if n.has_meta(_META_POS_TWEEN) else null
	if tw != null and tw.is_valid():
		tw.kill()
		n.position = n.get_meta(_META_BASE_POS, n.position)
	n.set_meta(_META_BASE_POS, n.position)
	return n.position


static func _end_pos(n: Node3D) -> void:
	if is_instance_valid(n) and n.has_meta(_META_POS_TWEEN):
		n.remove_meta(_META_POS_TWEEN)
	if is_instance_valid(n) and n.has_meta(_META_BASE_POS):
		n.remove_meta(_META_BASE_POS)


static func _begin_scale(n: Node3D) -> Vector3:
	var tw: Tween = n.get_meta(_META_SCALE_TWEEN) as Tween if n.has_meta(_META_SCALE_TWEEN) else null
	if tw != null and tw.is_valid():
		tw.kill()
		n.scale = n.get_meta(_META_BASE_SCALE, n.scale)
	n.set_meta(_META_BASE_SCALE, n.scale)
	return n.scale


static func _end_scale(n: Node3D) -> void:
	if is_instance_valid(n) and n.has_meta(_META_SCALE_TWEEN):
		n.remove_meta(_META_SCALE_TWEEN)
	if is_instance_valid(n) and n.has_meta(_META_BASE_SCALE):
		n.remove_meta(_META_BASE_SCALE)


# --- Floating text --------------------------------------------------------

## Sound words are shown by sound, motion and puffs instead of text (UI
## overhaul): float_text with one of these only pops the thing.
const SOUND_WORDS := ["slips away!", "wriggle!", "Zzz", "Rested", "Swish!", "Splash!", "Sploosh!", "Full!",
	"Noted!", "New species!", "Put back", "Hung up", "Scooped out", "Steady..."]


## A short line of text that rises from `at` and fades away, e.g. "Nook: a
## dark burrow nook". It is parented to `at`, so it travels with the ship.
## Kept small and quiet; pure sound words only pop `at` (see SOUND_WORDS).
static func float_text(at: Node3D, text: String, height: float = 1.7,
		color: Color = Color(1.0, 0.93, 0.72)) -> Label3D:
	if at == null or not at.is_inside_tree():
		return null
	if text in SOUND_WORDS:
		pop(at, 0.08, 0.24)
		return null
	var label := Label3D.new()
	label.name = "FloatText"
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 12
	label.outline_modulate = Color(0.12, 0.07, 0.03, 1.0)
	label.modulate = color
	label.pixel_size = 0.0042
	label.no_depth_test = true
	label.render_priority = 10
	label.outline_render_priority = 9
	label.position = Vector3(0, height, 0)
	label.scale = Vector3.ONE * 0.6
	label.add_to_group("float_text")
	at.add_child(label)
	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "position:y", height + 0.5, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.6).set_delay(1.2)
	tw.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.6).set_delay(1.2)
	tw.tween_callback(label.queue_free)
	return label
