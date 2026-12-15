class_name SkyDB
extends RefCounted
## The sky between the islands: wind streams, floating salvage and the sea
## barriers you see while flying Pelicarn by hand (scripts/ship/ship_flight.gd,
## scripts/world/sky.gd). Plain data; change the numbers freely.

## Wind streams: a tube of moving air from `from` to `to` (world positions,
## the y is the height). Inside it Pelicarn is pushed along at up to
## `strength` m/s (strongest in the middle). A stream only blows once its
## `sea` is open (Progress.can_enter_sea).
const STREAMS := [
	# Hearthwater Sea (open from the start)
	{"id": "puffin_gullrock", "sea": "hearthwater", "from": Vector3(-60, 50, 140), "to": Vector3(-270, 52, 350), "width": 46.0, "strength": 14.0},
	{"id": "gullrock_saltmere", "sea": "hearthwater", "from": Vector3(-220, 56, 470), "to": Vector3(200, 56, 680), "width": 50.0, "strength": 16.0},
	{"id": "saltmere_puffin", "sea": "hearthwater", "from": Vector3(200, 48, 480), "to": Vector3(40, 46, 200), "width": 44.0, "strength": 14.0},
	# Greenmantle Sea (past the Mistbank)
	{"id": "bramble_hollowwood", "sea": "greenmantle", "from": Vector3(-110, 52, -640), "to": Vector3(-310, 52, -800), "width": 44.0, "strength": 14.0},
	{"id": "reedmarsh_bramble", "sea": "greenmantle", "from": Vector3(300, 50, -880), "to": Vector3(110, 50, -660), "width": 44.0, "strength": 14.0},
	# Sunspill Sea (past the Stillwater)
	{"id": "shell_coral", "sea": "sunspill", "from": Vector3(640, 55, -270), "to": Vector3(880, 55, -220), "width": 46.0, "strength": 15.0},
	{"id": "redrock_dune", "sea": "sunspill", "from": Vector3(720, 55, 370), "to": Vector3(880, 55, 450), "width": 46.0, "strength": 15.0},
	# Frostcrown Sea (past the Ice Gate)
	{"id": "frostbell_eagle", "sea": "frostcrown", "from": Vector3(-660, 80, -300), "to": Vector3(-880, 90, -320), "width": 46.0, "strength": 15.0},
	# The Skyreach: a rising updraft from Gullrock up to the floating isles.
	{"id": "skyreach_updraft", "sea": "skyreach", "from": Vector3(-420, 60, 450), "to": Vector3(-600, 170, 530), "width": 50.0, "strength": 16.0},
]

## Floating salvage: crates on little balloons drifting between the islands.
## The winch on deck reels one in when it is within WINCH_RANGE of the hull.
const SALVAGE_MAX := 4            # crates in the sky at once
const SALVAGE_START := 3          # crates when the world starts
const SALVAGE_RESPAWN := 75.0     # seconds between new crates
const SALVAGE_LIFETIME := 900.0   # seconds before a crate drifts out of sight
const SALVAGE_SUPPLIES := [2, 4]  # supplies per crate (min, max)
const WINCH_RANGE := 15.0         # metres from the hull
const REEL_SECONDS := 2.0

## Sea barriers: around every island of a sea you can't enter yet there is a
## wall of weather (radius in metres around the island centre). Flying into
## it pushes Pelicarn back with a message. Once the sea's upgrade is built
## the wall stays up but lets the ship through; the first time she flies
## into it (by hand or on the autopilot) the `crossed` line shows and every
## wall of that sea parts (Progress.crossed).
const BARRIER_RADIUS := 230.0
## Flying into a locked sea's wall (playtest round 4, B9): the ship stops
## (throttle to Stop) and swings round to face out over BARRIER_TURN_SECONDS,
## and the sea's message is not repeated within BARRIER_NOTE_SECONDS. Guesses.
const BARRIER_TURN_SECONDS := 16.0
const BARRIER_NOTE_SECONDS := 20.0
## Round 7 (video 3:13-3:17, "stops and turns like a machine"): she sees the
## wall BARRIER_LOOKAHEAD seconds of travel ahead and eases to a stop over
## BARRIER_BRAKE_SECONDS (stopping takes about half that many seconds of her
## speed in metres), rearing nose-up by up to BARRIER_REAR rad and shuddering
## (BARRIER_SHUDDER rad, fading over BARRIER_SHUDDER_SECONDS); then she turns
## to face out at up to BARRIER_TURN_RATE rad/s (giving up after
## BARRIER_TURN_SECONDS). Guesses.
const BARRIER_LOOKAHEAD := 1.4
const BARRIER_BRAKE_SECONDS := 1.8
const BARRIER_REAR := 0.035
const BARRIER_SHUDDER := 0.02
const BARRIER_SHUDDER_SECONDS := 1.6
const BARRIER_TURN_RATE := 0.3
const BARRIERS := {
	"greenmantle": {"text": "The Mistbank is too thick to fly through. Pelicarn turns back. (Needs the fog lantern.)",
		"crossed": "The fog lantern cuts a bright path through the Mistbank. Green islands appear out of the haze: the Greenmantle Sea!",
		"color": Color(0.86, 0.9, 0.92, 0.55)},
	"sunspill": {"text": "The Stillwater: not a breath of wind, the propellers just flap. (Needs the steam boiler.)",
		"crossed": "The boiler roars and the propellers bite. Pelicarn chugs out of the Stillwater into the warm Sunspill Sea!",
		"color": Color(0.98, 0.88, 0.62, 0.45)},
	"frostcrown": {"text": "The Ice Gate is all drifting ice. Pelicarn bumps off it. (Needs the brass hull plating.)",
		"crossed": "Ice scrapes and clinks off the brass plates, and Pelicarn noses through the Ice Gate into the Frostcrown Sea!",
		"color": Color(0.72, 0.88, 1.0, 0.55)},
	"skyreach": {"text": "The Cloudwall storm front is too rough. Pelicarn is blown back. (Needs the storm sails.)",
		"crossed": "The storm sails snap taut and the big gasbag lifts her up through the Cloudwall. Above the clouds: the Skyreach!",
		"color": Color(0.62, 0.6, 0.78, 0.6)},
}


## Active streams (their sea is open).
static func open_streams(progress: Node) -> Array:
	return STREAMS.filter(func(s: Dictionary) -> bool: return progress.can_enter_sea(String(s.sea)))
