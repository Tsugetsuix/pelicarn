extends Node
## Daily happenings (autoload "Happenings"): what the sky and the islands are
## like today. Decided once a day by the host, saved, and sent to clients.
##
##   - Tonight: "moonlit" (clear: a bright moon, easy to see by) or "cloudy"
##     (the moon is hidden: dark, a lantern really helps). The first night is
##     always moonlit.
##   - At most one weather event: a rainbow after a midday shower, a warm rain
##     all afternoon, a thick morning sea fog, shooting stars or northern lights
##     tonight. Events are things to look at, never jobs.
##   - Sometimes a rare sighting: word arrives that a rare animal was seen on an
##     island the ship can reach. That animal's group is out there all day.
##
## Nothing here is a to-do list: no markers, no goals. Happenings show in the
## morning note (MorningReport), as one toast when an event begins, and in the
## sky (scripts/art/sky_show.gd, built by this node in each world).
##
## Every machine reads the same state: weather events force LookWeather while
## they last; day_night.gd reads night_cloud() for the cloudy-night look; the
## Wildlife autoload reads is_sighted() and sight_mult().
##
## Co-op: the host rolls and sends the Net section "happenings"; clients only
## apply it. Saved by SaveGame under "happenings".

signal changed

const SkyShowScript := preload("res://scripts/art/sky_show.gd")

## Chance a night is cloudy (dark) instead of moonlit.
const CLOUDY_CHANCE := 0.35
## Chance of a weather event on a day, and how often each kind comes up.
const EVENT_CHANCE := 0.55
## kind -> what it looks like and when.
##   weather / weather_from / weather_to: LookWeather mood forced in those hours.
##   from / to: hours the event shows (to past 24 runs into the next night).
##   clear_night: tonight is moonlit whatever the roll said.
##   news: the morning note's line. start: the toast when it begins.
const EVENTS := {
	"rainbow": {"weight": 3, "weather": "drizzle", "weather_from": 11.0, "weather_to": 13.5,
		"from": 13.5, "to": 17.5,
		"news": "Showers around midday, then sunshine. Look out for a rainbow after lunch.",
		"start": "A rainbow over the islands!"},
	"warm_rain": {"weight": 2, "weather": "drizzle", "weather_from": 10.0, "weather_to": 16.5,
		"from": 10.0, "to": 16.5,
		"news": "A warm, soft rain is coming in this morning. It should last most of the afternoon.",
		"start": "Warm rain patters on the deck."},
	"sea_fog": {"weight": 2, "weather": "mist", "weather_from": 3.0, "weather_to": 12.0,
		"from": 3.0, "to": 12.0,
		"news": "A thick sea fog this morning. It should lift by noon.",
		"start": "Sea fog rolls in over the islands."},
	"meteors": {"weight": 2, "from": 21.0, "to": 28.5, "clear_night": true,
		"news": "Clear skies tonight. Wren expects shooting stars after nine.",
		"start": "Shooting stars! Make a wish."},
	"aurora": {"weight": 1, "from": 21.5, "to": 28.0, "clear_night": true,
		"news": "The air has that crackle. There may be northern lights tonight.",
		"start": "Northern lights over the sea!"},
}
## Chance of a rare sighting on a day, and which rarities count as rare.
const SIGHTING_CHANCE := 0.4
const SIGHTING_RARITIES := ["uncommon", "rare", "legendary"]

## How far you can make out animals at night (Wildlife's sight range times
## this): moonlit, cloudy, and with a lantern lit (never worse than by day).
const SIGHT_MOONLIT := 0.8
const SIGHT_CLOUDY := 0.45

## Today's happenings: {"day", "night", "event", "sighting": {species, island}}.
var today: Dictionary = {}
## Yesterday's night kind (the small hours belong to the night before).
var last_night: String = "moonlit"
## Events already announced with a toast (key "day:kind"), this session.
var _announced: Dictionary = {}
var _forced_weather: String = ""
var _show: Node3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var net := get_node_or_null("/root/Net")
	if net:
		net.register_section("happenings", _net_get, _net_set)


