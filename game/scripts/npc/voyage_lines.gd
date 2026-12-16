extends RefCounted
## Host dialogue only. Keep yesterday's words, even across a save or a change
## of speaker within the crew. Never assert a milestone from the day number.
const CREW := ["nell", "bo", "ada", "juno", "wren"]
const PART := [
	"Fitted the %s before breakfast. Only one screw left over.",
	"The %s is in. Nell's earned the corner of the pie.",
	"The %s is fitted. My prescription for Nell is a lie-in.",
	"New %s aboard. I'll amend the drawing of us in the margin.",
	"I've entered the %s in the log. Nell signed in soot."]
const HOME := [
	"Miss the %s already. Such a fine ear for a loose nut.",
	"Since the %s went home I've been laying one place too many.",
	"Our %s, back in the wild. Best empty bed on the ship.",
	"I've drawn a tiny %s where we let it go.",
	"The %s has gone home. I've kept its page turned down."]
const COUNT := [
	"%d home so far. I nick a mark in the handle of my spanner.",
	"%d back home. That's how many buns I owe you.",
	"%d set free. I still wave every time.",
	"%d home. I'm running out of little flags.",
	"%d releases in the log. My favourite column."]
const SEA := [
	"Made it into %s. All the rivets came too.",
	"%s! I wonder what they put in a pie there.",
	"We've crossed into %s. New tracks to puzzle out.",
	"Past the barrier into %s. At last I can rub out that dotted line.",
	"First crossing into %s, safely in the log."]
const GREEN := [
	"%s is thriving. We ought to bottle that colour.",
	"%s is thriving. Reckon the bees are doing the most celebrating.",
	"%s is thriving. A whole island off my rounds!",
	"%s is thriving. Pass the green pencil.",
	"%s is thriving. That's a whole new chapter."]
const WEATHER := {
	"clear": ["Fine drying weather for paint.", "Sun's out. Shall we eat on deck?", "Lovely light for counting whiskers.", "Clear skies. I can see the edge of my chart.", "Sunshine on the desk. Biscuit's claimed it."],
	"mist": ["Can you see the bow? I left it out there.", "Thicker than my soup out there.", "The mist's put little pearls on every whisker.", "Fog makes a very short map.", "Mist again. The horizon's gone into hiding."],
	"drizzle": ["That's rain on the roof. I know a proper leak.", "Free water for the mint pots!", "A drizzle bath. The ducks approve.", "Rain spots on the chart. Three new islands already.", "Rain on the glass. My favourite reading weather."],
}
const QUIET := [
	["I oil the wheel for the squeak. I leave one creak for company.", "The ship hums in B flat. I've checked.", "Found my pencil. It was behind the other ear."],
	["Biscuit's been helping with the washing-up. We'll do it again.", "First pancake's yours. It's shaped like a sock.", "I've hidden the good biscuits from myself. Very effective."],
	["My patients have eaten the end of my pencil again.", "Sit with me a minute. Even carers need a rest.", "I keep a spare blanket for the person holding the blanket."],
	["North's still there. Good start.", "Biscuit's paw is exactly one small island wide.", "I draw the coast first. The sea looks after itself."],
	["There's room for one more chair by my desk.", "Biscuit's asleep on the index again.", "A feather makes a splendid bookmark until you sneeze."],
]
const HINT := {
	"coal": "Fancy a turn with the shovel? The little boiler's by the coal bin, starboard of the rear pen.",
	"bellows": "The bellows by the port ladder could do with a few good pumps.",
	"patch": "Hear that whistle by the winch? You can tap the patch into place.",
	"catch": "Someone's slipped out for a stroll. Fancy coaxing them back?",
}


static func topics(deck: Node, who: String) -> Array[String]:
	var i := CREW.find(who)
	var pool: Array[String] = []
	if Progress.finished_day == GameClock.day and Progress.finished != "":
		pool.append(PART[i] % str(UpgradesDB.upgrade(Progress.finished).name).to_lower())
	if not Keepsakes.trophies.is_empty():
		var last: Dictionary = Keepsakes.trophies.back()
		pool.append(HOME[i] % str(SpeciesDB.get_species(last.species).name).to_lower())
		pool.append(COUNT[i] % Keepsakes.trophies.size())
	if not Progress.crossed.is_empty():
		pool.append(SEA[i] % UpgradesDB.SEAS[Progress.crossed.back()].name)
	for island: String in Restoration.visited:
		if Restoration.patch_count(island) > 0 and Restoration.is_thriving(island):
			var anchor: Node3D = deck.ship.find_anchor(island)
			if anchor:
				pool.append(GREEN[i] % anchor.island_name)
				break
	pool.append(WEATHER[LookWeather.get_weather(deck.get_tree())][i])
	return pool


static func chat(deck: Node, who: String) -> Array:
	if deck == null or not deck.multiplayer.is_server() or Tutorial.guide_leading():
		return []
	var today: int = GameClock.day
	var log: Dictionary = deck.talk.get(who, {})
	if int(log.get("day", 0)) != today:
		var old: Array = log.get("said", []) if int(log.get("day", 0)) == today - 1 else []
		log = {"day": today, "old": old, "said": []}
		deck.talk[who] = log
	var pool := topics(deck, who)
	var i := CREW.find(who)
	var start := (today + i) % pool.size()
	if who == "nell" and Progress.finished_day == today:
		start = 0
	var choices: Array = pool.slice(start) + pool.slice(0, start)
	choices.append(QUIET[i][today % 3])
	var out: Array = []
	for line: String in choices:
		if line not in log.old and line not in log.said:
			out.append(line)
			break
	if out.is_empty():
		out.append(log.said[0])
	if who == "nell":
		for id: String in deck.offers:
			if HINT.has(id) and deck.open(id) and HINT[id] not in log.old and HINT[id] not in log.said:
				if id != "catch" or deck.escaped():
					out.append(HINT[id])
					break
	for line: String in out:
		if line not in log.said:
			log.said.append(line)
	return out
