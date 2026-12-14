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
	"aid_tangled": ["It's caught in old line. Free it first."],
	"aid_hurt_leg": ["Its leg's hurt. Calm it first, then lift it."],
	"aided": ["Well done! Let's get it aboard.", "Up the beak ramp. I'll show you the pens."],
	"register": ["A %s! I'll add it to the archive."],
	## Said once aboard, at the treatment table (beat TABLE).
	"table": ["The treatment table first. Lay it down there and press E: a good bandage helps it heal."],
	"pen": ["This pen's free. Put it down inside, gently."],
	"feed": ["Now, dinner. The crate by the pen has food.", "Pick something and put it in the bowl."],
	"handoff": ["There. It's safe with us now.",
		"From here it's your call. Watch its wild kin to learn what it needs.",
		"I'll be in the head room if you need me."],
}

## Wren stops and waits when nobody is closer to her than this (m).
const WAIT_DIST := 12.0
## ...and walks on once someone is this close again (m).
const RESUME_DIST := 7.0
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
## A player this close to the hurt animal also ends the walk there (m).
const SNEAK_RANGE := 11.0
## Crouching this close to it counts as creeping up (m).
const CROUCH_NEAR := 10.0
## A treat landing this close to it counts (m).
const TREAT_NEAR := 7.0
## Players further away than this don't hear her lines (m).
const HEAR_RANGE := 30.0
## Seconds between two of her lines.
const SAY_GAP := 3.6
## Seconds she spends saying hello before she walks.
const GREET_SECONDS := 6.5
## A new game that has run less than this (s) starts with the hello at the ramp.
const GREET_WINDOW := 4.0
## After the goodbye she is gone at the latest after this many seconds.
const HANDOFF_MAX := 30.0
## Seconds between two "this way!" calls while she waits.
const WAIT_CALL_GAP := 14.0
