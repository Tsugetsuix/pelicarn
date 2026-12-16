class_name CreatureBrain
extends Node
## The shared behaviour of a wild (not yet rescued) injured creature: it
## wanders near where it was found, notices players, flees or hides, calms
## down, follows tossed food, rests, and tires out.
##
## Added as a child ("Brain") of every creature by creature.gd. The numbers
## come from its behaviour family (scripts/data/creature_families.gd), so one
## script covers all species.
##
## Co-op: only the host thinks and moves the creature. Net sends each loose
## creature's position, facing and state to clients about 10 times a second
## (`Net._creature_motion`), where this node only smooths the movement and
## shows the "?" / "!" bubble (`net_motion`).
##
## The brain is "active" while the creature is wild, not carried and not
## aboard the ship. Otherwise it does nothing.

enum S { IDLE, WANDER, ALERT, FLEE, HIDE, CORNERED, TIRED, SEEK_FOOD, EAT, REST, ROUTINE, GREET, FOLLOW, SOCIAL, RELEASE }

## Friends (animals the crew set free, meta "friend_id", see Keepsakes): they
## never take fright at players. When a player they haven't greeted on this
## visit comes within GREET_RANGE, they trot over (GREET), say hello with a hop,
## hearts and a call, then tag along for a while (FOLLOW).
const GREET_RANGE := 18.0
const GREET_REACH := 1.8
const GREET_GIVE_UP := 15.0
const FOLLOW_TIME := 25.0
## Friends don't wander further than this from home while tagging along.
const FOLLOW_LEASH := 45.0

## Daily routine of healthy wild animals (and calm hurt ones): what they do
## when left alone, so a quiet player can watch and learn their needs.
## routine name -> the care setting it shows (see Wildlife, which notices).
const ROUTINES := {"forage": "food", "nest": "nook", "bathe": "basin"}
## Chance, each time it would set off wandering, to do a routine instead.
const ROUTINE_CHANCE := 0.45

## Wild groups (healthy wildlife, see CreatureNatures.SOCIAL): Wildlife pairs
## up calm group mates now and then (`start_social`); state SOCIAL walks them
## together and does the activity (`social_kind`: groom, play, squabble).
## At bedtime they go to sleep next to a group mate ("huddle"), and in a
## flocking family one taking fright sends its mates within FLOCK_RANGE off too.
const FLOCK_RANGE := 10.0
## Quieter than this (a crouching player), a fright doesn't spread.
const SNEAK_NOISE := 0.3
const HUDDLE_RANGE := 10.0
## Seconds before an animal joins another group activity.
const SOCIAL_REST := Vector2(25.0, 50.0)
## Seconds it may take to walk over to its partner before giving up.
const SOCIAL_MEET_TIME := 9.0

## Alarm levels: looks up at ALERT_AT ("?"), runs or hides at FLEE_AT ("!").
const ALERT_AT := 0.35
const FLEE_AT := 1.0
const ALERT_MAX := 1.5
## Leaves the alert state once the alarm drops below this.
const CALM_AT := 0.2
## Stops running once the alarm drops below this.
const FLEE_END := 0.45
## Seconds of eating a treat, then seconds of being calm (easy to pick up).
const EAT_TIME := 6.0
const CALM_TIME := 12.0
## Seconds it stays cornered (can be picked up) before trying again.
const CORNER_TIME := 2.5
## Tossed food reaches this far (m) for a family with lure 1.0.
const LURE_RANGE := 16.0
## No player within this distance (m): the creature just sits and waits.
const DORMANT_RANGE := 70.0
const WATER_LEVEL := 0.0
## Height of the body above the ground while loose (no basket).
const LOOSE_BODY_Y := 0.02

var creature: Node3D
var p: Dictionary = {}
var state: int = S.IDLE
## 0 = relaxed, 1 = runs or hides, up to ALERT_MAX.
var alert: float = 0.0
var stamina: float = 8.0
var calm_timer: float = 0.0
## The routine being done in state ROUTINE ("forage", "nest", "bathe").
var routine: String = ""
## How often it has fled or hidden from a player (goal tips wait for one).
var scares: int = 0
## Held fast (a legend caught in wreckage, see scripts/world/restoration.gd):
## it hears players and looks about, but never moves, flees or does its trick.
var held: bool = false

# Looks, read by creature.gd (and set from the host on clients).
var anim_name: String = "idle"
var anim_speed: float = 1.0
## Extra height of the body: hops and the "glide" trick.
var hop_y: float = 0.0
var lift_y: float = 0.0
## 0..1, how curled up / hidden in its shell it is.
var hide_amount: float = 0.0

var _timer: float = 0.0
var _target: Vector3
var _has_target: bool = false
var _threat: Vector3
var _fails: int = 0
var _dash_t: float = 0.0
var _hop_t: float = 0.0
var _repath_t: float = 0.0
var _treat: Node3D = null
var _excl: Array[RID] = []
var _excl_t: float = 0.0
var _speed_now: float = 0.0
var _bubble: Label3D = null
var _bubble_t: float = 0.0
var _bubble_y: float = 1.3
var _last_state: int = -1
var _blink_t: float = -1.0
var _was_active: bool = false
var _last_social: String = ""
## How loud the loudest player it heard was (flock panic needs a loud one).
var _heard_noise: float = 0.0
# Clients: where the host last said the creature is.
var _net_pos: Vector3
var _net_yaw: float = 0.0
var _net_has: bool = false
## Friends: players (peer ids) greeted on this visit, and who we're greeting.
var _greeted: Dictionary = {}
var _greet_target: Node3D = null
## Group activity: what (groom, play, squabble, huddle), with whom, which
## side it plays (0 waits, 1 walks over; in a squabble, `_loses` gives way),
## seconds left once they have met (`social_on`).
var social_kind: String = ""
var social_on: bool = false
var _partner: Node3D = null
var _social_role: int = 0
var _social_t: float = 0.0
var _social_len: float = 0.0
var _social_cd: float = 0.0
var _social_centre: Vector3
var _loses: bool = false
var _huddled: bool = false
## Nature quirks: a sleepy one's nap (seconds left), a playful one's zoomies.
var _nap_t: float = 0.0
var _zoom: bool = false
## The release moment (state RELEASE, see release_moment.gd): seconds since it
## began, the releaser's peer id, where the basket was set down and the way
## out (a yaw; models face -Z). Host decides; clients get it in net_state.
var release_t: float = 0.0
var release_peer: int = 0
var release_spot: Vector3 = Vector3.ZERO
var release_dir: float = 0.0
var _release_check_t: float = 0.0


func _ready() -> void:
	creature = get_parent() as Node3D
	refresh_params()
	stamina = float(p.stamina)
	_social_cd = randf_range(3.0, SOCIAL_REST.x)
	_timer = randf_range(0.5, 2.5)
	_make_bubble()


## The injury case changes the family's numbers (InjuryDB "brain": numbers
## multiply, true/false replace; "pinned" = it can't run off, it struggles
## on the spot). Called by the creature whenever its case or first aid changes.
func apply_injury(mods: Dictionary) -> void:
	_injury_mods = mods
	refresh_params()


## The injury case's number changes (kept so a nature change re-applies them).
var _injury_mods: Dictionary = {}


## True while it can't run away (tangled, stuck).
func pinned() -> bool:
	return bool(p.get("pinned", false))


