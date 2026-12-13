class_name LookGrading
extends RefCounted
## Colour mood per island. Each island theme has its own grading (light tint,
## ambient tint, fog/haze colour, saturation, contrast, haze amount). The world's
## day_night.gd asks `sample(camera_position)` a few times a second and blends the
## result into the sun, ambient light, fog and sky. Weights come from the distance
## to every island anchor (group "anchor"), so sailing between islands crossfades.
##
## Grounded look (round 5): shade sides now get only the sky fill (no toon shade
## band), so ambient tints show more; they are kept close to white and warm.
##
## Add a theme: put an entry in THEMES. Map a hand-built island: HAND_THEMES.

const THEMES := {
	# Open sea / default: clean and bright.
	"sea": {"light": Color(1.02, 1.0, 0.97), "ambient": Color(1, 1, 1), "fog": Color(0.80, 0.90, 1.0),
		"sat": 1.0, "contrast": 1.0, "haze": 1.0, "sky": Color(1, 1, 1)},
	# Puffin Isle, home: warm and friendly.
	"home": {"light": Color(1.04, 1.0, 0.93), "ambient": Color(1.02, 0.99, 0.96), "fog": Color(0.85, 0.90, 0.98),
		"sat": 1.0, "contrast": 1.02, "haze": 0.9, "sky": Color(1.0, 0.99, 0.97)},
	# Sea cliffs: cool, breezy, a little grey sea-spray haze.
	"cliffs": {"light": Color(0.97, 0.99, 1.04), "ambient": Color(0.94, 0.98, 1.06), "fog": Color(0.78, 0.86, 0.92),
		"sat": 0.92, "contrast": 1.04, "haze": 1.35, "sky": Color(0.95, 0.98, 1.02)},
	# Harbour town: honey afternoon light.
	"harbour": {"light": Color(1.06, 0.99, 0.9), "ambient": Color(1.03, 0.97, 0.94), "fog": Color(0.95, 0.88, 0.80),
		"sat": 1.02, "contrast": 1.03, "haze": 1.0, "sky": Color(1.03, 0.98, 0.94)},
	# Woodland: green-gold, leafy ambient, soft haze.
	"woodland": {"light": Color(1.03, 1.0, 0.92), "ambient": Color(0.90, 1.04, 0.88), "fog": Color(0.78, 0.88, 0.74),
		"sat": 0.98, "contrast": 1.04, "haze": 1.2, "sky": Color(0.97, 1.02, 0.94)},
	# Marsh: muted, damp, yellow-green haze.
	"marsh": {"light": Color(1.02, 1.0, 0.9), "ambient": Color(0.96, 1.0, 0.92), "fog": Color(0.82, 0.85, 0.72),
		"sat": 0.9, "contrast": 0.98, "haze": 1.9, "sky": Color(0.98, 1.0, 0.92)},
	# Reef: vivid tropical turquoise.
	"reef": {"light": Color(1.04, 1.01, 0.94), "ambient": Color(0.92, 1.03, 1.06), "fog": Color(0.70, 0.93, 0.95),
		"sat": 1.06, "contrast": 1.04, "haze": 0.8, "sky": Color(0.96, 1.02, 1.04)},
	# Badlands: hot orange light, peach haze.
	"badlands": {"light": Color(1.06, 0.98, 0.88), "ambient": Color(1.03, 0.96, 0.92), "fog": Color(0.98, 0.84, 0.70),
		"sat": 1.04, "contrast": 1.07, "haze": 1.3, "sky": Color(1.05, 0.97, 0.90)},
	# Peaks: crisp cold light, blue shadows.
	"peaks": {"light": Color(1.0, 0.99, 1.03), "ambient": Color(0.93, 0.97, 1.08), "fog": Color(0.82, 0.90, 1.0),
		"sat": 0.94, "contrast": 1.06, "haze": 1.1, "sky": Color(0.95, 0.99, 1.05)},
	# Sky islands: dreamy lavender and pink.
	"sky": {"light": Color(1.04, 0.98, 1.02), "ambient": Color(1.0, 0.94, 1.08), "fog": Color(0.92, 0.86, 1.0),
		"sat": 1.0, "contrast": 0.98, "haze": 0.9, "sky": Color(1.02, 0.97, 1.05)},
}

## Hand-built islands (not in IslandsDB.ISLANDS).
const HAND_THEMES := {
	"puffin_isle": "home", "bramble_isle": "woodland", "shell_cay": "reef",
	"redrock": "badlands", "frostbell": "peaks",
}

## Full mood within INNER metres of an island centre, none past OUTER.
const INNER := 140.0
const OUTER := 380.0
## The anchor sits this far from the island centre (towards +z).
const ANCHOR_OFFSET := Vector3(0, 0, 80)

var _anchors: Array = []   # [[centre: Vector3, theme: String], ...]
var _refresh := 0.0


static func theme_of(island_id: String) -> String:
	if HAND_THEMES.has(island_id):
		return HAND_THEMES[island_id]
	var db: Dictionary = IslandsDB.ISLANDS
	if db.has(island_id):
		var t: String = db[island_id].get("theme", "sea")
		return t if THEMES.has(t) else "sea"
	return "sea"


func _collect(tree: SceneTree) -> void:
	_anchors.clear()
	for a in tree.get_nodes_in_group("anchor"):
		var id: String = a.get("island_id") if a.get("island_id") != null else ""
		if id == "":
			continue
		var centre: Vector3 = (a as Node3D).global_position - ANCHOR_OFFSET
		_anchors.append([centre, theme_of(id)])


## Blended grading at this position. `delta` is time since the last call.
func sample(tree: SceneTree, pos: Vector3, delta: float) -> Dictionary:
	_refresh -= delta
	if _refresh <= 0.0 or _anchors.is_empty():
		_collect(tree)
		_refresh = 3.0
	var weights := {}
	var total := 0.0
	for a in _anchors:
		var d := Vector2(pos.x - a[0].x, pos.z - a[0].z).length()
		var w := 1.0 - smoothstep(INNER, OUTER, d)
		if w > 0.0:
			weights[a[1]] = maxf(weights.get(a[1], 0.0), w)
	for k in weights:
		total += weights[k]
	# Whatever is left over is open sea.
	var sea_w := maxf(0.0, 1.0 - total)
	weights["sea"] = weights.get("sea", 0.0) + sea_w
	total = maxf(total + sea_w, 0.0001)
	var out := {"light": Color(0, 0, 0), "ambient": Color(0, 0, 0), "fog": Color(0, 0, 0),
		"sky": Color(0, 0, 0), "sat": 0.0, "contrast": 0.0, "haze": 0.0}
	for k in weights:
		var t: Dictionary = THEMES[k]
		var w: float = weights[k] / total
		for c in ["light", "ambient", "fog", "sky"]:
			out[c] += t[c] * w
		for f in ["sat", "contrast", "haze"]:
			out[f] += t[f] * w
	return out
