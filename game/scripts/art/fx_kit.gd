class_name FxKit
extends RefCounted
## Particles and little ambient effects (no autoloads, no image textures).
##
## One-shot effects (they free themselves):
##   FxKit.spawn(get_tree(), "splash", pos)            # water splash + ripple ring
##   FxKit.spawn(get_tree(), "ripple", pos)            # just a ring on the water
##   FxKit.dust(get_tree(), foot_pos, "grass")         # footstep puff: sand/grass/snow/dirt/stone/wood
##   FxKit.spawn(get_tree(), "dust", pos, {"color": Color.WHITE, "scale": 1.5})
## Looping effects that follow a node:
##   FxKit.attach(clue_spot, "clue_sparkle")           # soft rising sparkles
##   FxKit.attach(house, "chimney_smoke", Vector3(1.4, 8.4, -0.9))
##   FxKit.attach(campfire_prop, "campfire")           # flames, smoke, embers, flickering light
## Island ambience (used by island_terrain / expedition_terrain):
##   FxKit.ambient(island_node, "woodland", 46.0)      # leaves, fireflies at night, butterflies...
## The same effects are scenes: res://scenes/fx/<name>.tscn (drop them in the editor).
## `where` in spawn/dust: the SceneTree or any node in it; the effect goes into the current scene.

const SPRITE := preload("res://shaders/fx_sprite.gdshader")
const SPRITE_LIT := preload("res://shaders/fx_sprite_lit.gdshader")
const CRITTERS := preload("res://shaders/fx_critters.gdshader")
const FISH_RINGS := preload("res://shaders/fx_fish_rings.gdshader")
const SHAPES := {"dot": 0, "star": 1, "puff": 2, "leaf": 3, "flake": 4, "bird": 5, "butterfly": 6,
	"flame": 7, "wisp": 8, "ring": 9}
## Effects that are played once and free themselves.
const ONE_SHOT := ["splash", "ripple", "dust"]
const EFFECTS := ["splash", "ripple", "dust", "clue_sparkle", "chimney_smoke", "campfire", "mist", "leaves",
	"fireflies", "snowfall", "sand_wisps", "sky_motes", "butterflies", "seabirds", "fish"]
## Footstep dust colours per ground.
const DUST_COLORS := {"sand": Color("eedcab"), "grass": Color("c4dc98"), "snow": Color("f6faff"),
	"dirt": Color("c19a6b"), "stone": Color("d2cdc4"), "wood": Color("d4b080")}
## Which ambient effects each island theme gets (FxKit.ambient).
const THEME_AMBIENCE := {
	"cliffs": ["seabirds", "fish", "butterflies"],
	"harbour": ["seabirds", "fish", "butterflies"],
	"woodland": ["leaves", "fireflies", "butterflies", "fish"],
	"marsh": ["fireflies", "butterflies", "mist"],
	"reef": ["fish", "seabirds", "butterflies"],
	"badlands": ["sand_wisps", "fish"],
	"peaks": ["snowfall"],
	"sky": ["sky_motes", "butterflies"],
	"home": ["seabirds", "fish", "butterflies"],
}

## Half-size of the box that area effects (leaves, snow...) fill round the camera.
const FOLLOW_RADIUS := 14.0
## Chimney smoke (round 6 look fix): puffs alive at once per chimney, their life in
## seconds and how opaque they get (lower = lighter haze over the roofs).
const SMOKE_PUFFS := 5
const SMOKE_LIFE := 6.0
const SMOKE_ALPHA := 0.55

static var _mats := {}


## 0 by day, 1 at night, eased over dusk (18-20) and dawn (5-7). For looks that
## fade at night (round 7: updrafts, clue sparkles, the night rim on animals).
static func night_amount(hour: float) -> float:
	if hour >= 20.0 or hour < 5.0:
		return 1.0
	if hour >= 18.0:
		return (hour - 18.0) / 2.0
	if hour < 7.0:
		return 1.0 - (hour - 5.0) / 2.0
	return 0.0


# --- Public API ------------------------------------------------------------