func family() -> String:
	return str(p.get("family", ""))


## The creature's nature ("" for none), see CreatureNatures.
func nature() -> String:
	return str(creature.get("nature")) if creature and creature.get("nature") != null else ""


## Family numbers with the creature's nature on top (again when it changes).
func refresh_params() -> void:
	var sid: String = str(creature.get("species_id"))
	p = CreatureFamilies.params(sid)
	CreatureNatures.apply(p, nature())
	for k in _injury_mods:
		var v: Variant = _injury_mods[k]
		if v is bool or not p.has(k):
			p[k] = v
		else:
			p[k] = float(p[k]) * float(v)
	stamina = minf(stamina, float(p.stamina))


func style() -> String:
	return str(p.get("style", "run"))


## True while the creature is loose: wild, not carried, not aboard the ship.
func is_active() -> bool:
	if creature == null or not creature.is_inside_tree() or not (creature.is_in_group("creature") or creature.is_in_group("wildlife")):
		return false
	# Holding still while someone gives it first aid (field_aid.gd).
	if bool(creature.get("in_aid")):
		return false
	if int(creature.get("state")) != 0 or creature.get("carrier") != null:
		return false
	var ship := get_tree().get_first_node_in_group("ship")
	return not (ship and creature.get_parent() == ship)


func state_name() -> String:
	return str(S.keys()[state])


# --- What players can do ---------------------------------------------------------

## True when a grab now would work: it hasn't noticed you, or it is eating,
## tired, cornered, asleep or calm. Shell creatures can always be picked up.
func can_be_caught(_player: Node3D = null) -> bool:
	if not is_active():
		return true
	if held:
		return false
	# First aid is done: it waits for the hands that helped it (round 8, B3).
	if awaiting_pickup():
		return true
	if bool(p.get("needs_lure", false)) and not lure_unlocked():
		return false
	if bool(p.get("catch_anyway", false)):
		return true
	match state:
		S.EAT, S.TIRED, S.CORNERED, S.REST:
			return true
		S.IDLE, S.WANDER, S.SEEK_FOOD, S.ROUTINE, S.SOCIAL:
			return alert < ALERT_AT or calm_timer > 0.0
	return false


## A grab that didn't work: it dashes off (or hides) and is now wary.
func on_grab_failed(player: Node3D) -> void:
	_threat = player.global_position
	_heard_noise = 1.0
	alert = ALERT_MAX
	if held:
		return
	_dash_t = 1.5
	_react()


## How much it wriggles once picked up (0 = snug, 1 = a real handful).
func wriggle_on_pickup() -> float:
	return clampf(_base_wriggle() + CreatureNatures.extra_wriggle(nature()), 0.0, 1.0)


func _base_wriggle() -> float:
	if calm_timer > 0.0:
		return 0.05
	match state:
		S.EAT, S.REST:
			return 0.05
		S.TIRED, S.CORNERED:
			return 0.7
		S.HIDE:
			return 0.5
		S.IDLE, S.WANDER, S.SEEK_FOOD, S.ROUTINE, S.SOCIAL:
			return 0.1 + alert * 0.5
	return 0.6


## Slipped out of someone's hands: lands scared and runs.
func startle(from: Vector3) -> void:
	_threat = from
	_heard_noise = 1.0
	alert = ALERT_MAX
	stamina = maxf(stamina, float(p.stamina) * 0.5)
	_react()


## For tests and cutscenes: calm, and stays calm for `seconds`.
func settle(seconds: float = 30.0) -> void:
	alert = 0.0
	_nap_t = 0.0
	calm_timer = seconds
	_set_state(S.IDLE)
	_timer = seconds


## A calm, idle animal strolls to `point` (a bird hide sends a gull to the
## scraps in front of it). False when it is busy, scared or held.
func wander_to(point: Vector3) -> bool:
	if pinned() or held or state not in [S.IDLE, S.WANDER] or alert >= ALERT_AT:
		return false
	if _flat(point - creature.global_position).length() > 30.0:
		return false
	force_wander(point)
	_timer = 14.0
	return true


## For tests: walk to a point now.
func force_wander(point: Vector3) -> void:
	_target = point
	_has_target = true
	_set_state(S.WANDER)
	_timer = 10.0


## Legendary creatures need the lure satchel and a clue about them.
func lure_unlocked() -> bool:
	var progress := get_node_or_null("/root/Progress")
	var archive := get_node_or_null("/root/Archive")
	if progress == null or archive == null or not progress.is_built("lure_satchel"):
		return false
	var sid: String = str(creature.get("species_id"))
	for need_id in SpeciesDB.need_ids(sid):
		if archive.has_note(sid, need_id):
			return true
		if archive.knows(sid, need_id) and not SpeciesDB.need(sid, need_id).get("known_at_start", false):
			return true
	return false


## Short mood for the label over its head.
func mood() -> String:
	if calm_timer > 0.0 and state in [S.IDLE, S.WANDER]:
		return "Calm and full"
	match state:
		S.ALERT:
			return "Wary..."
		S.FLEE:
			return "Running off!"
		S.HIDE:
			return "In its shell" if style() == "shell" else "Hiding"
		S.CORNERED:
			return "Struggling" if pinned() else "Cornered!"
		S.TIRED:
			return "Worn out"
		S.SEEK_FOOD:
			return "Sniffing a treat"
		S.EAT:
			return "Eating"
		S.REST:
			return "Asleep"
		S.ROUTINE:
			return {"forage": "Foraging", "nest": "Snug in its nook", "bathe": "Bathing"}.get(routine, "Busy")
		S.SOCIAL:
			return {"groom": "Grooming", "play": "Playing", "squabble": "Squabbling", "huddle": "Getting snug"}.get(social_kind, "With its group")
	return "Skittish"


## The goal line's catching tip for this creature, right now.
func hint() -> String:
	var name: String = str(creature.call("species_short_name"))
	match state:
		S.EAT:
			return "The %s is eating: pick it up now ({interact})!" % name
		S.TIRED:
			return "The %s is worn out: scoop it up ({interact})." % name
		S.CORNERED:
			return "The %s is cornered: pick it up ({interact})!" % name
		S.REST:
			return "The %s is asleep: tiptoe over and pick it up ({interact})." % name
		S.HIDE:
			if not bool(p.get("catch_anyway", false)):
				return "The %s is hiding: crouch ({crouch}), keep still and wait, or toss food ({toss})." % name
	if pinned():
		var case_hint := str(InjuryDB.get_case(str(creature.get("injury"))).get("hint", ""))
		if case_hint != "":
			return case_hint % name
	return str(p.get("hint", "Catch the %s.")) % name


# --- Host: thinking and moving ---------------------------------------------------

