class_name UpdraftsDB
extends RefCounted
## Where the updrafts are (see scripts/world/updrafts.gd, which builds them).
##
## Every island gets:
## - a dock updraft beside the ship's anchor (DOCK, anchor-local), so a player
##   can glide off the ship, ride up and sail in to the island;
## - the spots listed for it in SPOTS (island-centre-local x/z, centre =
##   anchor - (0, 0, 80)), or, when it has none, AUTO_COUNT columns over its
##   highest ground (cliffs, peaks), found with raycasts.
##
## To tune: "rise" is how far above the ground the lift reaches (metres),
## "r" the column radius, "lift" the upward speed (m/s).

const DOCK := {"at": Vector3(-22, 0, -16), "rise": 34.0, "r": 7.0, "lift": 9.0}

const SPOTS := {
	"puffin_isle": [
		{"at": Vector2(-36, 18), "rise": 26.0, "r": 6.5, "lift": 9.0},  # off the sea cliff
		# (round 5 video review: the column over the grassy hill sat on the first
		# rescue and looked like a tornado beside the puffin; removed)
		{"at": Vector2(-8, -112), "rise": 40.0, "r": 7.0, "lift": 9.0},  # off the tall north cliffs
	],
}

## Columns placed automatically on islands not in SPOTS.
const AUTO_COUNT := 2
const AUTO := {"rise": 24.0, "r": 6.5, "lift": 9.0}
## How far from the centre to search for high ground, and the grid step.
const AUTO_RADIUS := 85.0
const AUTO_STEP := 8.0
## Auto columns stand at least this far apart.
const AUTO_SPACING := 35.0
