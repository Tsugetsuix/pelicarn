extends Node3D
## A bird hide made from the wreckage the crew cleared (content plan after
## round 7, feature 2, 2026-12-15). Built by the Restoration autoload on every
## machine at the spot the host worked out (`_geo.hides`, RestoreDB.HIDES),
## shown only once its patch is mended (so old saves with the beach already
## cleared get it too; nothing new is saved, no salvage is used twice).
##
## Looks: a low screen of the same planks, crate, barrel and rope the crew
## hauled to the crate (rope lashed round the posts), with a viewing slot at
## crouching eye height and the broken crate behind it for a seat. The front
## (+z, local) faces the beach where the gulls are.
##
## Play: a crouched player behind the screen is much quieter to healthy wild
## animals on the far side (`covers()`, used by CreatureBrain.noise_of);
## standing, running or coming round the open side still scares them, and hurt
## animals are not fooled (catching stays the same). The host now and then
## sends one calm gull of the beach group to forage at the fish scraps in
## front of the screen (`FORAGE`), so there is something to watch up close.
##
## Nodes for the art pass: Screen (Plank<n>, PostL/PostR, Lashing<n>), Seat,
## Barrel, Scraps, Body (collision). Numbers are guesses.

const SCREEN_W := 3.2
const PLANK_H := 0.2
## Plank rows from the ground; the gap at SLOT_ROW is the viewing slot.
const ROWS := 7
const SLOT_ROW := 4
const POST_H := 1.75
## Noise of a crouched, covered player, times this (CreatureBrain.noise_of).
const NOISE_MULT := 0.3
## The covered space behind the screen (m): depth back, and the half width
## (screen half plus a little).
const COVER_BACK := 3.2
const COVER_HALF := SCREEN_W * 0.5 + 0.5
## Fish scraps in front (local +z, m) and how often (s) the host looks for a
## gull to send there.
const FORAGE := 4.2
const FORAGE_EVERY := 15.0
const WOOD := Color(0.5, 0.38, 0.25)
const WOOD_DARK := Color(0.4, 0.3, 0.2)
const ROPE := Color(0.72, 0.62, 0.42)

@export var site_id := ""
## The species sent to forage in front (from RestoreDB.HIDES).
var forage_species := ""

var _body: StaticBody3D
var _shown := -1
var _tick := 0.0
var _forage_t := 5.0


func _ready() -> void:
	add_to_group("bird_hide")
	var info: Dictionary = RestoreDB.HIDES.get(site_id, {})
	forage_species = str(info.get("forage", ""))
	_build()
	_refresh()


func is_up() -> bool:
	var rest := get_node_or_null("/root/Restoration")
	return rest != null and rest.is_mended(site_id)


## True when a player at `pl_pos` is in the hide's cover and the animal at
## `animal_pos` is on the open side, so the screen is between them.
func covers(pl_pos: Vector3, animal_pos: Vector3) -> bool:
	if not visible:
		return false
	var pl := to_local(pl_pos)
	var an := to_local(animal_pos)
	if absf(pl.y) > 1.6:
		return false
	return pl.z < 0.1 and pl.z > -COVER_BACK and absf(pl.x) < COVER_HALF and an.z > 0.4


## Global point of the fish scraps in front.
func forage_point() -> Vector3:
	return to_global(Vector3(0, 0, FORAGE))


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_refresh()
	if visible and multiplayer.is_server() and forage_species != "":
		_forage_t -= delta
		if _forage_t <= 0.0:
			_forage_t = FORAGE_EVERY
			_send_forager()


func _refresh() -> void:
	var up := is_up()
	if int(up) == _shown:
		return
	_shown = int(up)
	visible = up
	if _body:
		for c in _body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = not up


## Host: if no gull is at the scraps, send the nearest calm one of the group.
func _send_forager() -> void:
	var at := forage_point()
	var best: Node3D = null
	var best_d := 30.0
	for n in get_tree().get_nodes_in_group("wildlife"):
		var c := n as Node3D
		if c == null or str(c.get("species_id")) != forage_species:
			continue
		var d := Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length()
		if d < 3.0:
			return
		var brain: Node = c.get_node_or_null("Brain")
		if brain and brain.has_method("wander_to") and d < best_d:
			best = c
			best_d = d
	if best:
		best.get_node("Brain").call("wander_to", at)


