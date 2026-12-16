class_name Creature
extends Carryable
## A rescued creature (in its carry basket).
##
## Life of a rescue: wild -> in care (in an enclosure) -> ready -> released.
## Care is checked once per in-game day, at midnight, for the day that ended.

enum State { WILD, IN_CARE, READY }

## Recovery points per day: a base amount if fed (less if the food was
## wrong), plus a bonus per other need met, plus a little for a swept pen.
const CLEAN_RECOVERY := 4.0
## A mid-recovery check at the treatment table is due from this recovery on.
const MID_TREATMENT_AT := 30.0
const BASE_RECOVERY := 15.0
## Nights to heal with every need met (more for species with long care).
## Gemini round 6: was 1, so the mid-recovery check-up never came up.
const NIGHTS_TO_HEAL := 2.0
## A day fed fresh food gathered on the islands heals this much faster
## (ForageDB; a guess until a playtest confirms it).
const FRESH_BONUS := 0.2
const NIGHTS_LONG_CARE := 3.0
const WRONG_FOOD_RECOVERY := 5.0
const RECOVERY_PER_NEED := 12.0
## Days in a row without food before the creature passes away.
const DAYS_WITHOUT_FOOD_LIMIT := 2
## ...while the crew has never released an animal (the first rescue), one
## more day of grace (Gemini round 6; guess).
const FIRST_RESCUE_FOOD_LIMIT := 3
## How close to where it was found the creature must be to release it:
## anywhere on its home island will do.
## Releasing works within this distance of where it was found, or anywhere on
## the same island (nearest anchor, within RELEASE_ISLAND_REACH of its centre).
const RELEASE_RADIUS := 150.0
const RELEASE_ISLAND_REACH := 200.0
## An island's centre sits this far inland from its anchor (as Wildlife uses).
const ISLAND_CENTRE_OFFSET := Vector3(0, 0, 80)
## Hours a species sleeps, by its bedtime (the lamp value of its "bedtime"
## need). Each pair is [from, to) in hours; a pair may wrap past midnight.
const SLEEP_HOURS := {
	"dusk": [[20.0, 6.0]],
	"day": [[7.0, 18.0]],
	"shade_at_noon": [[11.0, 16.0], [0.0, 4.0]],
	"early_nights": [[16.0, 8.0]],
	"late_dark": [[9.0, 17.0]],
	"early_dawn": [[16.0, 4.0]],
}

@export var species_id: String = "puffin"
## A healthy wild animal (part of an island's population, see wildlife.gd):
## it lives its routine, can be watched and discovered, but is not a patient.
## Set before adding it to the tree. Healthy ones are in group "wildlife",
## not "creature", so care, goals and saving never see them.
var wild_healthy: bool = false


## Wriggling while carried: per second it calms down by this much.
const WRIGGLE_DECAY := 0.03
## At or above this a carried creature can slip out (sprint-jumping, jumping).
const WRIGGLE_SLIP := 0.4

var state: State = State.WILD
var registered: bool = false
var recovery: float = 0.0
var fed_today: bool = false
## When today's meal went into the bowl (game hours since day 1 began, see
## care_mood.gd clock_hours()); -1 = not today. The bowl empties bite by bite
## from it on every machine. Host sets it; saved and synced.
var fed_at: float = -1.0
var ate_right_food: bool = false
## Today's right meal was fresh food gathered on an island (ForageDB): it
## heals FRESH_BONUS faster tonight. Saved; reset each morning.
var fresh_meal: bool = false
var days_unfed: int = 0
## Nights in a row it healed only partly with needs still unknown (round 10:
## a kittiwake sat at 6% a night for five days and nobody said why).
var slow_nights: int = 0
## After this many slow nights Wren finds a note on one unknown need (a guess).
const SLOW_NIGHTS_HINT := 3
var enclosure: Node3D = null
var found_position: Vector3
## Loose-creature behaviour (wild and on the ground), see creature_brain.gd.
var brain: CreatureBrain = null
## 0..1 how much it squirms while carried (host decides; synced).
var wriggle: float = 0.0
var _carrier_rising: bool = false
var _loose_look: bool = false
var _anim_rate: float = 1.0
## Treatment table (see treatment_table.gd): how many treatments it has had
## (0 = intake due, 1 = mid-recovery check due, 2 = done) and the recovery
## bonus they earned (0.0 to 0.25, i.e. up to +25%).
var treatments: int = 0
var treat_bonus: float = 0.0
## True while it lies on a treatment table during a mini-game (can't be picked up).
var in_treatment: bool = false
## The pen it lived in before being picked up (see Enclosure.held_for_other).
var pen_home: Node = null
## Behaviour aboard that shows what it needs (care_mood.gd), on every machine.
var care_mood: Node = null
## Injury case (InjuryDB id, e.g. "tangled"): decides the first aid in the
## field and the treatment table game. Picked by the host once it is placed
## (deterministic: species, day and where it was found); saved and synced.
var injury: String = "":
	set(v):
		injury = v
		_injury_changed()
## True once the first aid in the field is done (then it can be carried).
var aided: bool = false:
	set(v):
		aided = v
		_injury_changed()
