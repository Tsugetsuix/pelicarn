extends "res://scripts/world/expedition_terrain.gd"
## Stylized scenery for the data-driven islands (see IslandsDB), built from the
## prop library. Each theme builds its ground and beach, a ring of landmarks
## around the edge, props around each habitat and scattered decoration. The
## landing (towards +z), habitat spots and clue spots are kept free of collision.

const RADIUS := 47.0
## Chimney tops of the houses (local), for smoke; [height above the house's base].
const CHIMNEY := {"house_a": Vector3(1.4, 8.5, -0.9), "house_b": Vector3(1.4, 8.5, -0.9), "house_c": Vector3(1.4, 6.3, -0.9)}

var _chimneys: Array = []

## theme -> [top colour, lip/side colour, beach colour, ground kind, path colour]
const GROUND := {
	"cliffs": ["78a552", "8a7a62", "e6d3a3", "grass", "c2a878"],
	"harbour": ["7fae55", "8f7a5e", "e8d6a6", "grass", "a9764c"],
	"woodland": ["5c9a3a", "6e5038", "dcc596", "grass", "b38a58"],
	"marsh": ["6f9246", "5d4c36", "a89a70", "grass", "9c8457"],
	"reef": ["f0d9a0", "d2a96a", "f6e6bb", "two_tone", "d9b97c"],
	"badlands": ["e09b5c", "a9532f", "ecc68c", "two_tone", "c98d55"],
	"peaks": ["e4edf5", "8d9db2", "a2adb8", "two_tone", "a7b6c4"],
	"sky": ["7cc45c", "8a6a4c", "ffffff", "grass", "d2c2f0"],
}


func build_theme(theme: String, habitats: Array) -> void:
	rng.seed = hash("island_" + theme)
	snowy = theme == "peaks"
	_plan_clear(habitats)
	var g: Array = GROUND.get(theme, GROUND.cliffs)
	_ground(RADIUS, Color(g[0]), Color(g[1]), Color(g[2]), g[3], theme == "sky")
	_landing_path(Color(g[4]))
	# Edge landmarks, leaving a gap at the landing.
	for i in 16:
		var angle := deg_to_rad(35.0 + i * 18.6)
		var point := Vector3(sin(angle), 0, cos(angle)) * 42.0
		_edge_landmark(theme, point, i)
	# Props around each habitat so it looks like a place of its own.
	for i in habitats.size():
		_habitat_props(theme, habitats[i], i)
	_dress(theme)
	_flush()
	# Wind-blown leaves, fireflies, birds, fish... (FxKit), plus smoke from the chimneys.
	var amb := FxKit.ambient(self, theme, RADIUS, TOP, 0)
	for c in _chimneys:
		FxKit.attach(amb, "chimney_smoke", c)


## Habitat centres, creature spots and clue spots stay walkable.
func _plan_clear(habitats: Array) -> void:
	for h in habitats:
		var c: Vector3 = h.center
		keep_clear.append([c, 3.5])
		for s in h.spots:
			keep_clear.append([s, 2.0])
		var out := c.normalized()
		var side := Vector3(out.z, 0, -out.x)
		for p in [c + side * 6.0, c + out * 7.0, c - side * 6.0, c - out * 5.0, c + side * 4.0]:
			keep_clear.append([p, 2.2])


