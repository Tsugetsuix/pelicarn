class_name LiveryDB
## "Make the ship yours" (v1 push 4): the Pelicarn's paint, balloon, figurehead
## and deck lights, as plain data. The Livery autoload (scripts/autoload/livery.gd)
## keeps the crew's picks; scripts/ship/ship_look.gd paints the ship from them;
## the paint locker on deck (scripts/ship/paint_locker.gd) opens the picker
## (scripts/ui/livery_screen.gd).
##
## Every option: [name, colour or number, animals set free before it unlocks].
## "Set free" counts the crew's releases (Keepsakes.trophies), so the choice
## grows as you rescue. (Unlock numbers are guesses: tune after a playtest.)
## Figureheads are different: a few to start with, plus a brass one of every
## species the crew has set free (FIGURE_SPECIES_FROM).

## The parts in the order the picker shows them: key -> [title, hint line].
const PARTS := {
	"hull": ["Hull paint", "The painted sides of the hull."],
	"feathers": ["Feathers", "The pelican's own plumage: head, neck and chest."],
	"balloon": ["Balloon pattern", "Painted onto the canvas gasbag."],
	"balloon_paint": ["Balloon colours", "The colours of the balloon pattern."],
	"figurehead": ["Figurehead", "A brass figure riding on the beak."],
	"lights": ["Deck lights", "Strung over the deck. They glow at night."],
}
const PART_KEYS := ["hull", "feathers", "balloon", "balloon_paint", "figurehead", "lights"]

## Hull paint. null colour = the ship's own white.
const HULLS := [
	["Pelican white", null, 0],
	["Sea teal", Color(0.2, 0.56, 0.56), 0],
	["Harbour blue", Color(0.24, 0.42, 0.68), 0],
	["Berry red", Color(0.7, 0.24, 0.24), 1],
	["Sunflower", Color(0.95, 0.76, 0.3), 2],
	["Fern green", Color(0.33, 0.55, 0.33), 3],
	["Plum", Color(0.48, 0.3, 0.52), 5],
	["Midnight", Color(0.16, 0.2, 0.32), 8],
]

## Feathers (head, neck, chest, wings). null = white.
const FEATHERS := [
	["White pelican", null, 0],
	["Cream", Color(0.96, 0.9, 0.76), 0],
	["Gull grey", Color(0.74, 0.76, 0.8), 1],
	["Rosy", Color(0.97, 0.78, 0.76), 3],
	["Brown pelican", Color(0.62, 0.52, 0.42), 6],
]

## Balloon patterns: number = `pattern` in shaders/balloon_pattern.gdshader.
const BALLOONS := [
	["Plain canvas", 0, 0],
	["Stripes", 1, 0],
	["Patches", 2, 0],
	["Waves", 4, 1],
	["Stars", 3, 2],
	["Feathers", 5, 4],
	["Sunburst", 6, 7],
]

## Balloon colours: [name, [colour a, colour b], set free].
const BALLOON_PAINTS := [
	["Teal and red", [Color(0.17, 0.56, 0.55), Color(0.89, 0.27, 0.23)], 0],
	["Sunny", [Color(0.96, 0.74, 0.25), Color(0.9, 0.42, 0.2)], 0],
	["Sea", [Color(0.24, 0.46, 0.74), Color(0.92, 0.95, 0.98)], 0],
	["Meadow", [Color(0.38, 0.62, 0.32), Color(0.96, 0.86, 0.4)], 1],
	["Berry", [Color(0.72, 0.25, 0.4), Color(0.98, 0.84, 0.88)], 2],
	["Night sky", [Color(0.18, 0.22, 0.42), Color(0.98, 0.84, 0.4)], 4],
]

## Deck lights: [name, kind, set free]. Kinds are drawn by ship_look.gd.
const LIGHTS := [
	["None", "none", 0],
	["Warm bulbs", "bulbs", 0],
	["Paper lanterns", "lanterns", 1],
	["Glass floats", "floats", 3],
]

## Figureheads to start with: [name, kind, set free]. "species:<id>" ones are
## added for every species the crew has set free (a brass statue of it).
const FIGUREHEADS := [
	["None", "none", 0],
	["Brass sun", "sun", 0],
	["Ship's bell", "bell", 0],
	["Compass star", "star", 2],
]

## Where the figurehead stands, in ship space (on top of the beak, a little
## back from the tip, like a hood ornament), and how tall a brass animal is made.
const FIGURE_SPOT := Vector3(0.0, 22.6, -37.6)
const FIGURE_HEIGHT := 2.6

## Ship model materials each part paints (resource names in pelicarn.glb).
## One white material covers the pelican's body and the hull sides: feathers
## recolour all of it, hull paint goes over the part aft of HULL_FROM_Z and below
## HULL_BELOW_Y (ship space; shaders/hull_paint.gdshader).
const HULL_MATERIALS := ["ship_feather"]
const HULL_FROM_Z := -7.5
const HULL_BELOW_Y := 9.6
const FEATHER_MATERIALS := ["ship_feather"]
const BALLOON_MATERIALS := ["ship_envcanvas", "ship_envcanvas2", "ship_canvas"]
const BALLOON_MESH := "Envelope_mesh"

## How far from the paint locker a player may change things (co-op check).
const LOCKER_RANGE := 12.0


## The option list of a part (figureheads include released species).
static func options(part: String, released: Array = []) -> Array:
	match part:
		"hull":
			return HULLS
		"feathers":
			return FEATHERS
		"balloon":
			return BALLOONS
		"balloon_paint":
			return BALLOON_PAINTS
		"lights":
			return LIGHTS
		"figurehead":
			var out: Array = FIGUREHEADS.duplicate()
			for id in released:
				var sp: Dictionary = SpeciesDB.get_species(str(id))
				if sp.is_empty():
					continue
				out.append(["Brass " + str(sp.get("name", id)).to_lower(), "species:" + str(id), 0])
			return out
	return []


## The figurehead kind ("sun", "species:atlantic_puffin"...) of an option.
static func figure_kind(index: int, released: Array) -> String:
	var opts := options("figurehead", released)
	return str(opts[clampi(index, 0, opts.size() - 1)][1]) if not opts.is_empty() else "none"