## How well the first aid went (0..1): calmer at the table, less wriggly.
var aid_score: float = 0.0
## True while someone is doing the first aid (it holds still; brain paused).
var in_aid: bool = false
## First aid in the field and the injury's look (field_aid.gd). Null for healthy wildlife.
var field_aid: Node = null
## Its personality (CreatureNatures: shy, greedy, playful, sleepy, grumpy,
## brave; "" for legendaries). Rolled by the host when it first appears;
## saved and synced. Shown only by how it behaves.
var nature: String = "":
	set(v):
		nature = v
		if brain:
			brain.refresh_params()
## Nature wishes in care, for today (host; synced, saved; reset each morning):
## a greedy one got its tossed treat, a playful one's seconds of company.
var treat_today: bool = false
var company: float = 0.0
var _care_tick_t: float = 0.0

@onready var mood_label: Label3D = $MoodLabel
@onready var body_visual: Node3D = $Animal
@onready var _rest_y: float = $Animal.position.y
## Where the model sits in its basket/crate (the Animal node's scene position).
@onready var _rest_pos: Vector3 = $Animal.position
## The model's animations (idle, walk, sleep, maybe fly), if it has any.
var anim: AnimationPlayer = null


func _ready() -> void:
	super._ready()
	if wild_healthy:
		add_to_group("wildlife")
		remove_from_group("interactable")
	else:
		add_to_group("creature")
	found_position = global_position
	if nature == "" and multiplayer.is_server():
		nature = CreatureNatures.pick(species_id)
	display_name = species_short_name() if wild_healthy else "injured " + species_short_name()
	GameClock.day_started.connect(_on_day_started)
	_add_carry_gear()
	brain = CreatureBrain.new()
	brain.name = "Brain"
	add_child(brain)
	care_mood = load("res://scripts/care/care_mood.gd").new()
	care_mood.name = "CareMood"
	add_child(care_mood)
	if not wild_healthy:
		field_aid = load("res://scripts/care/field_aid.gd").new()
		field_aid.name = "FieldAid"
		add_child(field_aid)
		_injury_changed()
		# After whoever placed it has set found_position (same frame).
		_pick_injury.call_deferred()
	anim = body_visual.find_child("AnimationPlayer", true, false)
	if anim:
		for a in anim.get_animation_list():
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_anim_rate = randf_range(0.9, 1.1)  # so two of a kind don't move in sync
		anim.speed_scale = _anim_rate


func species_short_name() -> String:
	return SpeciesDB.get_species(species_id).get("name", species_id).split(" ")[-1].to_lower()


## "small", "medium", "large" or "huge" (from the catalogue; default small).
func size() -> String:
	return SpeciesDB.get_species(species_id).get("size", "small")


## Which tool is still missing to carry this creature ("" if none).
func missing_tool() -> String:
	if Progress.can_carry(size()):
		return ""
	return UpgradesDB.CARRY_TOOL[size()]


func can_interact(player: Node3D) -> bool:
	if has_meta("on_deck_walk"):
		return false  # only PenGrab, at the visible animal
	if in_aid:
		return field_aid != null and field_aid.can_help(player)
	return not in_treatment and super.can_interact(player)


# --- Injury case -------------------------------------------------------------

## Host: gives a new patient its case (kept if a save or the host set one).
func _pick_injury() -> void:
	if injury != "" or wild_healthy or not is_inside_tree() or not multiplayer.is_server():
		return
	var clock := get_node_or_null("/root/GameClock")
	var day: int = int(clock.day) if clock else 1
	var spot := Vector3i(found_position.round())
	var first := false
	var archive := get_node_or_null("/root/Archive")
	if archive and state == State.WILD and not registered:
		first = int(archive.data.get(species_id, {}).get("rescues", 0)) == 0 and not archive.is_registered(species_id)
	injury = InjuryDB.pick(species_id, hash("%s:%d:%s" % [species_id, day, spot]), first)
	# Patients already in care (old saves) had their first aid long ago.
	if state != State.WILD or carrier != null:
		aided = true


## The case changed (or its first aid was done): brain numbers follow.
func _injury_changed() -> void:
	if brain and brain.has_method("apply_injury"):
		brain.apply_injury(InjuryDB.brain_mods(injury, aided))


## True if E would start the first aid instead of picking it up.
func needs_first_aid() -> bool:
	return field_aid != null and field_aid.needed()


## Short words for the case ("tangled in fishing line"), "" if none.
func injury_words() -> String:
	return str(InjuryDB.get_case(injury).get("goal", ""))


## Which treatment is due at the table: "intake", "mid" or "" (none).
func treatment_due() -> String:
	if state == State.READY:
		return ""
	if treatments == 0:
		return "intake"
	if treatments == 1 and state == State.IN_CARE and recovery >= MID_TREATMENT_AT:
		return "mid"
	return ""


## Host: a treatment mini-game finished with `score` (0..1). Never fails:
## even a clumsy try counts, it just earns a smaller bonus.
func apply_treatment(score: float) -> void:
	score = clampf(score, 0.0, 1.0)
	treatments = mini(2, treatments + 1)
	# The bonus is the average of the treatments so far, up to +25%.
	var earned := 0.25 * score
	treat_bonus = earned if treatments == 1 else (treat_bonus + earned) * 0.5


## Metres inside which E finds this animal whichever way the player faces
## (the player's focus normally wants it roughly in front; round 8, B3).
func focus_close_range() -> float:
	if is_loose() and brain.awaiting_pickup():
		return 1.9
	return 0.8