func _physics_process(delta: float) -> void:
	var active := is_active()
	if active != _was_active:
		_was_active = active
		if active:
			_on_became_active()
		else:
			_release_treat()
			hop_y = 0.0
			lift_y = 0.0
			hide_amount = 0.0
	if not active:
		_bubble.visible = false
		return
	if not multiplayer.is_server():
		return
	calm_timer = maxf(0.0, calm_timer - delta)
	_dash_t = maxf(0.0, _dash_t - delta)
	_nap_t = maxf(0.0, _nap_t - delta)
	_social_cd = maxf(0.0, _social_cd - delta)
	_excl_t -= delta
	if _excl_t <= 0.0:
		_excl_t = 1.0
		_refresh_exclusions()
	if _blink_t >= 0.0:
		_blink_step(delta)
		return
	if state == S.RELEASE:
		_release_step(delta)
		_update_looks(delta)
		return
	var near := _nearest_player_distance()
	if near > DORMANT_RANGE:
		_speed_now = 0.0
		return
	if is_friend():
		alert = 0.0
		if state != S.SOCIAL:
			_friend_step(delta)
	else:
		_hear(delta)
	if held:
		_held_step(delta)
		return
	if awaiting_pickup():
		# Aided but nobody holds it yet: it stays put and calm, however long.
		alert = 0.0
		calm_timer = maxf(calm_timer, 2.0)
		_held_step(delta)
		return
	_think(delta)
	if state != S.FLEE:
		stamina = minf(float(p.stamina), stamina + delta * 0.5)
	_update_looks(delta)


## True once first aid is done and nobody has picked the animal up yet: it
## stays where it is, calm, and can always be caught (round 8, B2/B3).
func awaiting_pickup() -> bool:
	return creature != null and bool(creature.get("aided")) and int(creature.get("state")) == 0 \
			and creature.get("carrier") == null and not bool(creature.get("wild_healthy")) \
			and not bool(creature.get("registered"))


## Caught fast: stays put, looks up when it hears someone, thrashes when scared.
func _held_step(delta: float) -> void:
	_speed_now = 0.0
	_has_target = false
	_set_state(S.ALERT if alert >= ALERT_AT else S.IDLE)
	_update_looks(delta)


func _on_became_active() -> void:
	alert = 0.0
	_has_target = false
	if state == S.RELEASE:
		return  # just set free: the release moment carries on
	_set_state(S.IDLE)
	_timer = randf_range(0.5, 2.0)
	_refresh_exclusions()


func _set_state(s: int) -> void:
	if s == state:
		return
	if state == S.SEEK_FOOD or state == S.EAT:
		if s != S.EAT:
			_release_treat()
	if state == S.SOCIAL:
		_leave_social()
	if s != S.WANDER:
		_zoom = false
	if state == S.REST and s != S.REST:
		_huddled = false
	state = s
	_repath_t = 0.0
	_fails = 0
	if s == S.FLEE or s == S.HIDE or s == S.CORNERED:
		_bubble_t = 1.4


func _nearest_player_distance() -> float:
	var best := INF
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		best = minf(best, _flat(pl.global_position - creature.global_position).length())
	return best


## Players' noise fills the alarm; quiet time drains it. Several players
## count together (herding works), and it flees from where the noise is.
func _hear(delta: float) -> void:
	var gain := 0.0
	var weighted := Vector3.ZERO
	var weights := 0.0
	var radius_mult := 0.35 if state == S.REST else 1.0
	_heard_noise = maxf(0.0, _heard_noise - delta * 0.3)
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		var d := _flat(pl.global_position - creature.global_position).length()
		var noise := noise_of(pl)
		var radius := float(p.notice_radius) * noise * radius_mult
		if d < radius:
			_heard_noise = maxf(_heard_noise, noise)
			var prox := 1.0 - d / radius
			# Close and loud is much scarier than far and quiet.
			gain += float(p.alert_rate) * sqrt(prox) * noise * 1.5
			weighted += pl.global_position * prox
			weights += prox
	if weights > 0.0:
		_threat = weighted / weights
	match state:
		S.SEEK_FOOD:
			gain *= 0.3
		S.EAT:
			gain *= 0.1
		S.TIRED:
			gain = 0.0
	if calm_timer > 0.0:
		gain *= 0.3
	alert = clampf(alert + (gain - float(p.calm_rate)) * delta, 0.0, ALERT_MAX)


## How loud a player is to this creature: 1 = sprinting, ~0.74 walking,
## 0.35 standing still, crouching much less (times the family's crouch_mult).
func noise_of(pl: Node3D) -> float:
	var v: Vector3 = pl.get("velocity") if pl.get("velocity") != null else Vector3.ZERO
	var speed := Vector2(v.x, v.z).length()
	var n: float
	if bool(pl.get("crouching")):
		n = (0.12 + 0.12 * clampf(speed / 2.5, 0.0, 1.0)) * float(p.crouch_mult)
	else:
		n = 0.35 + 0.65 * clampf((speed - 0.5) / 7.5, 0.0, 1.0)
	if absf(v.y) > 1.5 and not bool(pl.get("_swimming")):
		n += 0.15
	# Night animals notice a lit lantern from further off (scripts/player/lantern.gd).
	if bool(pl.get("lantern_on")) and family() == "night":
		n *= 1.35
	# Crouched behind a bird hide's screen (scripts/world/bird_hide.gd): much
	# quieter to healthy wild animals on the far side. Hurt ones aren't fooled.
	if bool(pl.get("crouching")) and creature != null and bool(creature.get("wild_healthy")):
		for h in get_tree().get_nodes_in_group("bird_hide"):
			if h.covers(pl.global_position, creature.global_position):
				n *= float(h.NOISE_MULT)
				break
	return n