## Plays an effect at a world position. Returns the effect node.
## opts: "color" (Color), "scale" (float), "amount" (multiplier), "radius" (area effects).
static func spawn(where: Object, effect: String, pos: Vector3, opts := {}) -> Node3D:
	var parent := _scene_of(where)
	if parent == null:
		return null
	var fx := make(effect, opts)
	if parent is Node3D:
		fx.transform = Transform3D(Basis.IDENTITY, (parent as Node3D).global_transform.affine_inverse() * pos)
	else:
		fx.position = pos
	parent.add_child(fx)
	return fx


## Footstep / landing dust puff tinted for the ground ("sand", "grass", "snow", "dirt", "stone", "wood").
static func dust(where: Object, pos: Vector3, ground := "grass", scale := 1.0) -> Node3D:
	return spawn(where, "dust", pos, {"color": DUST_COLORS.get(ground, DUST_COLORS.grass), "scale": scale})


## Adds a (looping) effect as a child of `node`, at a local offset. Returns it.
static func attach(node: Node3D, effect: String, offset := Vector3.ZERO, opts := {}) -> Node3D:
	if node == null:
		return null
	var fx := make(effect, opts)
	fx.position = offset
	node.add_child(fx)
	return fx


## An effect node (the scene res://scenes/fx/<effect>.tscn, else built directly). Not yet in the tree.
static func make(effect: String, opts := {}) -> Node3D:
	var path := "res://scenes/fx/%s.tscn" % effect
	var fx: Node3D
	if ResourceLoader.exists(path):
		fx = (load(path) as PackedScene).instantiate() as Node3D
	else:
		fx = Node3D.new()
		fx.set_script(load("res://scripts/art/fx_effect.gd"))
		fx.set("effect", effect)
	fx.set("opts", opts)
	return fx


## Ambient effects for an island theme around `island` (local origin = island centre,
## ground at y = top). Effects only run while a camera is near; night/day-only ones follow
## the clock. Returns the holder node ("Ambience").
static func ambient(island: Node3D, theme: String, radius := 46.0, top := 1.5, seed := 0) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Ambience"
	holder.set_script(load("res://scripts/art/fx_ambient.gd"))
	holder.set("radius", radius)
	holder.set("ground", top)
	island.add_child(holder)
	populate(holder, theme, radius, top, seed)
	return holder


## Fills an ambience holder (fx_ambient.gd) with the effects of a theme (THEME_AMBIENCE).
static func populate(holder: Node3D, theme: String, radius := 46.0, top := 1.5, seed := 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme) + seed
	for e: String in THEME_AMBIENCE.get(theme, []):
		match e:
			"leaves", "fireflies", "snowfall", "sand_wisps", "sky_motes":
				# Area effects stay round the camera (fx_ambient moves them) so they look dense.
				var fx := attach(holder, e, Vector3(0, top, 0), {"radius": FOLLOW_RADIUS})
				fx.set_meta("follow", true)
				if e == "fireflies":
					fx.set_meta("night_only", true)
			"mist":
				for k in 3:
					var a := rng.randf() * TAU
					attach(holder, e, Vector3(sin(a), 0, cos(a)) * rng.randf_range(10, radius * 0.7) + Vector3(0, top, 0),
							{"radius": 6.0}).set_meta("dawn_only", true)
			"butterflies":
				for k in 2:
					var a := rng.randf() * TAU
					var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(8, radius * 0.75) + Vector3(0, top, 0)
					attach(holder, e, p).set_meta("day_only", true)
			"seabirds":
				for k in 2:
					var a := rng.randf() * TAU
					var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(radius * 0.6, radius * 1.1)
					holder.add_child(seabirds(p + Vector3(0, top + rng.randf_range(14, 22), 0), 4, 9.0))
			"fish":
				holder.add_child(fish(Vector3.ZERO, radius + 18.0, radius + 34.0, 7, rng.randi()))