# --- Looks --------------------------------------------------------------------

func _box(parent: Node3D, n: String, size: Vector3, at: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = ArtKit.material(color, "wood")
	m.position = at
	m.rotation = rot
	parent.add_child(m)
	return m


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hide/" + site_id)
	var screen := Node3D.new()
	screen.name = "Screen"
	add_child(screen)
	# Planks, a little uneven, as salvaged wood is; the slot row left open.
	for r in ROWS:
		if r == SLOT_ROW:
			continue
		var y := PLANK_H * (r + 0.5) + 0.05
		var w := SCREEN_W - rng.randf_range(0.0, 0.35)
		var col := WOOD.lerp(WOOD_DARK, rng.randf())
		_box(screen, "Plank%d" % r, Vector3(w, PLANK_H * 0.92, 0.06), Vector3(rng.randf_range(-0.12, 0.12), y, rng.randf_range(-0.02, 0.02)),
			col, Vector3(0, rng.randf_range(-0.02, 0.02), rng.randf_range(-0.025, 0.025)))
	for s: float in [-1.0, 1.0]:
		var px: float = s * (SCREEN_W * 0.5 + 0.02)
		_box(screen, "Post" + ("L" if s < 0 else "R"), Vector3(0.14, POST_H, 0.14), Vector3(px, POST_H * 0.5, -0.08), WOOD_DARK, Vector3(0, 0, s * 0.04))
		# The reclaimed rope, lashed round each post.
		for k in 2:
			var t := MeshInstance3D.new()
			t.name = "Lashing%d" % (k + (0 if s < 0 else 2))
			var tm := TorusMesh.new()
			tm.inner_radius = 0.09
			tm.outer_radius = 0.14
			t.mesh = tm
			t.material_override = ArtKit.material(ROPE, "canvas")
			t.position = Vector3(px, 0.45 + k * 0.75, -0.08)
			t.rotation = Vector3(0, 0, rng.randf_range(-0.2, 0.2))
			screen.add_child(t)
	# A brace behind (so it reads as a built thing) and the crate seat.
	_box(screen, "Brace", Vector3(0.1, 1.5, 0.1), Vector3(-0.6, 0.55, -0.55), WOOD_DARK, Vector3(-0.75, 0, 0))
	_box(screen, "Brace2", Vector3(0.1, 1.5, 0.1), Vector3(0.6, 0.55, -0.55), WOOD_DARK, Vector3(-0.75, 0, 0))
	var seat := _box(self, "Seat", Vector3(0.5, 0.42, 0.5), Vector3(0.35, 0.21, -1.3), WOOD, Vector3(0, 0.35, 0.05))
	_box(seat, "Slat", Vector3(0.6, 0.05, 0.12), Vector3(0.05, 0.23, 0.05), WOOD_DARK, Vector3(0, 0.7, 0))
	var barrel := MeshInstance3D.new()
	barrel.name = "Barrel"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.26
	cyl.height = 0.62
	barrel.mesh = cyl
	barrel.material_override = ArtKit.material(WOOD, "wood")
	barrel.position = Vector3(-SCREEN_W * 0.5 - 0.35, 0.31, -0.3)
	add_child(barrel)
	# Fish scraps in front, where the gull comes to forage.
	var scraps := ArtKit.prop("clue_fish_scraps", false)
	if scraps:
		scraps.name = "Scraps"
		scraps.scale = Vector3.ONE * 0.6
		scraps.position = Vector3(0, 0, FORAGE)
		scraps.scene_file_path = ""  # decoration only: no collider from Solidify
		add_child(scraps)
	# Collision: the screen and its posts (the seat is a step, the barrel small).
	_body = StaticBody3D.new()
	_body.name = "Body"
	add_child(_body)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SCREEN_W + 0.2, POST_H, 0.24)
	cs.shape = shape
	cs.position = Vector3(0, POST_H * 0.5, -0.04)
	_body.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var shape2 := CylinderShape3D.new()
	shape2.radius = 0.27
	shape2.height = 0.62
	cs2.shape = shape2
	cs2.position = barrel.position
	_body.add_child(cs2)
	# The screen's foot stays on the ground on slopes (looks only).
	_settle.call_deferred()


func _settle() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 3, 0), global_position + Vector3(0, -3, 0))
	q.exclude = [_body.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position.y = (hit.position as Vector3).y