func _think(delta: float) -> void:
	_timer -= delta
	# Startled out of anything calm.
	if alert >= FLEE_AT and state in [S.IDLE, S.WANDER, S.ALERT, S.REST, S.SEEK_FOOD, S.ROUTINE, S.SOCIAL]:
		_react()
	match state:
		S.IDLE, S.WANDER:
			if _sleepy():
				if not _start_huddle():
					_set_state(S.REST)
			elif _look_for_food():
				pass
			elif alert >= ALERT_AT and calm_timer <= 0.0:
				_set_state(S.ALERT)
			elif state == S.IDLE:
				_speed_now = 0.0
				if _timer <= 0.0 and not _nature_whim() and not (randf() < ROUTINE_CHANCE and _start_routine()):
					_start_wander()
			else:
				var pace := float(p.wander_speed) * (2.6 if _zoom else 1.0)
				if not _has_target or _move_to(_target, pace, delta) or _timer <= 0.0:
					_set_state(S.IDLE)
					_timer = randf_range(1.5, 4.5)
		S.REST:
			_speed_now = 0.0
			if not _sleepy():
				_set_state(S.IDLE)
		S.ROUTINE:
			_speed_now = 0.0
			if _sleepy():
				# Bedtime (or a nap) wins over foraging and bathing.
				routine = ""
				_set_state(S.IDLE)
			elif _look_for_food():
				routine = ""
			elif alert >= ALERT_AT and calm_timer <= 0.0:
				routine = ""
				_set_state(S.ALERT)
			elif _timer <= 0.0:
				routine = ""
				_set_state(S.IDLE)
				_timer = randf_range(1.5, 4.0)
		S.ALERT:
			_speed_now = 0.0
			_face(_threat - creature.global_position, delta, true)
			_curious_step(delta)
			if _look_for_food():
				pass
			elif alert < CALM_AT:
				_set_state(S.IDLE)
				_timer = randf_range(1.0, 3.0)
		S.FLEE:
			_flee_step(delta)
		S.HIDE:
			_speed_now = 0.0
			if _look_for_food():
				pass
			elif alert < CALM_AT:
				_set_state(S.IDLE)
				_timer = randf_range(1.5, 3.0)
		S.CORNERED:
			_speed_now = 0.0
			_face(_threat - creature.global_position, delta, true)
			if _timer <= 0.0:
				if pinned():
					# Caught fast: it struggles, then calms down where it is.
					if alert >= FLEE_END:
						_timer = CORNER_TIME
					else:
						_set_state(S.ALERT)
				elif alert >= FLEE_END:
					_set_state(S.FLEE)
				else:
					_set_state(S.ALERT)
		S.TIRED:
			_speed_now = 0.0
			if _timer <= 0.0:
				stamina = float(p.stamina) * 0.6
				alert = 0.5
				_set_state(S.ALERT)
		S.SEEK_FOOD:
			if _treat == null or not is_instance_valid(_treat) or _treat.get("eater") != creature:
				_treat = null
				_set_state(S.IDLE)
			elif _flat(_treat.global_position - creature.global_position).length() < 0.55:
				_set_state(S.EAT)
				_timer = EAT_TIME
				_treat.call("start_eating", EAT_TIME)
			elif _move_to(_treat.global_position, maxf(float(p.wander_speed) * 2.2, 1.6), delta) and _fails > 2:
				_set_state(S.IDLE)
		S.GREET:
			if _greet_target == null or not is_instance_valid(_greet_target) or _timer <= 0.0:
				_greet_target = null
				_set_state(S.IDLE)
			elif _flat(_greet_target.global_position - creature.global_position).length() < GREET_REACH:
				_say_hello(_greet_target)
				_set_state(S.FOLLOW)
				_timer = FOLLOW_TIME
			else:
				_move_to(_greet_target.global_position, maxf(float(p.wander_speed) * 2.4, 1.8), delta)
		S.FOLLOW:
			var home: Vector3 = creature.get("found_position")
			if _greet_target == null or not is_instance_valid(_greet_target) or _timer <= 0.0 \
					or _flat(_greet_target.global_position - home).length() > FOLLOW_LEASH:
				_greet_target = null
				_set_state(S.IDLE)
				_timer = randf_range(1.0, 3.0)
			elif _flat(_greet_target.global_position - creature.global_position).length() > 3.2:
				_move_to(_greet_target.global_position, maxf(float(p.wander_speed) * 2.0, 1.5), delta)
			else:
				_speed_now = 0.0
				_face(_greet_target.global_position - creature.global_position, delta, true)
		S.SOCIAL:
			_social_step(delta)
		S.EAT:
			_speed_now = 0.0
			if _timer <= 0.0:
				if _treat and is_instance_valid(_treat):
					_treat.queue_free()
				_treat = null
				alert = 0.0
				calm_timer = CALM_TIME
				_set_state(S.IDLE)
				_timer = 3.0


## Alarm full: run, hide, or do its trick.
func _react() -> void:
	var trick := str(p.get("trick", ""))
	_bubble_t = 1.4
	scares += 1
	routine = ""
	_flock_alarm()
	if pinned():
		# Tangled or stuck: it can't get away, it struggles on the spot.
		_set_state(S.CORNERED)
		_timer = CORNER_TIME
		_speed_now = 0.0
		return
	if trick == "blink" and _blink_t < 0.0:
		_blink_t = 0.0
		_set_state(S.FLEE)
		return
	if style() == "hide" or style() == "shell":
		_set_state(S.HIDE)
		_speed_now = 0.0
		return
	_set_state(S.FLEE)
	_has_target = false


func _sleepy() -> bool:
	if _nap_t > 0.0 and alert < ALERT_AT:
		return true
	var clock := get_node_or_null("/root/GameClock")
	return clock != null and alert < ALERT_AT and bool(creature.call("is_sleep_time", float(clock.time_of_day)))


## Starts a routine that shows one of its needs (if it has any to show).
func _start_routine() -> bool:
	var sid: String = str(creature.get("species_id"))
	var options: Array = []
	for need_id in SpeciesDB.need_ids(sid):
		var setting := str(SpeciesDB.need(sid, need_id).get("setting", ""))
		for r in ROUTINES:
			if ROUTINES[r] == setting and r not in options:
				options.append(r)
	if options.is_empty():
		return false
	routine = options.pick_random()
	_set_state(S.ROUTINE)
	_timer = randf_range(6.0, 11.0)
	return true


## The care setting this creature is showing right now ("" if none): food
## while foraging, nook while nesting, basin while bathing, lamp while
## asleep at its bedtime. Wildlife turns watching this into field notes.
func showing_need() -> String:
	if state == S.ROUTINE:
		return str(ROUTINES.get(routine, ""))
	# Only sleep at its bedtime shows the lamp need: a daytime nap (a sleepy
	# nature's whim) is just a nap (playtest round 3, B4).
	if state == S.REST and _nap_t <= 0.0:
		var clock := get_node_or_null("/root/GameClock")
		if clock == null or bool(creature.call("is_sleep_time", float(clock.time_of_day))):
			return "lamp"
	return ""


func _start_wander() -> void:
	if pinned():
		_timer = randf_range(2.0, 4.0)
		return
	var home: Vector3 = creature.get("found_position")
	var to_home := _flat(home - creature.global_position)
	var away := Vector3.ZERO
	# Runners circle back home after a scare; everyone drifts home when far out.
	if to_home.length() > float(p.home_radius) * 0.6 or (style() == "run" and to_home.length() > 4.0):
		away = -to_home.normalized()
	var pt: Variant = _pick_point(away, 2.0, 5.0, -1.0 if away != Vector3.ZERO else 0.0)
	if pt == null:
		_timer = randf_range(1.0, 3.0)
		return
	_target = pt
	_has_target = true
	_set_state(S.WANDER)
	_timer = 12.0


func _flee_step(delta: float) -> void:
	stamina -= delta
	if stamina <= 0.0:
		_set_state(S.TIRED)
		_timer = float(p.tired_time)
		alert = 0.0
		# Round 6 video review: only when someone can see it sit down.
		if _someone_sees_me():
			Events.notify("The %s is worn out and sits down, panting. Now's your chance!" % str(creature.call("species_short_name")))
		return
	if alert < FLEE_END and _dash_t <= 0.0:
		_set_state(S.IDLE)
		_timer = randf_range(0.5, 1.5)
		return
	_repath_t -= delta
	if not _has_target or _repath_t <= 0.0:
		_repath_t = 0.8
		var away := _flat(creature.global_position - _threat)
		away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
		var pt: Variant = _pick_point(away, 3.0, 5.5, 1.0)
		if pt == null:
			_fails += 1
			_has_target = false
			if _fails >= 2:
				_set_state(S.CORNERED)
				_timer = CORNER_TIME
			return
		_target = pt
		_has_target = true
	var speed := float(p.flee_speed) * (1.4 if _dash_t > 0.0 else 1.0)
	if _move_to(_target, speed, delta):
		_has_target = false