func get_prompt() -> String:
	if is_loose() and brain.held:
		return "Caught fast in old wreckage: free it first"
	var tool := missing_tool()
	if tool != "" and carrier == null:
		return "This %s is too big for a basket. Needs the %s (Nell's workbench)." % [species_short_name(), UpgradesDB.upgrade(tool).name.to_lower()]
	if in_aid and field_aid:
		var net := get_node_or_null("/root/Net")
		return field_aid.busy_prompt(net.local_player() if net else null)
	if is_loose():
		if brain.p.get("needs_lure", false) and not brain.lure_unlocked():
			return "E: Approach the %s (it won't let you near)" % species_short_name()
		if not brain.can_be_caught():
			return "E: Try to grab the %s" % species_short_name()
		if needs_first_aid():
			return field_aid.prompt()
		if brain.awaiting_pickup():
			return "E: Pick up the " + species_short_name()
		return "E: Scoop up the " + species_short_name()
	_refresh_display_name()
	return super.get_prompt()


## Gemini round 6: a healed animal no longer reads "injured X".
func _refresh_display_name() -> void:
	if wild_healthy:
		display_name = species_short_name()
	elif state == State.READY:
		display_name = "healed " + species_short_name()
	elif state == State.IN_CARE or recovery > 0.0:
		display_name = species_short_name()
	else:
		display_name = "injured " + species_short_name()


func interact(player: Node3D) -> void:
	if in_aid:
		if field_aid:
			field_aid.toggle_helper(player)
		return
	if is_loose() and brain.held:
		Events.notify("It's caught fast in old wreckage. Calm it down, then free it.")
		return
	var tool := missing_tool()
	if tool != "":
		Events.notify("You can't carry the %s yet. Build the %s at Nell's workbench." % [species_short_name(), UpgradesDB.upgrade(tool).name.to_lower()])
		return
	if is_loose() and not brain.can_be_caught(player):
		# A grab at a wary creature: it gets away, and you get a funny moment.
		var text: String = brain.p.get("dodge", "")
		brain.on_grab_failed(player)
		if text != "":
			Events.notify(CreatureFamilies.keys(text % species_short_name()))
		InteractFX.float_text(self, "slips away!")
		return
	if needs_first_aid():
		# The hands-on moment for its injury comes first (field_aid.gd).
		field_aid.start(player)
		return
	var pinch: bool = is_loose() and brain.p.get("catch_anyway", false) and brain.alert >= brain.ALERT_AT
	super.interact(player)
	if pinch and carrier == player:
		Events.notify("You scoop up the %s. It pinches your thumb. Ow! Fair enough." % species_short_name())
		var ach := get_node_or_null("/root/Achievements")
		if ach:
			ach.award("fair_enough", player)
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.play_sfx("pinch_ow", global_position)


## True while it runs around free (wild, on the ground, not aboard).
func is_loose() -> bool:
	return brain != null and brain.is_active()


## Bigger creatures travel in a crate or on a cart instead of a basket.
func _add_carry_gear() -> void:
	var kind := size()
	if kind == "small" or not has_node("Basket"):
		return
	$Basket.visible = false
	var gear := Node3D.new()
	gear.name = "CarryGear"
	add_child(gear)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.43, 0.24)
	if kind == "medium":
		# An open crate: a floor and four low slatted walls.
		for part in [[Vector3(0, 0.05, 0), Vector3(0.8, 0.1, 0.8)], [Vector3(0, 0.2, 0.38), Vector3(0.8, 0.3, 0.05)],
				[Vector3(0, 0.2, -0.38), Vector3(0.8, 0.3, 0.05)], [Vector3(0.38, 0.2, 0), Vector3(0.05, 0.3, 0.8)],
				[Vector3(-0.38, 0.2, 0), Vector3(0.05, 0.3, 0.8)]]:
			_gear_box(gear, part[0], part[1], wood)
	elif kind == "large":
		# A low cart with four wheels.
		_gear_box(gear, Vector3(0, 0.2, 0), Vector3(0.9, 0.08, 1.2), wood)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.2, 0.18, 0.16)
		for x in [-0.48, 0.48]:
			for z in [-0.45, 0.45]:
				var wheel := MeshInstance3D.new()
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.16
				mesh.bottom_radius = 0.16
				mesh.height = 0.06
				wheel.mesh = mesh
				wheel.material_override = dark
				wheel.position = Vector3(x, 0.16, z)
				wheel.rotation.z = PI / 2
				gear.add_child(wheel)
	# Huge creatures follow on a halter: no container at all.


func _gear_box(parent: Node3D, at: Vector3, box_size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)


## With binoculars, a marker floats high above injured creatures in the wild.
func _update_beacon() -> void:
	var want := state == State.WILD and not registered and carrier == null and Progress.is_built("binoculars")
	var beacon := get_node_or_null("Beacon") as Label3D
	if want and beacon == null:
		beacon = Label3D.new()
		beacon.name = "Beacon"
		# Round 10 (B4): a red cross, not "!" (that is a startled animal).
		beacon.text = "+"
		beacon.font_size = 120
		beacon.outline_size = 22
		beacon.outline_modulate = Color(1, 1, 1)
		beacon.modulate = Color(0.85, 0.15, 0.15)
		beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		beacon.no_depth_test = true
		beacon.fixed_size = true
		beacon.pixel_size = 0.0008
		beacon.visibility_range_end = 120.0
		beacon.position = Vector3(0, 4.0, 0)
		add_child(beacon)
	if beacon:
		beacon.visible = want
		beacon.position.y = 4.0 + sin(Time.get_ticks_msec() / 300.0) * 0.3