func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_in_group("world") else null


func _process(_delta: float) -> void:
	var world := _world()
	if world == null:
		_show = null
		return
	if multiplayer.is_server() and int(today.get("day", -1)) != GameClock.day:
		roll(GameClock.day)
	_apply_weather()
	_announce()
	if _show == null or not is_instance_valid(_show):
		_show = SkyShowScript.new()
		_show.name = "SkyShow"
		world.add_child(_show)


# --- Rolling the day (host) ---------------------------------------------------------

## Host: decides a day's happenings (seeded by the day, so the same day
## always plays out the same way; the save keeps it too).
func roll(day: int) -> void:
	var prev_event := ""
	if not today.is_empty() and int(today.get("day", -1)) == day - 1:
		last_night = str(today.get("night", "moonlit"))
		prev_event = str(today.get("event", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("pelicarn-happenings-%d" % day)
	var out := {"day": day, "night": "moonlit", "event": "", "sighting": {}, "prev_event": prev_event}
	if day > 1 and rng.randf() < CLOUDY_CHANCE:
		out.night = "cloudy"
	if day > 1 and rng.randf() < EVENT_CHANCE:
		var total := 0
		for k in EVENTS:
			total += int(EVENTS[k].weight)
		var pick := rng.randi_range(1, total)
		for k in EVENTS:
			pick -= int(EVENTS[k].weight)
			if pick <= 0:
				out.event = k
				break
		if bool(EVENTS[out.event].get("clear_night", false)):
			out.night = "moonlit"
	if day > 1 and rng.randf() < SIGHTING_CHANCE:
		out.sighting = _pick_sighting(rng)
	today = out
	changed.emit()
	var net := get_node_or_null("/root/Net")
	if net and net.is_online():
		net.push_now()


## A rare animal on an island the ship can reach (not yet discovered first).
func _pick_sighting(rng: RandomNumberGenerator) -> Dictionary:
	var ship := get_tree().get_first_node_in_group("ship")
	var fresh: Array = []
	var known: Array = []
	for id in SpeciesDB.all_ids():
		var sp := SpeciesDB.get_species(id)
		if not str(sp.get("rarity", "common")) in SIGHTING_RARITIES:
			continue
		var rest := get_node_or_null("/root/Restoration")
		if rest and not rest.wild_allowed(id):
			continue
		for island_id in IslandsDB.islands_of(id):
			var anchor: Node = ship.find_anchor(island_id) if ship else null
			if anchor == null or (anchor.has_method("is_reachable") and not anchor.is_reachable()):
				continue
			var entry := {"species": id, "island": island_id}
			if Archive.is_discovered(id):
				known.append(entry)
			else:
				fresh.append(entry)
	var pool: Array = fresh if not fresh.is_empty() else known
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]


# --- Reading (every machine) ----------------------------------------------------------

## The night kind showing at this hour: tonight's after noon, last night's
## in the small hours.
func night_kind(hour: float = -1.0) -> String:
	if hour < 0.0:
		hour = GameClock.time_of_day
	if hour < 12.0:
		return last_night
	return str(today.get("night", "moonlit"))


## 1 when the moon is hidden by cloud right now (a dark night), else 0.
func night_cloud(hour: float = -1.0) -> float:
	return 1.0 if night_kind(hour) == "cloudy" else 0.0


## The weather event that is showing right now ("" when none).
func active_event(hour: float = -1.0) -> String:
	if hour < 0.0:
		hour = GameClock.time_of_day
	var kind := str(today.get("event", ""))
	if kind != "" and EVENTS.has(kind):
		var e: Dictionary = EVENTS[kind]
		if hour >= float(e.from) and hour < minf(float(e.to), 24.0):
			return kind
	# Last night's event running on past midnight.
	var prev := str(today.get("prev_event", ""))
	if prev != "" and EVENTS.has(prev) and float(EVENTS[prev].to) > 24.0 and hour < float(EVENTS[prev].to) - 24.0:
		return prev
	return ""


## The weather mood today's event wants now ("" = leave LookWeather alone).
func event_weather(hour: float = -1.0) -> String:
	if hour < 0.0:
		hour = GameClock.time_of_day
	var kind := str(today.get("event", ""))
	if kind == "" or not EVENTS.has(kind):
		return ""
	var e: Dictionary = EVENTS[kind]
	if e.has("weather") and hour >= float(e.weather_from) and hour < float(e.weather_to):
		return str(e.weather)
	return ""


## True when today's rare sighting is this species on this island.
func is_sighted(island_id: String, species_id: String) -> bool:
	var s: Dictionary = today.get("sighting", {})
	return str(s.get("species", "")) == species_id and str(s.get("island", "")) == island_id


## How far animals can be made out now, as a share of the daytime range:
## dusk and night shorten it (cloudy nights a lot), a lit lantern restores it.
func sight_mult(player: Node = null) -> float:
	var h := GameClock.time_of_day
	# 0 by day, 1 in full night (dusk 19-21, dawn 4.5-6.5).
	var dark := 0.0
	if h >= 19.0:
		dark = clampf((h - 19.0) / 2.0, 0.0, 1.0)
	elif h < 6.5:
		dark = clampf((6.5 - h) / 2.0, 0.0, 1.0)
	if dark <= 0.0:
		return 1.0
	if player and bool(player.get("lantern_on")):
		return 1.0
	var night_mult := SIGHT_CLOUDY if night_kind(h) == "cloudy" else SIGHT_MOONLIT
	return lerpf(1.0, night_mult, dark)


## Lines for the morning note: today's weather news and the sighting.
func news_lines() -> Array:
	var out: Array = []
	var kind := str(today.get("event", ""))
	if kind != "" and EVENTS.has(kind):
		out.append(["weather", str(EVENTS[kind].news)])
	elif str(today.get("night", "")) == "cloudy":
		out.append(["weather", "Heavy cloud tonight: it will be a dark one. Bring your lantern."])
	var s: Dictionary = today.get("sighting", {})
	if not s.is_empty():
		var sp := SpeciesDB.get_species(str(s.species))
		var who := "Sailors whisper" if str(sp.get("rarity", "")) == "legendary" else "Word from the harbour"
		out.append(["rumour", "%s: a %s was seen around %s today." % [who, str(sp.get("name", s.species)).to_lower(), _island_name(str(s.island))]])
	return out


func _island_name(island_id: String) -> String:
	var ship := get_tree().get_first_node_in_group("ship")
	var a: Node = ship.find_anchor(island_id) if ship else null
	return str(a.get("island_name")) if a else island_id.capitalize()


# --- Applying (every machine) -----------------------------------------------------------

func _apply_weather() -> void:
	var want := event_weather()
	if want == _forced_weather:
		return
	if want != "":
		LookWeather.set_weather(get_tree(), want)
	elif _forced_weather != "":
		LookWeather.set_auto(get_tree())
	_forced_weather = want


## One toast when an event begins (host; it reaches everyone).
func _announce() -> void:
	if not multiplayer.is_server():
		return
	var kind := active_event()
	if kind == "":
		return
	var key := "%d:%s" % [int(today.get("day", 0)), kind]
	if _announced.has(key):
		return
	_announced[key] = true
	Events.notify(str(EVENTS[kind].start))


# --- Save and co-op -----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"today": today.duplicate(true), "last_night": last_night}


func from_dict(d: Dictionary) -> void:
	today = (d.get("today", {}) as Dictionary).duplicate(true)
	if today.has("day"):
		today.day = int(today.day)
	last_night = str(d.get("last_night", "moonlit"))
	# Don't toast an event that was already going when the game was saved.
	var kind := active_event()
	if kind != "":
		_announced["%d:%s" % [int(today.get("day", 0)), kind]] = true
	changed.emit()


func reset() -> void:
	today = {}
	last_night = "moonlit"
	_announced.clear()


func _net_get() -> Variant:
	return to_dict()


func _net_set(v: Variant) -> void:
	if v is Dictionary:
		from_dict(v)