func _edge_landmark(theme: String, p: Vector3, i: int) -> void:
	var h := 7.0 + 4.0 * sin(i * 1.7)
	match theme:
		"cliffs":
			if i == 8:
				_place("lighthouse", p * 1.05, 1.0, null, ["cyl", 2.1, 11.0])
				return
			if i % 2 == 0:
				_place("cliff_column_tall", p * 1.02, Vector3(1, h / 9.0, 1) * rng.randf_range(0.9, 1.1), null, ["cyl", 3.4, 14.0])
			else:
				_place("cliff_column", p * 1.04, rng.randf_range(0.85, 1.1), null, ["cyl", 3.0, 9.0])
			# Sea stacks standing out in the surf.
			if i % 3 != 2:
				var out := p.normalized().rotated(Vector3.UP, rng.randf_range(-0.12, 0.12))
				var sp := out * rng.randf_range(58.0, 66.0)
				sp.y = _height_at(sp) - 0.3
				_place("sea_stack", sp, rng.randf_range(0.7, 1.15))
		"harbour":
			if i == 8:
				_place("lighthouse", p * 1.07, 1.05, null, ["cyl", 2.1, 11.0])
				return
			# Houses face the square in the middle.
			var hp := p * 0.97
			var yaw := atan2(hp.x, hp.z)
			var house: String = ["house_a", "house_b", "house_c"][i % 3]
			var hs := rng.randf_range(0.9, 1.05)
			_place(house, hp, hs, yaw, ["box", Vector3(5.4, 8.0 if i % 3 != 2 else 5.5, 5.4)])
			if i % 2 == 0:
				_chimneys.append(Vector3(hp.x, _height_at(hp), hp.z) + Basis(Vector3.UP, yaw) * (CHIMNEY[house] * hs))
			var side := Vector3(cos(yaw), 0, -sin(yaw))
			if i % 2 == 0:
				_place("barrel_group" if i % 4 == 0 else "crate", hp - hp.normalized() * 4.2 + side * 2.6,
						rng.randf_range(0.9, 1.1), null, ["box", Vector3(0.9, 0.9, 0.9)])
			else:
				_place("lamp_post", hp - hp.normalized() * 4.0 - side * 3.2, 1.0, null, ["cyl", 0.15, 3.9])
		"woodland":
			_place("tree_oak_big" if i % 3 == 0 else "tree_round_a", p, rng.randf_range(0.85, 1.15) * (0.85 if i % 3 == 0 else 1.0),
					null, ["cyl", 0.9 if i % 3 == 0 else 0.5, 4.0])
			_place(["tree_round_b", "tree_birch", "tree_round_c"][i % 3], p * 0.86 + Vector3(2, 0, 0).rotated(Vector3.UP, i),
					rng.randf_range(0.85, 1.15), null, ["cyl", 0.4, 4.0])
			_place("bush_berry" if i % 2 else "bush_a", p * 0.78, rng.randf_range(0.8, 1.1))
		"marsh":
			_place("reed_bed", p * 0.97, rng.randf_range(0.9, 1.2))
			_place("cattails", p * 0.9 + Vector3(1.5, 0, 0).rotated(Vector3.UP, i), rng.randf_range(0.85, 1.15))
			if i % 3 == 0:
				_place("willow", p * 1.02, rng.randf_range(0.9, 1.15), null, ["cyl", 0.6, 3.0])
		"reef":
			_place("palm_a" if i % 2 else "palm_b", p * 1.02, rng.randf_range(0.85, 1.15), null, ["cyl", 0.4, 5.0])
			# Coral in the shallows.
			var out := p.normalized().rotated(Vector3.UP, rng.randf_range(-0.1, 0.1))
			var cp := out * (_outline_r(atan2(p.x, p.z)) + rng.randf_range(6.5, 9.5))
			cp.y = _height_at(cp) - 0.1
			_place(["coral_brain", "coral_branch", "coral_tubes", "coral_fan"][i % 4], cp, rng.randf_range(1.0, 1.6))
			if i % 2 == 0:
				var cp2 := cp + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
				cp2.y = _height_at(cp2) - 0.1
				_place(["coral_fan", "coral_branch", "coral_brain"][i % 3], cp2, rng.randf_range(0.9, 1.4))
		"badlands":
			if i == 8:
				_place("rock_arch", p * 0.98, 1.1, atan2(p.x, p.z) + PI / 2, ["arch"])
			elif i % 2 == 0:
				_mesa(p * 1.02, h * 0.9, 4.5)
			else:
				_place("hoodoo", p * 1.02, rng.randf_range(0.85, 1.2), null, ["cyl", 1.1, 6.0])
				_cactus(p * 0.88)
		"peaks":
			var s := rng.randf_range(0.95, 1.2)
			_place("peak_snowy", p * 1.04, Vector3(s, s * h / 9.0, s), null, ["cyl", 6.0, 13.0])
		"sky":
			_place("crystal_cluster_a", p, rng.randf_range(0.85, 1.15), null, ["cyl", 0.9, 5.0])
			_place("crystal_cluster_b", p * 0.92 + Vector3(1.5, 0, 0).rotated(Vector3.UP, i), rng.randf_range(0.8, 1.2))
			var cp := p * 1.3 + Vector3(0, -3 + sin(i) * 2, 0)
			cp.y += 0.001
			_place("cloud_lump_large" if i % 2 else "cloud_lump_small", cp, rng.randf_range(0.9, 1.3) * (1.0 if i % 2 else 1.2))