## Seagulls circling round `center` (local): `count` birds on circles of about `radius` m.
static func seabirds(center: Vector3, count := 5, radius := 10.0, color := Color("f7f5ef")) -> Node3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 0.75)
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.9 + 0.25 * (i % 3))),
				Vector3(0.0, (i % 3) * 1.5, 0.0)))
	var r := radius * 1.4 + 3.0
	mm.custom_aabb = AABB(Vector3(-r, -4, -r), Vector3(r * 2, 10, r * 2))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Seabirds"
	mmi.multimesh = mm
	mmi.position = center
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.material_override = _critter_mat(0, color, radius)
	mmi.visibility_range_end = 260.0
	return mmi


## Fish that leap out of the sea now and then, in a ring rmin..rmax round `center`
## (local, y = sea level 0), with splash rings where they jump.
static func fish(center: Vector3, rmin: float, rmax: float, count := 6, seed := 1) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var xforms := []
	for i in count:
		var a := rng.randf() * TAU
		xforms.append(Transform3D(Basis.IDENTITY, center + Vector3(sin(a), 0, cos(a)) * rng.randf_range(rmin, rmax)))
	var holder := Node3D.new()
	holder.name = "Fish"
	var aabb := AABB(Vector3(-rmax - 4, -5, -rmax - 4) + center, Vector3(rmax * 2 + 8, 9, rmax * 2 + 8))
	var colors := [Color("f08a3a"), Color("5aa7c4"), Color("e8b83a")]
	for pass_i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _fish_mesh() if pass_i == 0 else _ring_pair_mesh()
		mm.instance_count = count
		for i in count:
			mm.set_instance_transform(i, xforms[i])
		mm.custom_aabb = aabb
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 220.0
		if pass_i == 0:
			mmi.name = "Leapers"
			mmi.material_override = _critter_mat(1, colors[seed % colors.size()], 0.0)
		else:
			mmi.name = "Rings"
			mmi.material_override = _shared("fish_rings", func():
				var m := ShaderMaterial.new()
				m.shader = FISH_RINGS
				return m)
		holder.add_child(mmi)
	return holder


# --- Building the effects ----------------------------------------------------