## Walks towards `to` for one frame. Returns true when there (or blocked).
func _move_to(to: Vector3, speed: float, delta: float) -> bool:
	var pos := creature.global_position
	var flat := _flat(to - pos)
	if flat.length() < 0.3:
		_speed_now = 0.0
		return true
	var dir := flat.normalized()
	_face(dir, delta, false)
	# Hoppers and fliers move in little bursts when in a hurry.
	var hopping := ((style() == "hop" or style() == "fly") and speed > float(p.wander_speed) * 1.5) \
		or (_zoom and style() != "shell" and style() != "swim")
	var mult := 1.0
	if hopping:
		_hop_t += delta
		var cycle := 0.55
		var k := fmod(_hop_t, cycle)
		if k < 0.35:
			mult = cycle / 0.35
			hop_y = sin(PI * k / 0.35) * (0.6 if style() == "fly" else 0.32)
		else:
			mult = 0.0
			hop_y = 0.0
	else:
		hop_y = 0.0
	var step := minf(speed * mult * delta, flat.length())
	if step <= 0.0:
		_speed_now = 0.0
		return false
	var next := pos + dir * step
	var g := _ground(next, pos.y)
	if not bool(g.ok) or _wall(pos, dir):
		_speed_now = 0.0
		_fails += 1
		return true
	next.y = float(g.y)
	creature.global_position = next
	_speed_now = speed * mult
	return false


## Picks somewhere to go: dist_min..dist_max metres away, preferring the
## direction `pref` (weight `pref_w`), inside the home radius (or closer to
## home than now), on ground it can stand on. Returns null when nothing fits.
func _pick_point(pref: Vector3, dist_min: float, dist_max: float, pref_w: float) -> Variant:
	var pos := creature.global_position
	var home: Vector3 = creature.get("found_position")
	var home_d := _flat(pos - home).length()
	var radius := float(p.home_radius)
	var best: Variant = null
	var best_score := -INF
	for i in 10:
		var ang := TAU * float(i) / 10.0 + randf_range(-0.25, 0.25)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var dist := randf_range(dist_min, dist_max)
		var pt := pos + dir * dist
		var hd := _flat(pt - home).length()
		if hd > radius and hd > home_d - 0.5:
			continue
		# Something to stand on halfway and at the end.
		var mid := _ground(pos + dir * dist * 0.5, pos.y)
		if not bool(mid.ok):
			continue
		var g := _ground(pt, float(mid.y))
		if not bool(g.ok) or _wall(pos, dir):
			continue
		pt.y = float(g.y)
		var score := randf() * 0.6
		if pref != Vector3.ZERO:
			score += dir.dot(pref) * 2.0 * pref_w
		if style() == "swim" and bool(g.water):
			score += 2.0
		if style() == "climb":
			score += clampf(float(g.y) - pos.y, -1.0, 2.5) * (1.2 if state == S.FLEE else 0.2)
		if score > best_score:
			best_score = score
			best = pt
	return best


## Where the ground is under `at` (any height): {ok, y, water}.
func _ground(at: Vector3, from_y: float) -> Dictionary:
	var climb := float(p.step_height)
	var space := creature.get_world_3d().direct_space_state
	var top := Vector3(at.x, from_y + climb + 0.6, at.z)
	var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (climb + 6.0))
	q.exclude = _excl
	var hit := space.intersect_ray(q)
	var swims := style() == "swim"
	if hit.is_empty():
		# Open sea (no sea floor here): only swimmers already near the surface.
		if swims and from_y < WATER_LEVEL + 1.2:
			return {"ok": true, "y": WATER_LEVEL - 0.2, "water": true}
		return {"ok": false, "y": from_y, "water": false}
	var y: float = (hit.position as Vector3).y
	var normal: Vector3 = hit.normal
	if y < WATER_LEVEL - 0.05:
		return {"ok": swims, "y": WATER_LEVEL - 0.2, "water": true}
	if normal.y < (0.3 if style() == "climb" else 0.55):
		return {"ok": false, "y": y, "water": false}
	if y - from_y > climb or y - from_y < -3.0:
		return {"ok": false, "y": y, "water": false}
	return {"ok": true, "y": y, "water": false}


## A wall or trunk right ahead (things the ground ray can't see).
func _wall(pos: Vector3, dir: Vector3) -> bool:
	if style() == "climb":
		return false
	var from := pos + Vector3.UP * 0.3
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.5)
	q.exclude = _excl
	var hit := creature.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit.normal as Vector3).y < 0.5


## Players, creatures and treats aren't ground.
func _refresh_exclusions() -> void:
	_excl.clear()
	for group in ["player", "creature", "wildlife"]:
		for n in get_tree().get_nodes_in_group(group):
			if n is CollisionObject3D:
				_excl.append((n as CollisionObject3D).get_rid())


func _face(dir: Vector3, delta: float, slow: bool) -> void:
	var flat := _flat(dir)
	if flat.length() < 0.01:
		return
	var want := atan2(-flat.x, -flat.z)
	var rate := 4.0 if slow else 10.0
	creature.global_rotation = Vector3(0.0, lerp_angle(creature.global_rotation.y, want, 1.0 - exp(-rate * delta)), 0.0)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# --- Food ------------------------------------------------------------------------

## Goes for a tossed treat in range, if its family likes food.
func _look_for_food() -> bool:
	var lure := float(p.get("lure", 0.0))
	if lure <= 0.0 or (bool(p.get("needs_lure", false)) and not lure_unlocked()):
		return false
	if state == S.ALERT and alert > 0.8 and lure < 0.9:
		return false
	var best: Node3D = null
	var best_d := LURE_RANGE * lure
	for n in get_tree().get_nodes_in_group("treat"):
		var t := n as Node3D
		if not bool(t.get("landed")) or (t.get("eater") != null and t.get("eater") != creature):
			continue
		var d := _flat(t.global_position - creature.global_position).length()
		if d < best_d and bool(_ground(t.global_position, creature.global_position.y).ok):
			best = t
			best_d = d
	if best == null:
		return false
	_release_treat()
	_treat = best
	_treat.set("eater", creature)
	_set_state(S.SEEK_FOOD)
	_fails = 0
	return true


func _release_treat() -> void:
	if _treat and is_instance_valid(_treat) and _treat.get("eater") == creature:
		_treat.set("eater", null)
		_treat.call("stop_eating")
	_treat = null


# --- Tricks ----------------------------------------------------------------------

## Legendary "blink": shrinks away, reappears somewhere else nearby.
func _blink_step(delta: float) -> void:
	_blink_t += delta
	var vis := creature.get("body_visual") as Node3D
	if _blink_t < 0.35:
		vis.scale = Vector3.ONE * maxf(0.01, 1.0 - _blink_t / 0.35)
	elif _blink_t < 0.4:
		var away := _flat(creature.global_position - _threat).normalized()
		var pt: Variant = _pick_point(away, 6.0, 10.0, 1.0)
		if pt != null:
			creature.global_position = pt
		_blink_t = 0.4
	elif _blink_t < 0.75:
		vis.scale = Vector3.ONE * minf(1.0, (_blink_t - 0.4) / 0.35)
	else:
		vis.scale = Vector3.ONE
		_blink_t = -1.0
		alert = 0.6
		_set_state(S.ALERT)


# --- Looks -----------------------------------------------------------------------