func _habitat_props(theme: String, h: Dictionary, index: int) -> void:
	var c: Vector3 = h.center
	match theme:
		"cliffs":
			_place("tide_pool", c + Vector3(-4, 0, 2), rng.randf_range(0.8, 1.0))
			var rp: Variant = _near_free(c, Vector3(5, 0, -4), 1.6)
			if rp != null:
				_place("nesting_rock", rp, rng.randf_range(0.9, 1.1), null, ["cyl", 1.4, 3.0])
			_place("clue_feather", c + Vector3(1.5, 0, -2.5), 1.0)
		"harbour":
			var cp: Variant = _near_free(c, Vector3(5, 0, -4), 1.2)
			if cp != null:
				for k in 3:
					_place("crate", cp + Vector3(k * 1.1 - 1.1, 0, (k % 2) * 0.6), rng.randf_range(0.95, 1.05), null,
							["box", Vector3(0.9, 0.9, 0.9)])
			if index == 0:
				var bp: Variant = _near_free(c, Vector3(-5, 0, 3), 1.8)
				if bp != null:
					_place("water_basin", bp, 1.0, null, ["cyl", 1.6, 0.8])
			else:
				_place("lobster_pot", c + Vector3(-4, 0, 3), 1.0)
		"woodland":
			var tp: Variant = _near_free(c, Vector3(-6, 0, -5), 0.8)
			if tp != null:
				_place("tree_round_b", tp, rng.randf_range(1.0, 1.25), null, ["cyl", 0.45, 5.0])
			_place("clue_leaf_pile", c + Vector3(5, 0, 3), 1.0)
			_place("mushroom_cluster", c + Vector3(-2, 0, -3), 1.2)
		"marsh":
			_pond(c + Vector3(-4, 0, 3), Vector2(4, 3), Color("4f8f86"), Color("6a5a3e"))
			_place("lily_pads", c + Vector3(-4.5, 1.56, 3.4), 0.9)
			_place("lily_pads_small", c + Vector3(-3.0, 1.56, 2.2), 1.0)
			_place("reed_bed", c + Vector3(5, 0, -3), 0.7)
			_place("cattails", c + Vector3(-1.5, 0, 5.5), 0.9)
		"reef":
			_pond(c + Vector3(-4, 0, 3), Vector2(4, 3), Color("2bc0c8"), Color("e8c98a"))
			_place("coral_branch", c + Vector3(5, 0, -3), 1.1)
			_place("coral_tubes", c + Vector3(-7.5, 0, 4), 0.9)
			_place("shell_conch", c + Vector3(2, 0, 1.5), 1.0)
		"badlands":
			var kp: Variant = _near_free(c, Vector3(6, 0, -5), 0.7)
			if kp != null:
				_cactus(kp)
			_patch(c + Vector3(-4, 0, 3), Vector2(3, 2), Color("c27a42"), "ground", 0.02)
			_place("dry_shrub", c + Vector3(-2, 0, 4.5), 1.1)
		"peaks":
			var pp: Variant = _near_free(c, Vector3(-6, 0, -5), 0.6)
			if pp != null:
				_pine(pp)
			_place("snow_mound", c + Vector3(5, 0, 3), 0.65)
			_place("alpine_flowers", c + Vector3(1.5, 0, -2), 1.3)
		"sky":
			_place("cloud_lump_small", c + Vector3(-4, 1.2, 3), 0.7)
			var xp: Variant = _near_free(c, Vector3(5, 0, -4), 1.0)
			if xp != null:
				_place("crystal_cluster_b", xp, 1.2, null, ["cyl", 0.5, 2.4])
			_place("sky_bells", c + Vector3(2, 0, 2), 1.2)


