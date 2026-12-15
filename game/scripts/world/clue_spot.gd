extends Node3D
## A place in the habitat where the player can discover something.
##
## Shows a small sparkle while the clue can be found. Some clues only show
## at certain hours (for example dusk), set with active_from / active_to.

@export var species_id: String = "puffin"
@export var need_id: String = "shelter"
## Hours the clue can be found. Both -1 means always.
@export var active_from: float = -1.0
@export var active_to: float = -1.0
@export var reach: float = 3.0

@onready var marker: Node3D = $Marker


func _ready() -> void:
	add_to_group("interactable")


func is_active() -> bool:
	if active_from < 0.0:
		return true
	var t := GameClock.time_of_day
	if active_from <= active_to:
		return t >= active_from and t < active_to
	return t >= active_from or t < active_to


func is_found() -> bool:
	return Archive.has_note(species_id, need_id) or Archive.knows(species_id, need_id)


## Round 6: clues stay hidden and can't be used while Wren walks the first
## rescue, so E near the hurt animal always means first aid.
func _opening() -> bool:
	return is_inside_tree() and not get_tree().get_nodes_in_group("wren_guide").is_empty()


## Round 7 (item 7): at night the sparkles looked like loot drops, brighter
## than the animals. They now show only within SHOW_DAY metres of this
## machine's camera by day and SHOW_NIGHT at night (shrinking away over the
## last SHOW_SOFT share of that), with the glow dimmed to NIGHT_GLOW at night.
## Looks only, local. Guesses.
const SHOW_DAY := 40.0
const SHOW_NIGHT := 14.0
const SHOW_SOFT := 0.4
const NIGHT_GLOW := 0.35
## The star's emission by day (matches clue_spot.tscn), scaled by the glow.
const STAR_GLOW := 1.6
const CORE_GLOW := 2.4
static var _glow_night := -1.0
var _near := 1.0
var _look_t := 0.0


func _process(delta: float) -> void:
	var active := is_active()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.2
		_update_look()
	marker.visible = active and not is_found() and not _opening() and _near > 0.02
	marker.position.y = 1.0 + sin(Time.get_ticks_msec() / 400.0) * 0.15
	if has_node("OnlyWhenActive"):
		$OnlyWhenActive.visible = active


func _update_look() -> void:
	var night := FxKit.night_amount(GameClock.time_of_day)
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var show := lerpf(SHOW_DAY, SHOW_NIGHT, night)
	_near = 1.0
	if cam:
		var d := cam.global_position.distance_to(global_position)
		_near = 1.0 - smoothstep(show * (1.0 - SHOW_SOFT), show, d)
	marker.scale = Vector3.ONE * lerpf(0.4, 1.0, _near) * lerpf(1.0, 0.75, night)
	var sparkle := marker.get_node_or_null("Sparkle")
	if sparkle:
		for p in sparkle.find_children("*", "GPUParticles3D", true, false):
			(p as GPUParticles3D).amount_ratio = lerpf(1.0, NIGHT_GLOW, night)
	# The star's materials are shared by every clue spot: dim them once per change.
	if absf(night - _glow_night) > 0.02:
		_glow_night = night
		var glow := lerpf(1.0, NIGHT_GLOW, night)
		for path in ["Star/Core", "Star/RayV"]:
			var mi := marker.get_node_or_null(path) as MeshInstance3D
			if mi and mi.mesh and mi.mesh.surface_get_material(0) is ShaderMaterial:
				(mi.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("emission_strength",
						(CORE_GLOW if path.ends_with("Core") else STAR_GLOW) * glow)


func get_prompt() -> String:
	return "E: Look closely"


func can_interact(_player: Node3D) -> bool:
	return is_active() and not is_found() and not _opening()


func interact(_player: Node3D) -> void:
	Archive.add_note(species_id, need_id)
	Events.say("Field notes", [
		SpeciesDB.need(species_id, need_id).clue,
		"(Added to your field notes. Try it out in the enclosure to make it an archive entry.)",
	])