func _update_looks(delta: float) -> void:
	var want_anim := "idle"
	match state:
		S.WANDER, S.FLEE, S.SEEK_FOOD, S.GREET, S.FOLLOW, S.SOCIAL:
			want_anim = "walk" if _speed_now > 0.05 or hop_y > 0.0 else "idle"
			if state == S.SOCIAL and social_on and _speed_now <= 0.05 and social_kind == "groom" and _has_anim("eat"):
				want_anim = "eat"  # nibbling at each other's fur and feathers
			if (style() == "fly" or style() == "hop") and state == S.FLEE and _has_anim("fly"):
				want_anim = "fly"
		S.REST:
			want_anim = "sleep"
		S.RELEASE:
			want_anim = "walk" if _speed_now > 0.05 else "idle"
			if release_t >= ReleaseMoment.WINGS_AT and _has_anim("fly"):
				want_anim = "fly"  # wings out, a happy flap on the spot
		S.HIDE:
			want_anim = "sleep"
		S.ROUTINE:
			match routine:
				"forage":
					want_anim = "eat" if _has_anim("eat") else "idle"
				"nest":
					want_anim = "hide" if _has_anim("hide") else "sleep"
				"bathe":
					want_anim = "swim" if _has_anim("swim") else "idle"
	# Art-pass clips when the model has them (falls back to the above).
	if state == S.HIDE and _has_anim("hide"):
		want_anim = "hide"
	elif state == S.EAT and _has_anim("eat"):
		want_anim = "eat"
	elif want_anim == "walk" and hop_y > 0.0 and _has_anim("hop"):
		want_anim = "hop"
	elif want_anim == "walk" and style() == "swim" and creature.global_position.y < 0.2 and _has_anim("swim"):
		want_anim = "swim"
	anim_name = want_anim
	# The walk cycle matches about 0.9 m/s; faster feet when it hurries.
	anim_speed = clampf(_speed_now / 0.9, 0.7, 3.0) if want_anim == "walk" else 1.0
	var hide_want := 1.0 if state == S.HIDE else (0.5 if state == S.ROUTINE and routine == "nest" else 0.0)
	hide_amount = move_toward(hide_amount, hide_want, delta * 4.0)
	var lift_want := 1.6 if str(p.get("trick", "")) == "glide" and not pinned() and state in [S.ALERT, S.FLEE, S.CORNERED] else 0.0
	lift_y = move_toward(lift_y, lift_want, delta * 1.5)
	if state not in [S.FLEE, S.WANDER, S.SEEK_FOOD, S.SOCIAL]:
		hop_y = 0.0


func _has_anim(n: String) -> bool:
	var a: Variant = creature.get("anim")
	return a != null and (a as AnimationPlayer).has_animation(n)


# --- The "?" / "!" bubble (every machine) ------------------------------------------

func _make_bubble() -> void:
	_bubble = Label3D.new()
	_bubble.name = "NoticeBubble"
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 64
	_bubble.outline_size = 14
	_bubble.pixel_size = 0.005
	_bubble_y = {"small": 1.25, "medium": 1.5, "large": 2.1, "huge": 3.0}.get(str(creature.call("size")), 1.3)
	_bubble.position = Vector3(0, _bubble_y, 0)
	_bubble.visibility_range_end = 30.0
	_bubble.visible = false
	creature.add_child.call_deferred(_bubble)


func _process(delta: float) -> void:
	if not is_active():
		return
	if not multiplayer.is_server():
		_puppet_step(delta)
		if state == S.RELEASE:
			release_t += delta  # between the host's updates
	_bubble_t = maxf(0.0, _bubble_t - delta)
	var text := ""
	var col := Color(1.0, 0.85, 0.3)
	match state:
		S.ALERT:
			text = "?"
		S.FLEE, S.CORNERED:
			if _bubble_t > 0.0 or state == S.CORNERED:
				text = "!"
				col = Color(1.0, 0.45, 0.3)
		S.HIDE:
			text = "!" if _bubble_t > 0.0 else ""
		S.TIRED:
			text = "~"
			col = Color(0.8, 0.9, 1.0)
		# UI overhaul: sleeping, eating and daily routines show through the
		# animal's animation and sounds, not words over its head.
	if _bubble.is_inside_tree():
		_bubble.visible = text != ""
		_bubble.text = text
		_bubble.modulate = col
		_bubble.position.y = _bubble_y + lift_y
	if state != _last_state:
		_last_state = state
		if state == S.FLEE or state == S.HIDE:
			InteractFX.pop(_bubble, 0.25, 0.25)
			var audio := get_node_or_null("/root/Audio")
			if audio:
				audio.play_startle(str(creature.get("species_id")), creature.global_position)
		elif state == S.EAT:
			var audio := get_node_or_null("/root/Audio")
			if audio:
				audio.play_sfx("munch", creature.global_position, -2.0)
		elif state == S.FOLLOW:
			_hello_fx()
		elif state == S.RELEASE:
			ReleaseMoment.attach(creature)
	if social_on and _last_social != social_kind:
		_on_social_started()
	_last_social = social_kind if social_on else ""


# --- Friends: released animals that remember the crew -------------------------------

## True for an animal the crew set free (see Keepsakes.friends).
func is_friend() -> bool:
	return creature != null and creature.has_meta("friend_id")


## Host: looks for a player to greet (one we haven't greeted this visit).
func _friend_step(_delta: float) -> void:
	if state not in [S.IDLE, S.WANDER, S.ROUTINE]:
		return
	var best: Node3D = null
	var best_d := GREET_RANGE
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		if _greeted.has(pl.get_multiplayer_authority()):
			continue
		var d := _flat(pl.global_position - creature.global_position).length()
		if d < best_d and absf(pl.global_position.y - creature.global_position.y) < 6.0:
			best = pl
			best_d = d
	if best:
		routine = ""
		_greet_target = best
		_set_state(S.GREET)
		_timer = GREET_GIVE_UP


## Host: the hello itself: remembered, and the player gets a personal note.
func _say_hello(pl: Node3D) -> void:
	var peer := pl.get_multiplayer_authority()
	_greeted[peer] = true
	var keepsakes := get_node_or_null("/root/Keepsakes")
	if keepsakes and keepsakes.has_method("on_greeted"):
		keepsakes.on_greeted(creature, pl)


## Every machine: a hop, a few hearts and a happy call.
func _hello_fx() -> void:
	var vis := creature.get("body_visual") as Node3D
	if vis:
		InteractFX.hop(vis, 0.35, 0.45)
	var mood: Node = creature.get("care_mood")
	for i in 3:
		if mood and mood.has_method("_float_heart"):
			mood.call("_float_heart", i)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_creature_call"):
		audio.play_creature_call(str(creature.get("species_id")), creature.global_position)
		audio.play_sfx("heart_chime", creature.global_position)


## A new visit (the animal was spawned again): everyone can be greeted again.
func forget_greetings() -> void:
	_greeted.clear()


## For tests and the release moment: count this player as already greeted.
func mark_greeted(pl: Node3D) -> void:
	_greeted[pl.get_multiplayer_authority()] = true


# --- The release moment (host; looks in release_moment.gd) ----------------------------

## Host: a patient was just set free here as this wild animal. It climbs out
## of the basket set down at its feet, steps out along `out_dir` (a yaw),
## looks back at `by`, and then gets on with its wild life.
func start_release(by: Node3D, out_dir: float) -> void:
	release_t = 0.0
	release_peer = by.get_multiplayer_authority() if by else 1
	release_spot = creature.global_position
	release_dir = out_dir
	_release_check_t = 1.0
	alert = 0.0
	_has_target = false
	_speed_now = 0.0
	creature.global_rotation = Vector3(0.0, out_dir, 0.0)
	_set_state(S.RELEASE)