func _process(delta: float) -> void:
	_update_beacon()
	mood_label.visible = carrier == null and not wild_healthy
	mood_label.visibility_range_end = 9.0 if is_loose() else 18.0
	mood_label.text = _mood_text()
	_play(_wanted_animation())
	_update_loose_look(delta)
	if state == State.READY:
		# Flap: a little hop and wiggle.
		var t := Time.get_ticks_msec() / 1000.0
		body_visual.position.y = _rest_y + absf(sin(t * 6.0)) * 0.08
		body_visual.rotation.z = sin(t * 12.0) * 0.15


# --- Looks ------------------------------------------------------------------

func _wanted_animation() -> String:
	if is_loose():
		return brain.anim_name
	if care_mood and str(care_mood.get("anim_name")) != "":
		return str(care_mood.get("anim_name"))
	if state == State.READY:
		return "walk"
	if is_sleep_time(GameClock.time_of_day):
		return "sleep"
	return "idle"


func _play(anim_name: String) -> void:
	if anim and anim.current_animation != anim_name and anim.has_animation(anim_name):
		anim.play(anim_name, 0.25 if is_loose() else 0.4)
	if anim:
		anim.speed_scale = _anim_rate * (brain.anim_speed if is_loose() else 1.0)
	var bandage := body_visual.find_child("Bandage", true, false)
	if bandage:
		bandage.visible = state != State.READY and not wild_healthy


## True while this species is asleep, going by its bedtime need.
func is_sleep_time(hour: float) -> bool:
	var bedtime: String = SpeciesDB.need(species_id, "bedtime").get("value", "")
	for span in SLEEP_HOURS.get(bedtime, []):
		var from: float = span[0]
		var to: float = span[1]
		if (from <= to and hour >= from and hour < to) or (from > to and (hour >= from or hour < to)):
			return true
	return false


# --- Loose and wriggly ------------------------------------------------------

## Looks while loose (hops, hiding, no basket) and while carried (wriggling).
func _update_loose_look(_delta: float) -> void:
	# During first aid it holds still on the ground: still no basket.
	var loose := is_loose() or in_aid
	if loose != _loose_look:
		_loose_look = loose
		# No basket while it runs free; the basket (or crate) appears in your hands.
		if has_node("Basket"):
			$Basket.visible = not loose and size() == "small"
		if has_node("CarryGear"):
			$CarryGear.visible = not loose
		if not loose:
			body_visual.position.y = _rest_y
			body_visual.rotation = Vector3.ZERO
			body_visual.scale = Vector3.ONE
	# Round 9 (B6): settled in its pen it leaves the basket; an empty basket on
	# the pen floor read as a food bowl. It is back as soon as someone lifts it.
	if not loose and has_node("Basket"):
		var in_pen: bool = enclosure != null and carrier == null
		var want: bool = size() == "small" and not in_pen
		if $Basket.visible != want:
			$Basket.visible = want
	var t := Time.get_ticks_msec() / 1000.0
	if loose:
		body_visual.position.y = brain.LOOSE_BODY_Y + brain.hop_y + brain.lift_y
		var pose: Array = brain.social_pose(t)
		if brain._blink_t < 0.0:
			var h: float = brain.hide_amount
			body_visual.scale = Vector3(1.0 + 0.12 * h, 1.0 - 0.3 * h, 1.0 + 0.12 * h) * (pose[1] as Vector3)
		# Worn out: little panting breaths.
		var pant: float = sin(t * 9.0) * 0.05 if brain.state == brain.S.TIRED and not in_aid else 0.0
		body_visual.rotation = Vector3(pant, 0.0, 0.0) + (pose[0] as Vector3)
		# How the injury shows in its pose (limp, drooping wing, shivers...).
		if field_aid:
			field_aid.pose(body_visual, t)
	elif carrier != null:
		# Never drifts off its basket/crate sideways while carried.
		body_visual.position.x = _rest_pos.x
		body_visual.position.z = _rest_pos.z
		if wriggle > 0.12:
			body_visual.rotation = Vector3(sin(t * 17.0) * 0.25, sin(t * 11.0) * 0.5, sin(t * 23.0) * 0.35) * wriggle
		elif state != State.READY:
			body_visual.rotation = Vector3.ZERO


## Looks only: the model back in its resting place in the basket or crate.
func _settle_in_gear() -> void:
	# Stop a hop or squash still running from its last pose.
	InteractFX._begin_pos(body_visual)
	InteractFX._end_pos(body_visual)
	InteractFX._begin_scale(body_visual)
	InteractFX._end_scale(body_visual)
	body_visual.position = _rest_pos
	body_visual.rotation = Vector3.ZERO
	body_visual.scale = Vector3.ONE
	_loose_look = false
	if has_node("Basket"):
		$Basket.visible = size() == "small"
	if has_node("CarryGear"):
		$CarryGear.visible = true