## Builds effect `effect` as children of `fx` (called by fx_effect.gd). Returns the
## longest particle lifetime (for one-shots).
static func build(fx: Node3D, effect: String, opts := {}) -> float:
	var s: float = opts.get("scale", 1.0)
	var k: float = opts.get("amount", 1.0)
	var rad: float = opts.get("radius", 40.0)
	match effect:
		"splash":
			_add(fx, "Drops", {"amount": 30, "lifetime": 0.9, "one_shot": true, "explosiveness": 0.95,
				"shape": "flake", "lit": true, "size": 0.26 * s},
				{"direction": Vector3.UP, "spread": 32.0, "initial_velocity_min": 3.0 * s, "initial_velocity_max": 5.5 * s,
				"gravity": Vector3(0, -12, 0), "scale_min": 0.6, "scale_max": 1.2,
				"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_RING, "emission_ring_axis": Vector3.UP,
				"emission_ring_radius": 0.35 * s, "emission_ring_inner_radius": 0.1 * s, "emission_ring_height": 0.05,
				"scale_curve": [[0.0, 1.0], [1.0, 0.35]],
				"color_ramp": [[0.0, Color(0.92, 0.98, 1.0, 1.0)], [0.75, Color(0.85, 0.95, 1.0, 1.0)], [1.0, Color(0.8, 0.92, 1.0, 0.0)]]})
			_add(fx, "Crown", {"amount": 10, "lifetime": 0.6, "one_shot": true, "explosiveness": 1.0,
				"shape": "puff", "lit": true, "size": 0.6 * s},
				{"direction": Vector3.UP, "spread": 70.0, "initial_velocity_min": 1.0, "initial_velocity_max": 2.0,
				"gravity": Vector3(0, -3, 0), "scale_min": 0.7, "scale_max": 1.2, "angle_min": 0.0, "angle_max": 360.0,
				"scale_curve": [[0.0, 0.5], [0.3, 1.0], [1.0, 0.0]], "color": Color(1, 1, 1, 0.95)})
			_ring(fx, 2.0 * s, 1.0)
			return 1.3
		"ripple":
			_ring(fx, 1.6 * s, 1.0)
			return 1.3
		"dust":
			var c: Color = opts.get("color", DUST_COLORS.grass)
			_add(fx, "Puffs", {"amount": int(7 * k), "lifetime": 0.7, "one_shot": true, "explosiveness": 1.0,
				"shape": "puff", "lit": true, "size": 0.45 * s, "soft": 0.2},
				{"direction": Vector3.UP, "spread": 85.0, "initial_velocity_min": 0.6, "initial_velocity_max": 1.4,
				"gravity": Vector3(0, 0.4, 0), "damping_min": 2.0, "damping_max": 3.0, "angle_min": 0.0, "angle_max": 360.0,
				"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.15 * s,
				"scale_min": 0.6, "scale_max": 1.1, "scale_curve": [[0.0, 0.4], [0.25, 1.0], [1.0, 0.0]],
				"color_ramp": [[0.0, Color(c, 0.95)], [0.6, Color(c, 0.8)], [1.0, Color(c, 0.0)]]})
			return 0.8
		"clue_sparkle":
			# Round 5 video review: sparkles beside the hurt animal drew the eye
			# more than the animal; about 60% quieter.
			_add(fx, "Stars", {"amount": 4, "lifetime": 1.8, "shape": "star", "glow": 0.9, "size": 0.24 * s,
				"preprocess": 1.8},
				{"direction": Vector3.UP, "spread": 25.0, "initial_velocity_min": 0.25, "initial_velocity_max": 0.6,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE,
				"emission_sphere_radius": 0.7 * s, "scale_min": 0.5, "scale_max": 1.0,
				"scale_curve": [[0.0, 0.0], [0.3, 1.0], [0.7, 0.8], [1.0, 0.0]], "color": Color(1.0, 0.9, 0.55, 1.0)})
			_add(fx, "Glow", {"amount": 3, "lifetime": 2.4, "shape": "dot", "glow": 0.8, "size": 0.18 * s, "preprocess": 2.4},
				{"direction": Vector3.UP, "spread": 40.0, "initial_velocity_min": 0.15, "initial_velocity_max": 0.35,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE,
				"emission_sphere_radius": 0.9 * s, "scale_curve": [[0.0, 0.0], [0.4, 1.0], [1.0, 0.0]],
				"color": Color(1.0, 0.95, 0.75, 0.8)})
		"chimney_smoke":
			# Round 6: a few big soft puffs that swell and drift apart (was 9 small even
			# puffs in a straight line, which read as a dotted trail).
			_add(fx, "Smoke", {"amount": maxi(int(SMOKE_PUFFS * k), 2), "lifetime": SMOKE_LIFE, "shape": "puff", "lit": true,
				"size": 1.1 * s, "soft": 0.6, "preprocess": SMOKE_LIFE, "aabb": AABB(Vector3(-5, -1, -5), Vector3(13, 11, 10))},
				{"direction": Vector3.UP, "spread": 22.0, "initial_velocity_min": 0.45, "initial_velocity_max": 1.0,
				"gravity": Vector3(0.35, 0.1, 0.12), "damping_min": 0.05, "damping_max": 0.15,
				"angle_min": 0.0, "angle_max": 360.0, "angular_velocity_min": -12.0, "angular_velocity_max": 12.0,
				"emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.25,
				"scale_min": 0.7, "scale_max": 1.3, "scale_curve": [[0.0, 0.35], [0.5, 1.2], [1.0, 1.9]],
				"color_ramp": [[0.0, Color(0.95, 0.94, 0.92, 0.0)], [0.15, Color(0.95, 0.94, 0.92, SMOKE_ALPHA)],
					[0.6, Color(0.92, 0.91, 0.9, SMOKE_ALPHA * 0.6)], [1.0, Color(0.9, 0.9, 0.9, 0.0)]]})
		"campfire":
			_add(fx, "Flames", {"amount": 16, "lifetime": 0.65, "shape": "flame", "glow": 1.35, "size": 0.55 * s,
				"preprocess": 1.0},
				{"direction": Vector3.UP, "spread": 12.0, "initial_velocity_min": 0.7, "initial_velocity_max": 1.3,
				"gravity": Vector3(0, 1.2, 0), "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE,
				"emission_sphere_radius": 0.16 * s, "scale_min": 0.7, "scale_max": 1.1,
				"scale_curve": [[0.0, 0.6], [0.25, 1.0], [1.0, 0.15]],
				"color_ramp": [[0.0, Color(1.0, 0.85, 0.3, 1.0)], [0.5, Color(1.0, 0.55, 0.15, 1.0)], [1.0, Color(0.95, 0.3, 0.1, 0.0)]]},
				Vector3(0, 0.15, 0))
			_add(fx, "Smoke", {"amount": 6, "lifetime": 3.0, "shape": "puff", "lit": true, "size": 0.6 * s, "preprocess": 3.0},
				{"direction": Vector3.UP, "spread": 10.0, "initial_velocity_min": 0.7, "initial_velocity_max": 1.0,
				"gravity": Vector3(0.25, 0.1, 0.1), "angle_min": 0.0, "angle_max": 360.0,
				"scale_curve": [[0.0, 0.3], [1.0, 1.0]],
				"color_ramp": [[0.0, Color(0.5, 0.48, 0.46, 0.0)], [0.15, Color(0.5, 0.48, 0.46, 0.65)], [1.0, Color(0.6, 0.6, 0.6, 0.0)]]},
				Vector3(0, 0.9, 0))
			_add(fx, "Embers", {"amount": 10, "lifetime": 1.6, "shape": "dot", "glow": 2.0, "size": 0.08 * s, "preprocess": 1.6, "wander": 0.12},
				{"direction": Vector3.UP, "spread": 25.0, "initial_velocity_min": 1.0, "initial_velocity_max": 2.2,
				"gravity": Vector3(0, 0.3, 0), "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.2,
				"color_ramp": [[0.0, Color(1.0, 0.8, 0.3, 1.0)], [0.7, Color(1.0, 0.45, 0.1, 1.0)], [1.0, Color(1.0, 0.3, 0.1, 0.0)]]},
				Vector3(0, 0.3, 0))
			var light := OmniLight3D.new()
			light.name = "Light"
			light.light_color = Color(1.0, 0.62, 0.3)
			light.light_energy = 1.1
			light.omni_range = 6.0
			light.position = Vector3(0, 0.7, 0)
			light.distance_fade_enabled = true
			light.distance_fade_begin = 40.0
			light.distance_fade_length = 20.0
			fx.add_child(light)
		"mist":
			_add(fx, "Mist", {"amount": int(12 * k), "lifetime": 7.0, "shape": "puff", "lit": true, "size": 3.2 * s, "aspect": 0.45, "soft": 1.2,
				"preprocess": 7.0, "aabb": AABB(Vector3(-rad - 3, -1, -rad - 3), Vector3(rad * 2 + 6, 5, rad * 2 + 6))},
				{"direction": Vector3(1, 0.1, 0.3), "spread": 30.0, "initial_velocity_min": 0.15, "initial_velocity_max": 0.35,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(rad, 0.3, rad), "angle_min": 0.0, "angle_max": 360.0,
				"scale_min": 0.7, "scale_max": 1.3, "scale_curve": [[0.0, 0.5], [0.5, 1.0], [1.0, 0.8]],
				"color_ramp": [[0.0, Color(1, 1, 1, 0.0)], [0.3, Color(0.97, 0.98, 1.0, 0.28)], [0.7, Color(0.97, 0.98, 1.0, 0.24)],
					[1.0, Color(1, 1, 1, 0.0)]]}, Vector3(0, 0.6, 0))
		"leaves":
			_add(fx, "Leaves", {"amount": int(90 * k), "lifetime": 10.0, "shape": "leaf", "lit": true, "size": 0.42 * s, "wander": 0.7,
				"preprocess": 10.0, "aabb": _area_aabb(rad, -1.0, 12.0)},
				{"direction": Vector3.DOWN, "spread": 30.0, "initial_velocity_min": 0.2, "initial_velocity_max": 0.5,
				"gravity": Vector3(0.25, -0.35, 0.1), "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(rad, 1.5, rad), "angle_min": 0.0, "angle_max": 360.0,
				"angular_velocity_min": -120.0, "angular_velocity_max": 120.0,
				"color_initial_ramp": [[0.0, Color("6db648")], [0.4, Color("a6d65a")], [0.7, Color("e8b83a")], [1.0, Color("e07a32")]],
				"color_ramp": [[0.0, Color(1, 1, 1, 0)], [0.08, Color(1, 1, 1, 1)], [0.85, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]]},
				Vector3(0, 8.0, 0))
		"fireflies":
			_add(fx, "Fireflies", {"amount": int(60 * k), "lifetime": 6.0, "shape": "dot", "glow": 3.0, "size": 0.24 * s, "wander": 0.9,
				"preprocess": 6.0, "aabb": _area_aabb(rad, -1.0, 5.0)},
				{"direction": Vector3.UP, "spread": 180.0, "initial_velocity_min": 0.1, "initial_velocity_max": 0.3,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(rad, 1.0, rad),
				"color_ramp": [[0.0, Color(0.85, 1.0, 0.4, 0.0)], [0.15, Color(0.9, 1.0, 0.45, 1.0)], [0.35, Color(0.8, 1.0, 0.4, 0.2)],
					[0.55, Color(0.9, 1.0, 0.45, 1.0)], [0.8, Color(0.8, 1.0, 0.4, 0.3)], [1.0, Color(0.85, 1.0, 0.4, 0.0)]]},
				Vector3(0, 1.5, 0))
		"snowfall":
			_add(fx, "Snow", {"amount": int(500 * k), "lifetime": 8.0, "shape": "flake", "lit": true, "size": 0.26 * s, "wander": 0.35,
				"preprocess": 8.0, "aabb": _area_aabb(rad, -2.0, 20.0)},
				{"direction": Vector3.DOWN, "spread": 15.0, "initial_velocity_min": 1.2, "initial_velocity_max": 2.0,
				"gravity": Vector3(0.3, -0.3, 0.1), "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(rad, 0.5, rad), "scale_min": 0.6, "scale_max": 1.3,
				"color_ramp": [[0.0, Color(1, 1, 1, 0)], [0.1, Color(1, 1, 1, 1)], [0.9, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]]},
				Vector3(0, 17.0, 0))
		"sand_wisps":
			_add(fx, "Wisps", {"amount": int(24 * k), "lifetime": 3.0, "shape": "wisp", "lit": true, "size": 2.2 * s,
				"preprocess": 3.0, "aabb": _area_aabb(rad + 15.0, -1.0, 4.0)},
				{"direction": Vector3(1, 0.04, 0.4), "spread": 6.0, "initial_velocity_min": 3.0, "initial_velocity_max": 5.0,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(rad, 0.5, rad), "scale_min": 0.6, "scale_max": 1.4,
				"color_ramp": [[0.0, Color(1.0, 0.95, 0.85, 0.0)], [0.3, Color(1.0, 0.96, 0.88, 0.75)], [0.7, Color(1.0, 0.95, 0.85, 0.6)],
					[1.0, Color(1.0, 0.95, 0.85, 0.0)]]}, Vector3(0, 0.7, 0))
		"sky_motes":
			_add(fx, "Motes", {"amount": int(100 * k), "lifetime": 9.0, "shape": "star", "glow": 1.5, "size": 0.5 * s, "wander": 0.6,
				"preprocess": 9.0, "aabb": _area_aabb(rad + 10.0, -30.0, 30.0)},
				{"direction": Vector3.UP, "spread": 30.0, "initial_velocity_min": 0.2, "initial_velocity_max": 0.5,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(rad + 8.0, 12.0, rad + 8.0),
				"color_initial_ramp": [[0.0, Color("ffd45a")], [0.5, Color("8fb4ff")], [1.0, Color("e08cff")]],
				"color_ramp": [[0.0, Color(1, 1, 1, 0)], [0.2, Color(1, 1, 1, 0.9)], [0.8, Color(1, 1, 1, 0.9)], [1.0, Color(1, 1, 1, 0)]]},
				Vector3(0, -4.0, 0))
		"butterflies":
			_add(fx, "Butterflies", {"amount": int(4 * k), "lifetime": 12.0, "shape": "butterfly", "lit": true, "wander": 1.3,
				"size": 0.45 * s, "preprocess": 12.0, "aabb": AABB(Vector3(-8, -1, -8), Vector3(16, 5, 16))},
				{"direction": Vector3.UP, "spread": 180.0, "initial_velocity_min": 0.4, "initial_velocity_max": 0.9,
				"gravity": Vector3.ZERO, "emission_shape": ParticleProcessMaterial.EMISSION_SHAPE_BOX,
				"emission_box_extents": Vector3(3.0, 0.4, 3.0),
				"color_initial_ramp": [[0.0, Color("ff9a3c")], [0.3, Color("ffd84a")], [0.55, Color("ffffff")],
					[0.8, Color("b89cff")], [1.0, Color("6fc3ff")]],
				"color_ramp": [[0.0, Color(1, 1, 1, 0)], [0.06, Color(1, 1, 1, 1)], [0.94, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]]},
				Vector3(0, 1.0, 0))
		"seabirds":
			fx.add_child(seabirds(Vector3.ZERO, int(opts.get("count", 5)), opts.get("radius", 10.0)))
		"fish":
			fx.add_child(fish(Vector3.ZERO, opts.get("rmin", 4.0), opts.get("radius", 14.0), int(opts.get("count", 5)), 7))
		_:
			push_warning("FxKit: unknown effect '%s'" % effect)
	return 0.0