## Host: ends the moment now (the releaser pressed E or jump; everyone left).
func skip_release() -> void:
	if state == S.RELEASE:
		release_t = maxf(release_t, ReleaseMoment.DONE_AT)


func _release_step(delta: float) -> void:
	release_t += delta
	alert = 0.0
	_speed_now = 0.0
	# Everyone walked off: no one to say goodbye to.
	_release_check_t -= delta
	if _release_check_t <= 0.0:
		_release_check_t = 0.5
		if _nearest_player_distance() > ReleaseMoment.SKIP_RANGE:
			skip_release()
	var out := Vector3(-sin(release_dir), 0.0, -cos(release_dir))
	if release_t >= ReleaseMoment.DONE_AT:
		_set_state(S.IDLE)
		_timer = randf_range(0.3, 1.0)
		calm_timer = maxf(calm_timer, 6.0)
		return
	if release_t < ReleaseMoment.OUT_AT:
		_face(out, delta, true)
	elif release_t < ReleaseMoment.OUT_END:
		# Careful little steps: a pause halfway to sniff the air.
		var k := (release_t - ReleaseMoment.OUT_AT) / (ReleaseMoment.OUT_END - ReleaseMoment.OUT_AT)
		if absf(k - 0.5) > 0.08:
			_move_to(release_spot + out * ReleaseMoment.OUT_DIST, ReleaseMoment.OUT_SPEED, delta)
	elif release_t < ReleaseMoment.WINGS_AT:
		# Looks back at whoever let it go (or the nearest player).
		var who: Node3D = null
		var net := get_node_or_null("/root/Net")
		if net and net.has_method("player_for_peer"):
			who = net.player_for_peer(release_peer)
		if who == null:
			who = _nearest_player()
		if who and release_t >= ReleaseMoment.LOOK_AT:
			_face(who.global_position - creature.global_position, delta, true)


func _nearest_player() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("player"):
		var d := _flat((n as Node3D).global_position - creature.global_position).length()
		if d < best_d:
			best = n as Node3D
			best_d = d
	return best


# --- Natures: little quirks in the wild ---------------------------------------------

## When it would set off wandering, its nature may have other ideas: a sleepy
## one has a nap, a playful one does zoomies. Returns true if it did one.
func _nature_whim() -> bool:
	match nature():
		"sleepy":
			if randf() < 0.22:
				_nap_t = randf_range(8.0, 14.0)
				_set_state(S.REST)
				return true
		"playful":
			if randf() < 0.3:
				_start_wander()
				if state == S.WANDER:
					_zoom = true
				return true
	return false


## A curious one that has noticed a quiet player (standing or crouching)
## comes over for a closer look instead of just staring.
func _curious_step(delta: float) -> void:
	if nature() != "brave" or alert > 0.8:
		return
	var best: Node3D = null
	var best_d := 10.0
	for n in get_tree().get_nodes_in_group("player"):
		var pl := n as Node3D
		var d := _flat(pl.global_position - creature.global_position).length()
		if d < best_d and noise_of(pl) < 0.45:
			best = pl
			best_d = d
	if best and best_d > 2.8:
		_move_to(best.global_position, float(p.wander_speed) * 0.6, delta)


# --- Wild groups (host) ----------------------------------------------------------------

## True when it is calm and free to do something with a group mate.
func can_socialize() -> bool:
	if not is_active() or not creature.is_in_group("wildlife") or _social_cd > 0.0:
		return false
	# Not during a routine: that's what players watch for field notes.
	if state not in [S.IDLE, S.WANDER] or alert >= CALM_AT or _sleepy() or _greet_target != null:
		return false
	return family() != "legendary"


## Host: starts a group activity with `partner` (Wildlife pairs them up; the
## partner gets the same call with the other role). `seconds` once they meet.
func start_social(kind: String, partner: Node3D, role: int, seconds: float, loses: bool = false) -> void:
	social_kind = kind
	social_on = false
	_partner = partner
	_social_role = role
	_social_t = seconds
	_social_len = seconds
	_loses = loses
	routine = ""
	_has_target = false
	_set_state(S.SOCIAL)
	social_kind = kind  # _set_state cleared the last one
	_partner = partner
	_timer = SOCIAL_MEET_TIME


## The other animal of the activity, while both are still at it.
func partner() -> Node3D:
	if _partner == null or not is_instance_valid(_partner) or not _partner.is_inside_tree():
		return null
	var b: Node = _partner.get("brain")
	if social_kind == "huddle":
		return _partner if b and int(b.get("state")) == S.REST else null
	if b == null or int(b.get("state")) != S.SOCIAL or b.get("_partner") != creature:
		return null
	return _partner


func _social_gap(kind: String = "") -> float:
	var extra: float = {"small": 0.0, "medium": 0.35, "large": 0.9, "huge": 1.6}.get(str(creature.call("size")), 0.0)
	match kind if kind != "" else social_kind:
		"huddle":
			return 0.55 + extra
		"play":
			return 1.4 + extra
	return 0.75 + extra


func _social_step(delta: float) -> void:
	var mate := partner()
	if mate == null:
		if social_kind == "huddle":
			_huddled = true
			_set_state(S.REST)
		else:
			_end_social()
		return
	var to := _flat(mate.global_position - creature.global_position)
	var d := to.length()
	if not social_on:
		if _timer <= 0.0:
			_end_social()
			return
		if d <= _social_gap() + 0.2:
			if social_kind == "huddle":
				_huddled = true
				_face(to, 1.0, false)
				_set_state(S.REST)
				return
			_meet(mate)
		elif _social_role == 1 or social_kind == "huddle":
			_move_to(mate.global_position, float(p.wander_speed) * 1.4, delta)
		else:
			_speed_now = 0.0
			_face(to, delta, true)
		return
	_social_t -= delta
	match social_kind:
		"groom":
			_speed_now = 0.0
			_face(to, delta, true)
		"squabble":
			_speed_now = 0.0
			_face(to, delta, false)
			# Puffed up, taking turns to hop at each other.
			var k := fmod(_social_len - _social_t + (0.6 if _social_role == 1 else 0.0), 1.2)
			hop_y = sin(PI * k / 0.45) * 0.16 if k < 0.45 else 0.0
		"play":
			# Round and round a little circle, one chasing the other.
			var ang := (_social_len - _social_t) * 1.7 + (PI * 0.8 if _social_role == 1 else 0.0)
			var spot := _social_centre + Vector3(sin(ang), 0.0, cos(ang)) * _social_gap()
			_zoom = true
			if _move_to(spot, maxf(float(p.wander_speed) * 2.4, 1.5), delta):
				_speed_now = 0.0
	if _social_t <= 0.0:
		_finish_social(mate)


## Both have arrived: the activity starts for both (host).
func _meet(mate: Node3D) -> void:
	var centre := (creature.global_position + mate.global_position) * 0.5
	for b in [self, mate.get("brain")]:
		b.set("social_on", true)
		b.set("_social_centre", centre)


func _finish_social(mate: Node3D) -> void:
	var kind := social_kind
	var loser := _loses
	_end_social()
	if kind == "squabble" and loser and mate:
		# Gives way and scurries off a few steps (not scared of players).
		_threat = mate.global_position
		alert = FLEE_END + 0.15
		_dash_t = 0.5
		_set_state(S.FLEE)