## Host: a squirming creature may slip out when its carrier sprints or jumps.
func _physics_process(delta: float) -> void:
	if state == State.IN_CARE and multiplayer.is_server():
		_care_tick(delta)
	if carrier == null or not is_instance_valid(carrier) or not multiplayer.is_server():
		_carrier_rising = false
		return
	wriggle = maxf(0.0, wriggle - WRIGGLE_DECAY * delta)
	var v: Vector3 = carrier.get("velocity") if carrier.get("velocity") != null else Vector3.ZERO
	var rising := v.y > 2.5
	var jumped := rising and not _carrier_rising
	_carrier_rising = rising
	if wriggle < WRIGGLE_SLIP:
		return
	var sprinting := Vector2(v.x, v.z).length() > 6.0
	var slip := false
	if jumped:
		slip = sprinting or randf() < wriggle * 0.5
	elif sprinting:
		slip = randf() < wriggle * 0.05 * delta
	if slip:
		slip_out()


## Host: nature wishes in its pen. A playful one counts the seconds someone
## spends close by; a greedy one gobbles a treat tossed into its pen.
func _care_tick(delta: float) -> void:
	if enclosure == null or carrier != null or in_treatment:
		return
	if nature == "playful" and company < CreatureNatures.COMPANY_GOAL:
		for n in get_tree().get_nodes_in_group("player"):
			var pl := n as Node3D
			if Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length() <= CreatureNatures.COMPANY_RANGE \
					and absf(pl.global_position.y - global_position.y) < 2.5:
				company = minf(CreatureNatures.COMPANY_GOAL, company + delta)
				break
	_care_tick_t -= delta
	if _care_tick_t > 0.0:
		return
	_care_tick_t = 0.5
	if nature == "greedy" and not treat_today:
		for n in get_tree().get_nodes_in_group("treat"):
			var t := n as Node3D
			if not bool(t.get("landed")) or t.get("eater") != null or t.is_queued_for_deletion():
				continue
			if enclosure.contains(t.global_position) or t.global_position.distance_to(global_position) < 2.5:
				eat_treat(t)
				break


## Host: a greedy patient gobbles a treat in its pen (once a day counts).
func eat_treat(t: Node3D) -> void:
	treat_today = true
	t.set("eater", self)
	t.call("start_eating", 2.5)
	var tw := t.create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(t.queue_free)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("munch", global_position, -2.0)
	var ach := get_node_or_null("/root/Achievements")
	var by: Variant = t.get_meta("tossed_by") if t.has_meta("tossed_by") else null
	if ach and by is Node and is_instance_valid(by):
		ach.award("sweet_tooth", by)
	var net := get_node_or_null("/root/Net")
	if net and net.is_online():
		net.push_now()


## Squirms out of its carrier's arms, lands beside them and runs off.
## Never aboard the ship or into the sea. Returns true if it slipped out.
func slip_out() -> bool:
	var by := carrier
	if by == null or not is_instance_valid(by):
		return false
	var ship := get_tree().get_first_node_in_group("ship")
	if (ship and ship.is_aboard(by)) or bool(by.get("is_swimming")):
		return false
	var space := get_world_3d().direct_space_state
	var landed := {}
	for i in 6:
		var ang := randf() * TAU
		var spot := by.global_position + Vector3(sin(ang), 0.0, cos(ang)) * 1.3
		var q := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 4.0)
		var excl: Array[RID] = [get_rid()]
		if by is CollisionObject3D:
			excl.append((by as CollisionObject3D).get_rid())
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.position as Vector3).y > 0.05:
			landed = hit
			break
	if landed.is_empty():
		return false
	by.set("carried", null)
	by.set("_drop_plan", {})
	on_dropped(by.get_parent(), landed.position, by.global_rotation.y)
	if by.has_signal("put_down"):
		by.emit_signal("put_down", self)
	wriggle = 0.0
	brain.startle(by.global_position)
	var text: String = CreatureFamilies.keys(str(brain.p.get("slip", "The %s wriggles free!")) % species_short_name()) \
		+ " Calm creatures don't squirm."
	var net := get_node_or_null("/root/Net")
	if net and net.is_online():
		net.run_for_peer(by.get_multiplayer_authority(), func() -> void: Events.notify(text))
	else:
		Events.notify(text)
	InteractFX.float_text(self, "wriggle!")
	var ach := get_node_or_null("/root/Achievements")
	if ach:
		ach.award("butterfingers", by)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("wriggle_squeak", global_position)
	return true


# --- Carrying -----------------------------------------------------------

func on_picked_up(by: Node3D, carry_point: Node3D) -> void:
	# Remembered for the treatment table: how well its pen was looking after it.
	set_meta("needs_met_at_pickup", needs_met().size() if enclosure else 0)
	# Its pen stays kept for it while it is carried or at the treatment table
	# (co-op: a friend can't settle a second patient there meanwhile).
	if enclosure != null:
		pen_home = enclosure
	enclosure = null
	if multiplayer.is_server():
		var w: float = brain.wriggle_on_pickup() if is_loose() else 0.0
		# Medium and bigger creatures ride in a crate or cart: no squirming.
		# With the crate built, small ones are snug in it too (half as wriggly).
		if size() != "small":
			w = 0.0
		elif Progress.is_built("carry_crate"):
			w *= 0.5
		wriggle = w
		if w >= 0.4:
			var audio := get_node_or_null("/root/Audio")
			if audio:
				audio.play_sfx("wriggle_squeak", global_position, -3.0)
	super.on_picked_up(by, carry_point)
	# Back into its basket/crate first: a loose, pacing or first-aid pose
	# left the model offset, and the hop below would keep it there (Romke's
	# playtest: the animal sat off its carry crate).
	_settle_in_gear()
	# A startled little hop in the basket (looks only).
	InteractFX.hop(body_visual, 0.14, 0.36)


