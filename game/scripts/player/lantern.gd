extends Node3D
## The hand lantern (child "Lantern" of every player, under its Visual).
##
## L (or D-pad down) lights or puts out this player's lantern; player.gd reads
## the key in _unhandled_input and calls toggle(). `player.lantern_on` is in
## the player's NetSync list, so every machine shows the light from it.
##
## What it does:
##   - Light: a warm, soft light around you, so cloudy nights are playable.
##   - Sight: at night animals are hard to make out from far away
##     (Happenings.sight_mult); a lit lantern brings the daytime range back.
##   - Night animals notice a lit lantern from further off
##     (CreatureBrain.noise_of), so sneaking up on an owl is easier in the dark.
##
## Art can restyle Lantern/Model (Frame, Glass, Handle) and Lantern/Light.

const LIGHT_RANGE := 11.0
const LIGHT_ENERGY := 1.9
const LIGHT_COLOR := Color(1.0, 0.76, 0.42)
## How much louder (to night animals) a lit lantern makes you.
const NIGHT_NOTICE_MULT := 1.35

var player: CharacterBody3D
var light: OmniLight3D
var model: Node3D
var _glass_mat: StandardMaterial3D
var _shown: bool = false
var _flicker_t: float = 0.0


static func attach(p: CharacterBody3D) -> Node3D:
	var l: Node3D = load("res://scripts/player/lantern.gd").new()
	l.name = "Lantern"
	l.player = p
	var parent: Node3D = p.get_node_or_null("Visual")
	(parent if parent else p).add_child(l)
	return l


func _ready() -> void:
	# Held at the left hip.
	position = Vector3(-0.38, 0.92, -0.05)
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.56, 0.24)
	brass.metallic = 0.6
	brass.roughness = 0.45
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(1.0, 0.85, 0.55, 0.85)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.emission_enabled = true
	_glass_mat.emission = LIGHT_COLOR
	_glass_mat.emission_energy_multiplier = 0.0
	_part("Frame", _cyl(0.085, 0.05), brass, Vector3(0, 0.0, 0))
	_part("Glass", _cyl(0.07, 0.15), _glass_mat, Vector3(0, 0.1, 0))
	_part("Cap", _cyl(0.06, 0.05, 0.09), brass, Vector3(0, 0.2, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.05
	var handle := _part("Handle", ring, brass, Vector3(0, 0.26, 0))
	handle.rotation.x = PI / 2.0
	light = OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, 0.12, 0)
	light.omni_range = LIGHT_RANGE
	light.omni_attenuation = 1.2
	light.light_color = LIGHT_COLOR
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	model.visible = false


func _cyl(r: float, h: float, top: float = -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	return c


func _part(n: String, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(m)
	return m


## This machine's player: light it or put it out (synced through NetSync).
func toggle() -> void:
	player.set("lantern_on", not bool(player.get("lantern_on")))
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("dial_click", global_position)


func _process(delta: float) -> void:
	var on := bool(player.get("lantern_on"))
	if on != _shown:
		_shown = on
		model.visible = on
		light.visible = on
		if on:
			light.light_energy = 0.0
	if not on:
		return
	# A gentle flicker, brighter as it warms up.
	_flicker_t += delta
	var flicker := 1.0 + 0.05 * sin(_flicker_t * 13.0) + 0.03 * sin(_flicker_t * 31.0)
	light.light_energy = move_toward(light.light_energy, LIGHT_ENERGY * flicker, delta * 6.0)
	_glass_mat.emission_energy_multiplier = 2.2 * flicker
	# The lantern swings a little as you walk.
	var v: Vector3 = player.velocity
	model.rotation.z = lerpf(model.rotation.z, clampf(Vector2(v.x, v.z).length() * 0.03, 0.0, 0.25) * sin(_flicker_t * 7.0), 0.2)