## Ends the activity for this animal and its partner (host).
func _end_social() -> void:
	var mate := _partner
	_set_state(S.IDLE)
	_timer = randf_range(1.0, 3.0)
	if mate and is_instance_valid(mate):
		var b: Node = mate.get("brain")
		if b and b.get("_partner") == creature and int(b.get("state")) == S.SOCIAL:
			b.call("_end_social")


## Leaving state SOCIAL for any reason (scared, food, the end).
func _leave_social() -> void:
	social_kind = ""
	social_on = false
	_partner = null
	_zoom = false
	hop_y = 0.0
	_social_cd = randf_range(SOCIAL_REST.x, SOCIAL_REST.y)


## Bedtime: walk over to a group mate that is already asleep and curl up
## beside it. Returns true when it set off (false: it just sleeps here).
func _start_huddle() -> bool:
	if _huddled or not creature.is_in_group("wildlife") or not CreatureNatures.huddles(family()):
		return false
	_huddled = true
	var sid := str(creature.get("species_id"))
	var best: Node3D = null
	var best_d := HUDDLE_RANGE
	for n in get_tree().get_nodes_in_group("wildlife"):
		var other := n as Node3D
		if other == creature or str(other.get("species_id")) != sid:
			continue
		var b: Node = other.get("brain")
		if b == null or int(b.get("state")) != S.REST:
			continue
		var d := _flat(other.global_position - creature.global_position).length()
		if d < best_d:
			best = other
			best_d = d
	if best == null or best_d < _social_gap("huddle") + 0.3:
		return false
	start_social("huddle", best, 1, 0.0)
	return true


## Fright spreads through a flock: group mates of its kind nearby take off too
## (healthy ones flee, hurt ones just look up).
func _flock_alarm() -> void:
	if not CreatureNatures.flocks(family()) or is_friend():
		return
	# Bumping into a crouching player startles just the one: sneaking pays.
	if _heard_noise < SNEAK_NOISE:
		return
	var sid := str(creature.get("species_id"))
	for group in ["wildlife", "creature"]:
		for n in get_tree().get_nodes_in_group(group):
			var other := n as Node3D
			if other == creature or str(other.get("species_id")) != sid:
				continue
			if _flat(other.global_position - creature.global_position).length() > FLOCK_RANGE:
				continue
			var b: Node = other.get("brain")
			if b and b.has_method("flock_startle"):
				b.call("flock_startle", _threat, group == "wildlife")


## A group mate took fright (host).
func flock_startle(from: Vector3, flee: bool) -> void:
	if not is_active() or is_friend() or state not in [S.IDLE, S.WANDER, S.ALERT, S.ROUTINE, S.SOCIAL, S.REST]:
		return
	_threat = from
	_heard_noise = 1.0  # passes it on
	# A little over the line, so this frame's calming doesn't undo it.
	alert = maxf(alert, FLEE_AT + 0.2 if flee else 0.6)


## Every machine: a call when a group activity starts (the squabble's a squawk).
func _on_social_started() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null:
		return
	var sid := str(creature.get("species_id"))
	if social_kind == "squabble":
		if audio.has_method("play_startle"):
			audio.play_startle(sid, creature.global_position)
	elif _social_role == 0 or not multiplayer.is_server():
		if audio.has_method("play_creature_call"):
			audio.play_creature_call(sid, creature.global_position)


## Every machine: how the body leans and puffs during a group activity,
## from the synced `social_kind` (offsets for creature._update_loose_look).
## Returns [rotation, scale].
func social_pose(t: float) -> Array:
	if state != S.SOCIAL or not social_on:
		return [Vector3.ZERO, Vector3.ONE]
	match social_kind:
		"groom":
			# Nuzzling: slow nods towards the other one.
			return [Vector3(0.16 + sin(t * 4.0) * 0.12, 0.0, sin(t * 2.0) * 0.06), Vector3.ONE]
		"squabble":
			# Puffed up big, rocking from foot to foot.
			return [Vector3(-0.08, 0.0, sin(t * 11.0) * 0.1), Vector3(1.14, 1.1, 1.14)]
		"play":
			return [Vector3(0.0, 0.0, sin(t * 6.0) * 0.14), Vector3.ONE]
	return [Vector3.ZERO, Vector3.ONE]


# --- Co-op: clients follow the host ---------------------------------------------

## Host: what clients need to show this creature moving (see Net).
func net_state() -> Array:
	var pos := creature.global_position
	return [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01),
		snappedf(creature.global_rotation.y, 0.01), state, anim_name, snappedf(anim_speed, 0.05),
		snappedf(hop_y, 0.01), snappedf(lift_y, 0.01), snappedf(hide_amount, 0.05), routine,
		social_kind if social_on else "",
		[snappedf(release_t, 0.05), release_peer, snappedf(release_spot.x, 0.01), snappedf(release_spot.y, 0.01),
			snappedf(release_spot.z, 0.01), snappedf(release_dir, 0.01)] if state == S.RELEASE else []]


## Client: the host's latest word on this creature.
func net_motion(d: Array) -> void:
	_net_pos = Vector3(float(d[0]), float(d[1]), float(d[2]))
	_net_yaw = float(d[3])
	var s := int(d[4])
	if s != state and (s == S.FLEE or s == S.HIDE or s == S.CORNERED):
		_bubble_t = 1.4
	state = s
	anim_name = str(d[5])
	anim_speed = float(d[6])
	hop_y = float(d[7])
	lift_y = float(d[8])
	hide_amount = float(d[9])
	routine = str(d[10]) if d.size() > 10 else ""
	social_kind = str(d[11]) if d.size() > 11 else ""
	social_on = social_kind != ""
	var rel: Array = d[12] if d.size() > 12 and d[12] is Array else []
	if rel.size() >= 6:
		# Keep the local count running smoothly; jump only when far off.
		if absf(release_t - float(rel[0])) > 0.4 or s != _last_state:
			release_t = float(rel[0])
		release_peer = int(rel[1])
		release_spot = Vector3(float(rel[2]), float(rel[3]), float(rel[4]))
		release_dir = float(rel[5])
	if not _net_has or creature.global_position.distance_to(_net_pos) > 4.0:
		creature.global_position = _net_pos
	_net_has = true


func _puppet_step(delta: float) -> void:
	if not _net_has:
		return
	var k := 1.0 - exp(-12.0 * delta)
	creature.global_position = creature.global_position.lerp(_net_pos, k)
	creature.global_rotation = Vector3(0.0, lerp_angle(creature.global_rotation.y, _net_yaw, k), 0.0)


## Within TIRED_NOTE_RANGE of a player who faces it (within TIRED_NOTE_CONE).
const TIRED_NOTE_RANGE := 30.0
const TIRED_NOTE_CONE := 70.0


func _someone_sees_me() -> bool:
	if creature == null or not creature.is_inside_tree():
		return false
	for pl in creature.get_tree().get_nodes_in_group("player"):
		var player := pl as Node3D
		if player == null:
			continue
		var to := creature.global_position - player.global_position
		to.y = 0.0
		if to.length() > TIRED_NOTE_RANGE:
			continue
		if to.length() < 3.0 or not player.has_method("look_dir"):
			return true
		if rad_to_deg((player.call("look_dir") as Vector3).angle_to(to.normalized())) <= TIRED_NOTE_CONE:
			return true
	return false