func on_dropped(world: Node, spot: Vector3, facing_y: float) -> void:
	super.on_dropped(world, spot, facing_y)
	# Healed, off the ship, but too far from home: say where it can go free.
	if state == State.READY and multiplayer.is_server():
		var ship := get_tree().get_first_node_in_group("ship")
		var on_ship: bool = ship != null and ship.has_method("is_aboard_point") and ship.is_aboard_point(spot)
		if not on_ship and not _in_any_pen(spot):
			Events.notify(release_hint())
	# Settles in with a soft squash once it lands (looks only).
	var settle := create_tween()
	settle.tween_interval(PUT_DOWN_TIME)
	var squashed: Array[Node3D] = [body_visual]
	settle.tween_callback(func() -> void:
		InteractFX.squash(squashed, Vector3(1.06, 0.93, 1.06), 0.3))
	for e in get_tree().get_nodes_in_group("enclosure"):
		if e.contains(global_position):
			if e.patient() != null:
				Events.notify("This enclosure is occupied. Pick the basket back up and use a free enclosure.")
				return
			if e.has_method("held_for_other") and e.held_for_other(self):
				Events.notify("This enclosure is kept for a patient who's out being carried or treated. Pick the basket back up and use a free enclosure.")
				return
			enclosure = e
			pen_home = e
			if state == State.WILD:
				state = State.IN_CARE
				Events.notify("The %s is settled in the enclosure." % species_short_name())
			if e.has_method("serve_waiting_food"):
				e.serve_waiting_food(self)
			break


func get_carry_prompt(player: Node3D) -> String:
	if _can_release(player):
		return "E: Release the " + species_short_name()
	_refresh_display_name()
	return "E: Put down " + display_name


## True if putting it down here would set it free (used for the drop marker).
func can_release(player: Node3D) -> bool:
	return _can_release(player)


## Called by the player instead of a normal drop. Returns true if released.
func try_release(player: Node3D) -> bool:
	if not _can_release(player):
		return false
	_release(player)
	return true


func _can_release(player: Node3D) -> bool:
	if state != State.READY:
		return false
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.is_aboard(player):
		return false
	if player.global_position.distance_to(found_position) < RELEASE_RADIUS:
		return true
	var home := home_anchor()
	if home == null or _nearest_anchor(player.global_position) != home:
		return false
	var centre: Vector3 = home.global_position - ISLAND_CENTRE_OFFSET
	var flat := Vector2(player.global_position.x - centre.x, player.global_position.z - centre.z)
	return flat.length() < RELEASE_ISLAND_REACH


## The anchor of the island it was found on (null when there are none).
func home_anchor() -> Node3D:
	return _nearest_anchor(found_position)


func _nearest_anchor(point: Vector3) -> Node3D:
	var best: Node3D = null
	for a in get_tree().get_nodes_in_group("anchor"):
		var n := a as Node3D
		if n and (best == null or n.global_position.distance_to(point) < best.global_position.distance_to(point)):
			best = n
	return best


## Said when a healed animal is put down somewhere it can't be set free.
func release_hint() -> String:
	var home := home_anchor()
	var island_name: String = str(home.get("island_name")) if home else "its island"
	return "The %s belongs on %s. Set it free there." % [species_short_name(), island_name]