## Adds one GPUParticles3D. cfg: amount, lifetime, one_shot, explosiveness, preprocess, shape,
## lit, glow, size, aabb. proc: ParticleProcessMaterial properties, plus "scale_curve"
## [[t, v]...], "color_ramp" / "color_initial_ramp" [[t, Color]...].
static func _add(fx: Node3D, name: String, cfg: Dictionary, proc: Dictionary, offset := Vector3.ZERO) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = name
	p.position = offset
	p.amount = maxi(int(cfg.get("amount", 8)), 1)
	p.lifetime = cfg.get("lifetime", 1.0)
	p.one_shot = cfg.get("one_shot", false)
	p.explosiveness = cfg.get("explosiveness", 0.0)
	p.randomness = 0.3
	p.preprocess = cfg.get("preprocess", 0.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cfg "aabb" is in the effect's own space (ground at 0); the particles node sits at offset.
	var box: AABB = cfg.get("aabb", AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6)))
	box.position -= offset
	p.visibility_aabb = box
	var m := ParticleProcessMaterial.new()
	for key: String in proc:
		var v: Variant = proc[key]
		match key:
			"scale_curve":
				var c := Curve.new()
				for pt in v:
					c.add_point(Vector2(pt[0], pt[1]))
				var ct := CurveTexture.new()
				ct.curve = c
				m.scale_curve = ct
			"color_ramp", "color_initial_ramp":
				var g := Gradient.new()
				g.offsets = PackedFloat32Array(v.map(func(e): return float(e[0])))
				g.colors = PackedColorArray(v.map(func(e): return e[1]))
				var gt := GradientTexture1D.new()
				gt.gradient = g
				m.set(key, gt)
			"direction", "gravity", "emission_ring_axis", "emission_box_extents":
				m.set(key, v)
			_:
				m.set(key, v)
	p.process_material = m
	var quad := QuadMesh.new()
	var sz: float = cfg.get("size", 0.3)
	var aspect: float = cfg.get("aspect", 0.3 if cfg.get("shape", "dot") == "wisp" else 1.0)
	quad.size = Vector2(sz, sz * aspect)
	quad.material = sprite_material(cfg.get("shape", "dot"), cfg.get("lit", false), cfg.get("glow", 1.0), true,
			cfg.get("soft", 0.0), cfg.get("wander", 0.0))
	p.draw_pass_1 = quad
	if p.one_shot:
		p.emitting = true
	fx.add_child(p)
	return p


