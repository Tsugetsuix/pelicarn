class_name OpeningDB
extends RefCounted
## Lines and numbers for the guided opening: Archivist Wren walking the first
## rescue with you (scripts/npc/wren_guide.gd). Plain data; change freely.
##
## Every number here is a first guess (2026-12-14) until a playtest says
## otherwise.

## What Wren says when she starts a beat (or something happens). Lines are
## spoken as crew subtitles, one after another, only to players near her.
## "%s" is the patient's short name ("puffin").
const LINES := {
	"greet": ["There you are! I'm Wren. I keep Pelicarn's archive.",
		"Something is crying out on the island. Walk with me."],
	"lead": ["There you are. This way, it's not far."],
	"wait": ["This way!", "Over here! It's not far.", "Keep close, I'll wait."],
	"sneak": ["Shh. There. See it?",
		"Crouch down low and creep closer. Slowly, now."],
	"treat": ["Good. Toss it a treat.", "A little food helps them feel safe."],
	"scared": ["Oh! Too quick. Let it settle, then try again, low and slow."],
	"aid": ["It's calm. Go on, gently."],
	## Said instead of "aid" for these injury cases (InjuryDB ids).
	"aid_hurt_wing": ["Its wing's hurt. Steady it first, then it can ride in your basket."],
	"aid_tangled": ["It's caught in old fishing line. Free it first."],
	"aid_hurt_leg": ["Its leg's hurt. Calm it first, then lift it."],
	## Said instead of "aided" while nobody holds the patient yet (round 8, B2).
	"pickup": ["Pick it up gently, then we go."],
	"aided": ["Well done! Let's get it aboard.", "Up the beak ramp. I'll show you the pens."],
	"register": ["A %s! I'll add it to the archive."],
	## Said once aboard, at the treatment table (beat TABLE).
	"table": ["The treatment table first. Lay it down there and press E: a good bandage helps it heal."],
	"pen": ["This pen's free. Put it down inside, gently."],
	"feed": ["Now, dinner. The crate by the pen has food.", "Pick something and put it in the bowl."],
	## Said once it is fed but its basin isn't right yet (round 6).
	"water": ["Good. Now water: fill a bucket at the pump between the pens.",
		"Puffins bathe in seawater. Pour it into the basin."],
	"handoff": ["There. It's safe with us now.",
		"It mends while it sleeps. Rest in the hammock tonight and look in on it in the morning.",
		"I'll be in the head room if you need me."],
}

## Wren stops and waits when nobody is closer to her than this (m). Round 5
## video review: was 12, she got far ahead while you looked around.
const WAIT_DIST := 6.0
## ...and walks on once someone is this close again (m) (was 7).
const RESUME_DIST := 3.5
## Further than this from every player, she catches up out of sight (m).
const CATCH_UP_DIST := 40.0
## Trying to walk but hardly moving for this long counts as stuck (s).
const STUCK_SECONDS := 3.0
## Walking pace (m/s), the pace when someone is right behind her, and creeping.
const WALK_SPEED := 2.8
const HURRY_SPEED := 4.4
const CREEP_SPEED := 1.3
## She stops this far from the hurt animal (m).
const APPROACH_DIST := 7.0
## While standing she keeps at least this far from the nearest player (m, guess).
const PERSONAL_DIST := 2.2
## A player this close to the hurt animal also ends the walk there (m).
const SNEAK_RANGE := 11.0
## Crouching this close to it counts as creeping up (m).
const CROUCH_NEAR := 10.0
## A treat landing this close to it counts (m).
const TREAT_NEAR := 7.0
## Players further away than this don't hear her lines (m).
const HEAR_RANGE := 30.0
## Reading time of a line (round 5 video review, guesses): characters per
## second, the shortest a line shows, and how long a subtitle stays after it
## has been read. Wren stands, faces you and doesn't walk on for the reading
## time; her next line comes LINE_HOLD + LINE_PAUSE later, so her subtitles
## never pile up behind each other.
const READ_PACE := 15.0
const LINE_MIN := 2.5
const LINE_HOLD := 1.0
const LINE_PAUSE := 0.2
## Seconds she spends saying hello before she walks.
const GREET_SECONDS := 6.5
## A new game that has run less than this (s) starts with the hello at the ramp.
const GREET_WINDOW := 4.0
## After the goodbye she is gone at the latest after this many seconds.
const HANDOFF_MAX := 30.0
## Seconds Wren waits by the pen for the water once it is fed (guess).
const WATER_WAIT_MAX := 150.0
## Seconds between two "this way!" calls while she waits.
const WAIT_CALL_GAP := 14.0


## Seconds a line needs to be read (at least LINE_MIN). Also used by the HUD's
## subtitles (hud_feed.gd), which then stay LINE_HOLD longer.
static func line_seconds(line: String) -> float:
	return maxf(LINE_MIN, line.length() / READ_PACE)