func _release(player: Node3D) -> void:
	# Set down on the ground just in front of whoever lets it go (the basket
	# of the release moment sits there; see release_moment.gd).
	var start := _release_ground(player)
	reparent(player.get_parent(), true)
	carrier = null
	pen_home = null
	collision_layer = 0
	remove_from_group("interactable")
	remove_from_group("creature")
	GameClock.day_started.disconnect(_on_day_started)
	set_process(false)
	Archive.add_rescue(species_id)
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("release", start)
	Events.notify("The %s is free! Rescue complete." % species_short_name())
	Progress.on_release(species_id)
	$Basket.visible = false
	if has_node("CarryGear"):
		$CarryGear.visible = false
	if has_node("Beacon"):
		$Beacon.visible = false
	mood_label.visible = false
	body_visual.rotation = Vector3.ZERO
	body_visual.position.y = 0.0
	# It goes home for real: a healthy wild animal takes its place right here
	# and trots back to its own kind (everyone in co-op sees it, as wildlife).
	var wildlife := get_node_or_null("/root/Wildlife")
	# It leaves a keepsake for everyone there and stays a friend on its island
	# (Keepsakes): next visit it comes over to say hello.
	var friend_id := 0
	var keepsakes := get_node_or_null("/root/Keepsakes")
	if keepsakes and multiplayer.is_server():
		var island_id: String = wildlife.island_at(start) if wildlife and wildlife.has_method("island_at") else ""
		friend_id = keepsakes.on_release(species_id, start, player, island_id)
		if friend_id > 0 and keepsakes.has_method("friend"):
			var rec: Dictionary = keepsakes.friend(friend_id)
			if not rec.is_empty():
				rec["nature"] = nature
	var freed: Node3D = null
	if wildlife and wildlife.has_method("add_released") and multiplayer.is_server():
		freed = wildlife.add_released(species_id, scene_file_path, start)
	if freed:
		freed.nature = nature
		if friend_id > 0:
			freed.set_meta("friend_id", friend_id)
			# Everyone here just said goodbye: no hello until the next visit.
			for pl in get_tree().get_nodes_in_group("player"):
				freed.brain.mark_greeted(pl)
		# The release moment: out of the basket, a look back, then home.
		var home: Vector3 = freed.get("found_position")
		var way := Vector3(home.x - start.x, 0.0, home.z - start.z)
		if way.length() < 3.0:
			way = Vector3(start.x - player.global_position.x, 0.0, start.z - player.global_position.z)
		if way.length() < 0.05:
			way = Vector3.FORWARD
		freed.brain.start_release(player, atan2(-way.x, -way.z))
		queue_free()
		return
	# No wild animal to hand over to (tests with Wildlife off): the old exit.
	if audio:
		audio.play_creature_call(species_id, start)
	var tween := create_tween()
	if anim and anim.has_animation("fly"):
		# Fliers take off and head out to sea.
		anim.play("fly", 0.2)
		var away := start + Vector3(randf_range(-20, 20), 25.0, randf_range(-30, -10))
		_face(away)
		tween.tween_property(self, "global_position", start + Vector3(0, 1.5, 0), 0.6)
		tween.tween_property(self, "global_position", away, 3.0)
	else:
		# Walkers trundle off into the undergrowth, shrinking out of sight.
		if anim:
			anim.play("walk", 0.2)
		var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var away := start + dir * 5.0
		_face(away)
		tween.tween_property(self, "global_position", away, 4.0)
		tween.parallel().tween_property(body_visual, "scale", Vector3.ONE * 0.01, 1.0).set_delay(3.0)
	tween.tween_callback(queue_free)


## Ground about 0.9 m in front of `player` (where the basket is set down).
func _release_ground(player: Node3D) -> Vector3:
	var fwd := Vector3.FORWARD
	var vis := player.get("visual") as Node3D
	if vis:
		fwd = -vis.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var at := player.global_position + fwd * 0.9
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 4.0)
		var excl: Array[RID] = [get_rid()]
		if player is CollisionObject3D:
			excl.append((player as CollisionObject3D).get_rid())
		q.exclude = excl
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return hit.position
	return Vector3(at.x, player.global_position.y, at.z)