## A flat ripple ring on the water (one particle growing and fading).
static func _ring(fx: Node3D, size: float, life: float) -> void:
	var p := _add(fx, "Ring", {"amount": 2, "lifetime": life, "one_shot": true, "explosiveness": 0.6,
		"shape": "ring", "size": 1.0},
		{"gravity": Vector3.ZERO, "initial_velocity_min": 0.0, "initial_velocity_max": 0.0,
		"scale_min": size, "scale_max": size * 1.2, "scale_curve": [[0.0, 0.25], [1.0, 1.0]],
		"color_ramp": [[0.0, Color(1, 1, 1, 0.95)], [1.0, Color(1, 1, 1, 0.0)]]}, Vector3(0, 0.06, 0))
	var quad := p.draw_pass_1 as QuadMesh
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = sprite_material("ring", false, 1.0, false)


## Shared sprite material for a shape (see SHAPES). lit = darkens at night.
static func sprite_material(shape: String, lit := false, glow := 1.0, billboard := true, soft := 0.0,
		wander := 0.0) -> Material:
	var key := "sprite|%s|%s|%s|%s|%s|%s" % [shape, lit, glow, billboard, soft, wander]
	return _shared(key, func():
		var m := ShaderMaterial.new()
		m.shader = SPRITE_LIT if lit else SPRITE
		m.set_shader_parameter("shape", SHAPES.get(shape, 0))
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("billboard", billboard)
		m.set_shader_parameter("soft_fade", soft)
		m.set_shader_parameter("wander", wander)
		m.set_shader_parameter("near_fade", 2.2 if shape in ["flake", "leaf"] else 0.6)
		return m)