## Scattered decoration and extra fill for each theme.
func _dress(theme: String) -> void:
	match theme:
		"cliffs":
			_scatter(["sea_thrift"], 130, 4, 48, 0.8, 1.4)
			_scatter(["grass_tuft_a", "grass_tuft_b"], 220, 4, 48, 0.8, 1.3)
			_scatter(["flowers_a"], 25, 6, 40)
			_scatter(["rock_small_a", "rock_small_b"], 40, 6, 48, 0.8, 1.4)
			_scatter(["rock_medium_a", "rock_medium_b"], 8, 10, 38, 0.8, 1.1, 2.0, ["box", Vector3(2.0, 1.3, 1.8)])
			_scatter_shore(["driftwood", "beach_rock", "rock_small_b"], 22, 2.0, 8.0, 0.6, 1.0)
			_scatter_shore(["clue_fish_scraps"], 3, 3.0, 6.0)
		"harbour":
			# The cobbled square and a fringe of flowers.
			_patch(Vector3(0, 0, -2), Vector2(31, 31), Color("9c8a72"), "ground", 0.01)
			_patch(Vector3(0, 0, -2), Vector2(28.5, 28.5), Color("bfae90"), "ground", 0.014)
			_patch(Vector3(0, 0, -2), Vector2(10, 10), Color("a58b6c"), "ground", 0.018)
			_patch(Vector3(0, 0, -2), Vector2(8.6, 8.6), Color("c9b89a"), "ground", 0.022)
			# A fountain basin in the square with lamps round it, and a little market.
			_place("water_basin", Vector3(0, 0, -2), 1.3, 0.0, ["cyl", 1.6, 0.8])
			for k in 4:
				var a := PI / 4 + k * PI / 2
				_place("lamp_post", Vector3(sin(a) * 6.5, 0, -2 + cos(a) * 6.5), 1.0, a + PI, ["cyl", 0.15, 3.9])
			for m in [Vector3(-9, 0, 6), Vector3(9, 0, 5), Vector3(-6, 0, -12), Vector3(7, 0, -12)]:
				if _free(m, 2.0):
					_place("supply_crates", m, 1.0, atan2(m.x, m.z), ["box", Vector3(2.4, 1.2, 1.0)])
					_place("barrel", m + Vector3(1.6, 0, 0.8), 1.0, null, ["cyl", 0.42, 1.0])
					_place("crate", m + Vector3(-1.7, 0, 0.6), 0.9, null, ["box", Vector3(0.9, 0.9, 0.9)])
					keep_clear.append([m, 2.0])
			_scatter(["fishing_net"], 3, 12, 22, 0.9, 1.1, 1.5, ["box", Vector3(2.8, 2.2, 0.4)])
			_place("signpost", Vector3(3.5, 0, 9), 1.0, 0.0, ["cyl", 0.1, 2.0])
			for z in [16.0, 36.0, 44.0]:
				for x in [-5.6, 5.6]:
					_place("lamp_post", Vector3(x, 0, z), 1.0, PI if x > 0 else 0.0, ["cyl", 0.15, 3.9])
			_scatter(["grass_tuft_a", "grass_tuft_b", "flowers_a", "flowers_b"], 200, 31, 48, 0.8, 1.3)
			_scatter(["bush_a", "bush_b"], 10, 34, 40, 0.7, 1.0)
			_jetty(deg_to_rad(250.0))
			_scatter_shore(["rowboat"], 3, 1.5, 4.0)
			_scatter_shore(["lobster_pot", "barrel", "fishing_net", "mooring_post", "driftwood"], 16, 0.5, 5.0, 0.9, 1.1)
		"woodland":
			_scatter(["tree_round_c", "tree_birch", "tree_round_b"], 9, 10, 36, 0.8, 1.1, 2.0, ["cyl", 0.35, 4.0])
			_scatter(["fern"], 45, 4, 46, 0.7, 1.3)
			_scatter(["bush_a", "bush_b", "bush_berry"], 26, 8, 46, 0.7, 1.1)
			_scatter(["mushroom_red", "mushroom_cluster"], 26, 6, 44, 0.8, 1.3)
			_scatter(["flowers_a", "flowers_b"], 40, 4, 46)
			_scatter(["grass_tuft_a", "grass_tuft_b"], 220, 4, 48, 0.8, 1.3)
			_scatter(["log", "stump"], 8, 12, 40, 0.8, 1.1, 2.2, ["box", Vector3(1.4, 0.8, 1.4)])
			_place("beehive", Vector3(-12, 0, 8), 1.0, null, ["box", Vector3(0.9, 1.0, 0.9)])
			_scatter_shore(["driftwood", "rock_small_b"], 10, 1.5, 7.0)
		"marsh":
			for k in 7:
				var a := rng.randf() * TAU
				var p := Vector3(sin(a), 0, cos(a)) * rng.randf_range(8, 40)
				if not _free(p, 3.0):
					continue
				var size := Vector2(rng.randf_range(3.0, 6.0), rng.randf_range(2.5, 5.0))
				_pond(p, size, Color("4f8f86"), Color("6a5a3e"))
				for j in 3:
					var lp := p + Vector3(rng.randf_range(-0.5, 0.5) * size.x, 1.56, rng.randf_range(-0.5, 0.5) * size.y)
					_place("lily_pads" if j == 0 else "lily_pads_small", lp, rng.randf_range(0.8, 1.2))
			_scatter(["reeds_clump", "cattails"], 60, 6, 47, 0.7, 1.2)
			_scatter(["marsh_tussock"], 70, 4, 47, 0.7, 1.3)
			_scatter(["grass_tuft_b", "grass_tuft_a"], 160, 4, 48, 0.9, 1.4)
			_scatter(["flowers_b"], 18, 8, 40)
			_scatter(["willow"], 3, 12, 36, 0.8, 1.0, 2.5, ["cyl", 0.6, 3.0])
			# A boardwalk off the landing to the west.
			for k in 6:
				var bp := Vector3(-8.0 - k * 3.0, 0, 17.0 - k * 0.6)
				_place("boardwalk", bp + Vector3(0, TOP - 0.3, 0), 1.0, PI / 2 + 0.2, [])
			_scatter_shore(["reeds_clump", "marsh_tussock", "cattails"], 40, 0.0, 6.0, 0.8, 1.2)
		"reef":
			_scatter(["palm_a", "palm_b"], 7, 12, 38, 0.8, 1.1, 2.0, ["cyl", 0.4, 5.0])
			_scatter(["shell_conch", "shell_scallop", "starfish"], 70, 4, 47, 0.9, 1.4)
			_scatter(["grass_tuft_b"], 90, 10, 46, 0.8, 1.2)
			_scatter(["bush_b", "bush_a"], 12, 14, 42, 0.6, 0.9)
			_scatter(["flowers_a"], 20, 10, 40)
			_scatter_shore(["shell_scallop", "starfish", "shell_conch"], 40, 1.0, 6.0, 1.0, 1.5)
			_scatter_shore(["beach_rock", "driftwood"], 12, 2.0, 7.0, 0.6, 1.0)
			_scatter_shore(["coral_branch", "coral_tubes", "coral_fan"], 18, 7.0, 10.0, 1.0, 1.5)
			_place("rowboat", Vector3(-22, 0, 47), 1.0, 0.6)
		"badlands":
			_scatter(["dry_shrub", "tumbleweed", "rock_small_a", "rock_small_b", "cactus_round"], 110, 4, 47, 0.8, 1.3)
			_scatter(["cactus_pads"], 10, 8, 40, 0.8, 1.1, 1.5, ["cyl", 0.5, 1.6])
			_scatter(["cactus_tall"], 5, 10, 36, 0.8, 1.1, 1.5, ["cyl", 0.55, 5.0])
			_scatter(["mesa_small"], 3, 12, 36, 0.6, 0.9, 3.0, ["cyl", 2.5, 4.8])
			_scatter(["bones"], 4, 8, 40)
			_scatter(["grass_tuft_b"], 60, 6, 46, 0.8, 1.2)
			_scatter_shore(["beach_rock", "driftwood"], 12, 2.0, 8.0, 0.5, 0.9)
		"peaks":
			_scatter(["pine_snow", "pine_snow_small"], 14, 10, 38, 0.8, 1.15, 1.5, ["cyl", 0.4, 3.0])
			_scatter(["rock_snowy_a", "rock_snowy_b"], 10, 10, 38, 0.6, 1.0, 2.5, ["box", Vector3(2.2, 1.5, 1.8)])
			_scatter(["ice_chunk"], 6, 12, 40, 0.6, 1.0)
			_scatter(["alpine_flowers"], 80, 4, 46, 0.9, 1.4)
			_scatter(["grass_tuft_a", "grass_tuft_b"], 70, 4, 46, 0.8, 1.2)
			_scatter_shore(["rock_snowy_a", "ice_chunk", "rock_small_b"], 20, 1.0, 8.0, 0.5, 1.0)
		"sky":
			_scatter(["sky_flower", "sky_puffball", "sky_bells"], 90, 4, 46, 0.8, 1.3)
			_scatter(["flowers_a", "flowers_b"], 60, 4, 46)
			_scatter(["grass_tuft_a", "grass_tuft_b"], 200, 4, 48, 0.8, 1.3)
			_scatter(["crystal_cluster_b"], 10, 10, 38, 0.7, 1.1, 1.0, ["cyl", 0.4, 2.0])
			_scatter(["bush_a", "bush_b"], 10, 12, 44, 0.7, 1.0)
			# Rock lumps hanging from the underside.
			for k in 16:
				var a := TAU * k / 16.0 + rng.randf_range(-0.15, 0.15)
				var f := rng.randf_range(0.3, 0.85)
				var y := 0.0
				for j in SKY_UNDER.size() - 1:
					if f <= SKY_UNDER[j][0] and f >= SKY_UNDER[j + 1][0]:
						y = lerpf(SKY_UNDER[j + 1][2], SKY_UNDER[j][2], (f - SKY_UNDER[j + 1][0]) / (SKY_UNDER[j][0] - SKY_UNDER[j + 1][0]))
				var s := rng.randf_range(2.0, 3.5)
				var hp := Vector3(sin(a), 0, cos(a)) * _outline_r(a) * f * 0.92
				hp.y = y - 3.4 * s + 2.5
				_place("floating_rock", hp, Vector3(s, s * rng.randf_range(1.0, 1.6), s), null, [], Color("8d82a8"))
			# Little rocks drifting round the island and clouds hugging its underside.
			for k in 14:
				var a := deg_to_rad(40.0 + k * 21.0) + rng.randf_range(-0.1, 0.1)
				var fp := Vector3(sin(a), 0, cos(a)) * rng.randf_range(58, 80)
				fp.y = rng.randf_range(-12.0, 10.0)
				_place("floating_rock", fp, rng.randf_range(0.6, 1.6))
			for k in 10:
				var a := TAU * k / 10.0 + rng.randf_range(-0.2, 0.2)
				var cp := Vector3(sin(a), 0, cos(a)) * rng.randf_range(20, 38)
				cp.y = rng.randf_range(-24.0, -10.0)
				_place("cloud_lump_large", cp, rng.randf_range(1.2, 1.9))


## A jetty running out to sea from the shore at `angle`, with boats and posts.
func _jetty(angle: float) -> void:
	var dir := Vector3(sin(angle), 0, cos(angle))
	var start := _outline_r(angle) - 1.0
	for k in 7:
		var p := dir * (start + k * 4.0)
		p.y = 1.3
		_place("jetty_section", p, 1.0, angle, [])
		_collider(p, angle, Vector3.ONE, ["box", Vector3(2.4, 0.2, 4.0)])
	var side := Vector3(dir.z, 0, -dir.x)
	for k: int in [2, 5]:
		var bp := dir * (start + k * 4.0) + side * 2.8
		bp.y = 0.05
		_place("rowboat", bp, 1.0, angle + rng.randf_range(-0.2, 0.2))
	_place("mooring_post", dir * (start + 26.5) + Vector3(0, 1.5, 0) + side * 1.0, 1.0)
	_place("lamp_post", dir * (start + 26.0) + Vector3(0, 1.5, 0) - side * 1.0, 1.0, angle)
	_place("barrel_group", dir * (start + 2.0) + Vector3(0, 1.5, 0) + side * 0.6, 0.7)