## Turns the creature to look at a point (its model faces -Z).
func _face(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.01:
		look_at(flat, Vector3.UP)


# --- Care -----------------------------------------------------------------

func feed(food: String, fresh: bool = false) -> bool:
	var food_need := SpeciesDB.need(species_id, "food")
	var right: bool = food == food_need.get("value", "")
	# One meal a day; but a wrong meal can be put right the same day.
	if fed_today and (ate_right_food or not right):
		return false
	fed_today = true
	ate_right_food = right
	fed_at = (GameClock.day - 1) * 24.0 + GameClock.time_of_day
	fresh_meal = ate_right_food and fresh
	if ate_right_food:
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.play_creature_call(species_id, global_position)
		if fresh_meal:
			Events.notify("The %s gobbles up the fresh food. Fresh from the islands, it will mend faster tonight." % species_short_name())
		else:
			Events.notify("The %s gobbles it up happily." % species_short_name())
	else:
		Events.notify("The %s sniffs the food and only nibbles a little. Maybe it eats something else?" % species_short_name())
	return true


## Which needs the current enclosure meets right now.
func needs_met() -> Array:
	var met: Array = []
	if enclosure == null:
		return met
	for need_id in SpeciesDB.need_ids(species_id):
		var n := SpeciesDB.need(species_id, need_id)
		if n.setting == "food":
			if fed_today and ate_right_food:
				met.append(need_id)
		elif enclosure.meets(n.setting, n.value):
			met.append(need_id)
	return met


## Pen settings (not food) that are still wrong for it; 0 outside a pen.
## Reads synced state only, so it works on every machine.
func pen_wrong_count() -> int:
	if enclosure == null:
		return 0
	var wrong := 0
	for need_id in SpeciesDB.need_ids(species_id):
		var n := SpeciesDB.need(species_id, need_id)
		if n.setting != "food" and not enclosure.meets(n.setting, n.value):
			wrong += 1
	return wrong


## Recovery points for one night with these needs met (Romke, 2026-12-13:
## care must matter). Food alone only holds a patient steady; healing comes
## from the other needs. All needs met heals in one night (two for species
## with long care), partly met heals partly. Wrong food heals nothing.
func nightly_recovery(met: Array) -> float:
	if not (fed_today and ate_right_food):
		return 0.0
	var others_total := 0
	for need_id in SpeciesDB.need_ids(species_id):
		if SpeciesDB.need(species_id, need_id).setting != "food":
			others_total += 1
	var others_met := met.size() - 1
	var share := 1.0 if others_total == 0 else float(others_met) / float(others_total)
	if share <= 0.0:
		return 0.0
	var nights := NIGHTS_LONG_CARE if float(SpeciesDB.get_species(species_id).get("care_days", 2)) > 3.0 else NIGHTS_TO_HEAL
	var pace := 1.0
	if Progress.is_built("sick_bay"):
		pace *= 1.25  # Dr. Ada's treatments
	pace *= 1.0 + treat_bonus  # the treatment table mini-games
	var clean := CLEAN_RECOVERY if enclosure and enclosure.has_method("is_clean") and enclosure.is_clean() else 0.0
	# Its nature: what helps this one most (CreatureNatures.care_mult).
	pace *= CreatureNatures.care_mult(self)
	if fresh_meal:
		pace *= 1.0 + FRESH_BONUS
	return (100.0 * share * share / nights + clean) * pace


func _on_day_started(_day: int) -> void:
	# Co-op: care is scored on the host only; clients are sent the result.
	if state == State.WILD or not multiplayer.is_server():
		return
	if fed_today:
		days_unfed = 0
		var met := needs_met()
		if state == State.IN_CARE:
			var gain := nightly_recovery(met)
			recovery = minf(100.0, recovery + gain)
			if gain <= 0.0:
				Events.notify("The %s was fed, so it held steady, but it isn't healing. Check its bubble: something in its pen is still wrong." % species_short_name())
			_check_slow_healing(met)
		for need_id in met:
			if Archive.confirm(species_id, need_id):
				Events.notify("New archive entry: " + SpeciesDB.need(species_id, need_id).archive)
		if state == State.IN_CARE and recovery >= 100.0:
			state = State.READY
			Events.notify("The %s is up and about again. It looks ready to go home!" % species_short_name())
	elif state == State.IN_CARE:
		days_unfed += 1
		var limit := starve_limit()
		if days_unfed >= limit:
			_pass_away()
			return
		if days_unfed == limit - 1:
			# Gemini round 6: a clear warning before the last day.
			Events.notify("The %s went hungry again and is very weak. Feed it today, or it won't last the night." % species_short_name())
		else:
			Events.notify("The %s went hungry yesterday." % species_short_name())
	fed_today = false
	ate_right_food = false
	fresh_meal = false
	fed_at = -1.0
	treat_today = false
	company = 0.0


## Round 10 (B1): partly met needs heal far slower (share squared), which a
## player can't see. Say so, and after SLOW_NIGHTS_HINT such nights Wren writes
## one unknown need into the notebook so a patient never stalls for good.
func _check_slow_healing(met: Array) -> void:
	var wrong := 0
	for need_id in SpeciesDB.need_ids(species_id):
		if need_id not in met:
			wrong += 1
	if wrong == 0 or recovery >= 100.0:
		slow_nights = 0
		return
	slow_nights += 1
	var unknown: Array = Archive.unknown_needs(species_id)
	if unknown.is_empty():
		Events.notify("The %s healed only a little: %d thing%s in its pen %s still wrong. Your notebook says what it needs." % [species_short_name(), wrong, "" if wrong == 1 else "s", "is" if wrong == 1 else "are"])
		return
	if slow_nights >= SLOW_NIGHTS_HINT:
		slow_nights = 0
		var need_id: String = unknown[0]
		Archive.add_note(species_id, need_id)
		var info: Dictionary = SpeciesDB.need(species_id, need_id)
		Events.notify("Wren found an old field note on %ss: %s It's in your notebook." % [species_short_name(), str(info.get("archive", ""))])
		return
	Events.notify("The %s healed only a little: we don't know everything it needs yet, and it heals far slower until we do. Watch wild ones, or look for signs." % species_short_name())


## Days without food it can survive: more grace before the crew's first release.
func starve_limit() -> int:
	for id in Archive.data:
		if int(Archive.data[id].get("rescues", 0)) > 0:
			return DAYS_WITHOUT_FOOD_LIMIT
	return FIRST_RESCUE_FOOD_LIMIT


func _pass_away() -> void:
	if carrier and carrier.get("carried") == self:
		carrier.carried = null
	Events.notify("The %s passed away in the night. The crew shares a quiet moment. What you learned stays in the archive." % species_short_name())
	queue_free()


func _mood_text() -> String:
	var name := species_short_name().capitalize()
	match state:
		State.WILD:
			# Out in the wild you have to spot the hurt one yourself: its label
			# only shows up close.
			var hurt := str(InjuryDB.get_case(injury).get("name", "Hurt"))
			if in_aid:
				return name + "\n" + hurt + " · First aid"
			if is_loose():
				return name + "\n" + hurt + " · " + brain.mood()
			return name + "\n" + hurt + ", needs help"
		State.READY:
			return name + "\nReady to go home!"
	var met := needs_met().size()
	var total := SpeciesDB.need_ids(species_id).size()
	var mood := "Uneasy"
	if not fed_today and GameClock.time_of_day >= 10.0:
		mood = "Hungry"
	elif enclosure == null:
		mood = "Nervous"
	elif met >= total:
		mood = "Very content"
	elif met >= total - 1:
		mood = "Content"
	elif met >= 2:
		mood = "Calm"
	return "%s\n%s  -  recovery %d%%" % [name, mood, int(recovery)]


func _in_any_pen(spot: Vector3) -> bool:
	for e in get_tree().get_nodes_in_group("enclosure"):
		if e.contains(spot):
			return true
	return false