static func _critter_mat(mode: int, color: Color, radius: float) -> Material:
	return _shared("critter|%d|%s|%s" % [mode, color.to_html(), radius], func():
		var m := ShaderMaterial.new()
		m.shader = CRITTERS
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("albedo", color)
		m.set_shader_parameter("radius", radius)
		return m)


static func _shared(key: String, make_fn: Callable) -> Material:
	if not _mats.has(key):
		_mats[key] = make_fn.call()
	return _mats[key]


static var _fish: Mesh
static var _rings: Mesh


## A tiny low-poly fish pointing along -Z (about 0.5 m long).
static func _fish_mesh() -> Mesh:
	if _fish:
		return _fish
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0, 0, -0.42)
	var tail := Vector3(0, 0, 0.27)
	var ring := [Vector3(0.1, 0, -0.06), Vector3(0, 0.15, -0.03), Vector3(-0.1, 0, -0.06), Vector3(0, -0.12, -0.03)]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		st.add_vertex(nose); st.add_vertex(a); st.add_vertex(b)
		st.add_vertex(tail); st.add_vertex(b); st.add_vertex(a)
	# Tail fin.
	for v in [Vector3(0, 0, 0.21), Vector3(0, 0.17, 0.45), Vector3(0, -0.17, 0.45)]:
		st.add_vertex(v)
	st.generate_normals()
	_fish = st.commit()
	return _fish


## Two flat 1x1 quads: the take-off ring at y 0 and the landing ring at y 1 (see fx_fish_rings).
static func _ring_pair_mesh() -> Mesh:
	if _rings:
		return _rings
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in [0.0, 1.0]:
		var c := [Vector3(-1, y, -1), Vector3(1, y, -1), Vector3(1, y, 1), Vector3(-1, y, 1)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[i])
			st.add_vertex(c[i])
	_rings = st.commit()
	return _rings


static func _area_aabb(r: float, y0: float, y1: float) -> AABB:
	return AABB(Vector3(-r - 4, y0 - 2, -r - 4), Vector3(r * 2 + 8, y1 - y0 + 4, r * 2 + 8))


static func _scene_of(where: Object) -> Node:
	var tree: SceneTree = where as SceneTree
	if tree == null and where is Node:
		tree = (where as Node).get_tree()
	if tree == null:
		return null
	return tree.current_scene if tree.current_scene else tree.root
