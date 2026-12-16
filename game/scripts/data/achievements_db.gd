class_name AchievementsDB
## Every achievement in Pelicarn, as plain data (read by the Achievements autoload,
## scripts/autoload/achievements.gd).
##
## Each entry:
##   id      our own name for it (saved in user://achievements.cfg).
##   steam   the "API name" to type into Steamworks later (Stats & Achievements
##           page). Keep these the same once the game is out.
##   title   the name players see.
##   text    how to get it (hidden ones show "???" until unlocked).
##   hidden  true = a secret: the list shows "Hidden achievement" until earned.
##   group   the section of the list it shows in.
##   scope   "crew": shared progress of the save you play (anyone aboard earns it);
##           "you":  something you did yourself (only you earn it).
##   check   how it is measured (see Achievements._value). Counters with a
##           `goal` show a progress bar; goal -1 means "all of them".
##   stat    optional: the Steam stat that tracks the progress (Steam can show
##           "7 / 10" for it). Make an INT stat with this API name in Steamworks.
##
## To add one: add an entry here and, if it needs a new kind of check, a case
## in Achievements._value() or a call to Achievements.award()/count() where it
## happens in the game. tests/smoke_achievements.gd checks the list.

const GROUPS := ["Field notebook", "Rescue and care", "Ship and crew", "Out and about", "Together", "Secrets"]

const LIST := [
	# --- Field notebook -----------------------------------------------------------------
	{"id": "first_page", "steam": "ACH_FIRST_PAGE", "title": "First Page",
		"text": "Spot your first species and write it in the field notebook.",
		"group": "Field notebook", "scope": "crew", "check": "discovered", "goal": 1},
	{"id": "keen_eye", "steam": "ACH_KEEN_EYE", "title": "Keen Eye",
		"text": "Discover 10 different species.",
		"group": "Field notebook", "scope": "crew", "check": "discovered", "goal": 10, "stat": "STAT_SPECIES_FOUND"},
	{"id": "halfway_there", "steam": "ACH_HALFWAY_THERE", "title": "Halfway Through the Notebook",
		"text": "Discover half of all the species in the world.",
		"group": "Field notebook", "scope": "crew", "check": "discovered", "goal": -2, "stat": "STAT_SPECIES_FOUND"},
	{"id": "every_page", "steam": "ACH_EVERY_PAGE", "title": "Every Page Filled",
		"text": "Discover every species. The field notebook is complete!",
		"group": "Field notebook", "scope": "crew", "check": "discovered", "goal": -1, "stat": "STAT_SPECIES_FOUND"},
	{"id": "stuff_of_legends", "steam": "ACH_STUFF_OF_LEGENDS", "title": "Stuff of Legends",
		"text": "Discover a legendary creature.",
		"group": "Field notebook", "scope": "crew", "check": "legend_seen", "goal": 1},
	{"id": "charted_waters", "steam": "ACH_CHARTED_WATERS", "title": "Charted Waters",
		"text": "Chart a sea: discover every creature that lives in it.",
		"group": "Field notebook", "scope": "crew", "check": "charted", "goal": 1},
	{"id": "master_cartographer", "steam": "ACH_MASTER_CARTOGRAPHER", "title": "Master Cartographer",
		"text": "Chart all five seas.",
		"group": "Field notebook", "scope": "crew", "check": "charted", "goal": 5},

	{"id": "nature_watcher", "steam": "ACH_NATURE_WATCHER", "title": "Nature Watcher",
		"text": "Quietly watch two wild animals groom each other, play or squabble.",
		"group": "Field notebook", "scope": "you", "check": "event"},
	{"id": "ruffled_feathers", "steam": "ACH_RUFFLED_FEATHERS", "title": "Ruffled Feathers",
		"text": "Watch two wild animals have a squabble. Someone always gives way.",
		"group": "Field notebook", "scope": "you", "check": "event"},

	# --- Rescue and care ----------------------------------------------------------------
	{"id": "gently_does_it", "steam": "ACH_GENTLY_DOES_IT", "title": "Gently Does It",
		"text": "Catch your first hurt creature.",
		"group": "Rescue and care", "scope": "you", "check": "event"},
	{"id": "homeward_bound", "steam": "ACH_HOMEWARD_BOUND", "title": "Homeward Bound",
		"text": "Nurse a creature back to health and release it where it was found.",
		"group": "Rescue and care", "scope": "crew", "check": "releases", "goal": 1},
	{"id": "second_nature", "steam": "ACH_SECOND_NATURE", "title": "Second Nature",
		"text": "Release 10 creatures.",
		"group": "Rescue and care", "scope": "crew", "check": "releases", "goal": 10, "stat": "STAT_RELEASES"},
	{"id": "safe_harbour", "steam": "ACH_SAFE_HARBOUR", "title": "Safe Harbour",
		"text": "Release 25 creatures.",
		"group": "Rescue and care", "scope": "crew", "check": "releases", "goal": 25, "stat": "STAT_RELEASES"},
	{"id": "every_kind", "steam": "ACH_EVERY_KIND", "title": "Every Kind of Creature",
		"text": "Release a creature of each of the eight families: hoppers, burrowers, runners, swimmers, climbers, shells, night folk and legends.",
		"group": "Rescue and care", "scope": "crew", "check": "families_released", "goal": 8},
	{"id": "rare_kindness", "steam": "ACH_RARE_KINDNESS", "title": "Rare Kindness",
		"text": "Release a rare creature.",
		"group": "Rescue and care", "scope": "crew", "check": "rare_released", "goal": 1},
	{"id": "legend_returned", "steam": "ACH_LEGEND_RETURNED", "title": "Legend Returned",
		"text": "Release a legendary creature.",
		"group": "Rescue and care", "scope": "crew", "check": "legend_released", "goal": 1},
	{"id": "legend_in_hand", "steam": "ACH_LEGEND_IN_HAND", "title": "Legend in Hand",
		"text": "Catch a legendary creature yourself.",
		"group": "Rescue and care", "scope": "you", "check": "event"},
	{"id": "steady_hands", "steam": "ACH_STEADY_HANDS", "title": "Steady Hands",
		"text": "Do perfect work at the treatment table.",
		"group": "Rescue and care", "scope": "you", "check": "event"},
	{"id": "field_medic", "steam": "ACH_FIELD_MEDIC", "title": "Field Medic",
		"text": "Bandage, pull thorns and give medicine: do each treatment at least once.",
		"group": "Rescue and care", "scope": "you", "check": "set:treatments", "goal": 3},
	{"id": "full_house", "steam": "ACH_FULL_HOUSE", "title": "Full House",
		"text": "Have a patient in all three enclosures at once.",
		"group": "Rescue and care", "scope": "crew", "check": "full_pens", "goal": 3},

	# --- Ship and crew ------------------------------------------------------------------
	{"id": "shipwright", "steam": "ACH_SHIPWRIGHT", "title": "Shipwright",
		"text": "Build your first upgrade at Nell's workbench.",
		"group": "Ship and crew", "scope": "crew", "check": "upgrades", "goal": 1},
	{"id": "fully_fitted", "steam": "ACH_FULLY_FITTED", "title": "Fully Fitted",
		"text": "Build every upgrade and tool for the Pelicarn.",
		"group": "Ship and crew", "scope": "crew", "check": "upgrades", "goal": -1},
	{"id": "open_skies", "steam": "ACH_OPEN_SKIES", "title": "Open Skies",
		"text": "Open the way into all five seas.",
		"group": "Ship and crew", "scope": "crew", "check": "seas_open", "goal": 5},
	{"id": "through_the_weather", "steam": "ACH_THROUGH_THE_WEATHER", "title": "Through the Weather",
		"text": "Fly the Pelicarn through a sea barrier for the first time.",
		"group": "Ship and crew", "scope": "crew", "check": "crossed", "goal": 1},
	{"id": "full_steam", "steam": "ACH_FULL_STEAM", "title": "Full Steam Ahead",
		"text": "Push the throttle past Full ahead to Full steam.",
		"group": "Ship and crew", "scope": "you", "check": "event"},
	{"id": "overnight_delivery", "steam": "ACH_OVERNIGHT_DELIVERY", "title": "Overnight Delivery",
		"text": "Wake up to a ship part Nell built for you overnight.",
		"group": "Ship and crew", "scope": "crew", "check": "overnight", "goal": 1},
	{"id": "fresh_coat", "steam": "ACH_FRESH_COAT", "title": "A Fresh Coat",
		"text": "Repaint the Pelicarn at the paint locker.",
		"group": "Ship and crew", "scope": "you", "check": "event"},
	{"id": "in_brass", "steam": "ACH_IN_BRASS", "title": "Cast in Brass",
		"text": "Give the Pelicarn a brass figurehead of an animal you set free.",
		"group": "Ship and crew", "scope": "you", "check": "event"},
	{"id": "on_the_wall", "steam": "ACH_ON_THE_WALL", "title": "On the Wall",
		"text": "Pin one of your photos up in your cabin.",
		"group": "Ship and crew", "scope": "you", "check": "event"},
	{"id": "say_cheese", "steam": "ACH_SAY_CHEESE", "title": "Say Cheese",
		"text": "Take a photo with an animal in the picture.",
		"group": "Out and about", "scope": "you", "check": "event"},
	{"id": "safe_hands", "steam": "ACH_SAFE_HANDS", "title": "Safe Hands",
		"text": "Take a patient from a friend's arms without setting it down.",
		"group": "Together", "scope": "you", "check": "event"},
	{"id": "paws_off", "steam": "ACH_PAWS_OFF", "title": "Paws Off",
		"text": "Get a crewmate's glove back from Biscuit the ship's cat.",
		"group": "Ship and crew", "scope": "you", "check": "event", "hidden": false},
	{"id": "mind_your_hat", "steam": "ACH_MIND_YOUR_HAT", "title": "Mind Your Hat",
		"text": "Be at Maren's split rock when the puffins come home at dusk.",
		"group": "Out and about", "scope": "you", "check": "event", "hidden": false},
	{"id": "shutterbug", "steam": "ACH_SHUTTERBUG", "title": "Shutterbug",
		"text": "Take 10 photos with the photo camera.",
		"group": "Out and about", "scope": "you", "check": "event"},
	{"id": "warden", "steam": "ACH_WARDEN", "title": "Warden",
		"text": "Earn the rank of Warden.",
		"group": "Ship and crew", "scope": "crew", "check": "reputation", "goal": 15},
	{"id": "legend_of_the_pelicarn", "steam": "ACH_LEGEND_OF_THE_PELICARN", "title": "Legend of the Pelicarn",
		"text": "Earn the highest rank there is.",
		"group": "Ship and crew", "scope": "crew", "check": "reputation", "goal": 80},
	{"id": "hands_on_the_wheel", "steam": "ACH_HANDS_ON_THE_WHEEL", "title": "Hands on the Wheel",
		"text": "Take the helm and fly the Pelicarn yourself.",
		"group": "Ship and crew", "scope": "you", "check": "event"},
	{"id": "smooth_landing", "steam": "ACH_SMOOTH_LANDING", "title": "Smooth Landing",
		"text": "Dock at an island while you're at the helm.",
		"group": "Ship and crew", "scope": "you", "check": "event"},
	{"id": "sky_scavenger", "steam": "ACH_SKY_SCAVENGER", "title": "Sky Scavenger",
		"text": "Reel 10 drifting salvage crates aboard with the winch.",
		"group": "Ship and crew", "scope": "you", "check": "stat:salvage", "goal": 10, "stat": "STAT_SALVAGE"},
	{"id": "every_wild_thing", "steam": "ACH_EVERY_WILD_THING", "title": "Every Wild Thing",
		"text": "Find every creature and open every sea: the Pelicarn's journey is complete.",
		"group": "Ship and crew", "scope": "crew", "check": "completed", "goal": 1},

	# --- Out and about ------------------------------------------------------------------
	{"id": "island_hopper", "steam": "ACH_ISLAND_HOPPER", "title": "Island Hopper",
		"text": "Arrive at every island in the five seas.",
		"group": "Out and about", "scope": "you", "check": "set:islands", "goal": -1, "stat": "STAT_ISLANDS"},
	{"id": "umbrella_weather", "steam": "ACH_UMBRELLA_WEATHER", "title": "Umbrella Weather",
		"text": "Open your steam umbrella and glide.",
		"group": "Out and about", "scope": "you", "check": "event"},
	{"id": "riding_the_breeze", "steam": "ACH_RIDING_THE_BREEZE", "title": "Riding the Breeze",
		"text": "Stay up on your umbrella for 30 seconds in one glide.",
		"group": "Out and about", "scope": "you", "check": "event"},
	{"id": "up_the_rope", "steam": "ACH_UP_THE_ROPE", "title": "Up the Rope",
		"text": "Ride the winch line all the way up to the deck.",
		"group": "Out and about", "scope": "you", "check": "event"},
	# Gathering food and medicine (scripts/world/forage.gd).
	{"id": "gone_fishing", "steam": "ACH_GONE_FISHING", "title": "Gone Fishing",
		"text": "Land a fish for the pantry.",
		"group": "Out and about", "scope": "you", "check": "stat:fish", "goal": 1},
	{"id": "full_pantry", "steam": "ACH_FULL_PANTRY", "title": "Living off the Land",
		"text": "Gather from 25 bushes, rock pools and herb patches.",
		"group": "Out and about", "scope": "you", "check": "stat:forage", "goal": 25, "stat": "STAT_FORAGE"},
	{"id": "hedge_doctor", "steam": "ACH_HEDGE_DOCTOR", "title": "Hedge Doctor",
		"text": "Pick 10 healing herbs for Ada's medicine chest.",
		"group": "Out and about", "scope": "you", "check": "stat:herbs", "goal": 10, "stat": "STAT_HERBS"},
	# Mending the islands (scripts/world/restoration.gd).
	{"id": "green_fingers", "steam": "ACH_GREEN_FINGERS", "title": "Green Fingers",
		"text": "Mend a damaged patch of an island.",
		"group": "Out and about", "scope": "crew", "check": "patches_mended", "goal": 1},
	{"id": "thriving", "steam": "ACH_THRIVING", "title": "Thriving",
		"text": "Mend every damaged patch of one island, so its wildlife comes back.",
		"group": "Out and about", "scope": "crew", "check": "islands_thriving", "goal": 1},
	{"id": "every_island_green", "steam": "ACH_EVERY_ISLAND_GREEN", "title": "Every Island Green",
		"text": "Make all 13 islands thrive again.",
		"group": "Out and about", "scope": "crew", "check": "islands_thriving", "goal": -1, "stat": "STAT_ISLANDS_THRIVING"},
	{"id": "on_the_trail", "steam": "ACH_ON_THE_TRAIL", "title": "On the Trail",
		"text": "Find all three signs of a legendary creature.",
		"group": "Field notebook", "scope": "you", "check": "event"},
	{"id": "unsnarled", "steam": "ACH_UNSNARLED", "title": "Unsnarled",
		"text": "Free a legendary creature caught in old wreckage.",
		"group": "Rescue and care", "scope": "crew", "check": "legends_freed", "goal": 1},
	{"id": "every_legend_free", "steam": "ACH_EVERY_LEGEND_FREE", "title": "Old Storms Undone",
		"text": "Free all seven legendary creatures.",
		"group": "Rescue and care", "scope": "crew", "check": "legends_freed", "goal": 7},

	# --- Together -----------------------------------------------------------------------
	{"id": "crewmates", "steam": "ACH_CREWMATES", "title": "Crewmates",
		"text": "Play together online with a friend.",
		"group": "Together", "scope": "you", "check": "players_online", "goal": 2},
	{"id": "full_crew", "steam": "ACH_FULL_CREW", "title": "Full Crew",
		"text": "Play with four players aboard the Pelicarn.",
		"group": "Together", "scope": "you", "check": "players_online", "goal": 4},
	{"id": "helping_hand", "steam": "ACH_HELPING_HAND", "title": "Helping Hand",
		"text": "Hold a patient still while a crewmate treats it.",
		"group": "Together", "scope": "you", "check": "event"},
	{"id": "heave_ho", "steam": "ACH_HEAVE_HO", "title": "Heave Ho",
		"text": "Heave a fallen trunk or rockfall aside with a crewmate pushing at the same time.",
		"group": "Together", "scope": "you", "check": "event"},
	{"id": "all_hands", "steam": "ACH_ALL_HANDS", "title": "All Hands",
		"text": "Free a legendary creature with a full crew of four there.",
		"group": "Together", "scope": "you", "check": "event"},

	{"id": "sweet_tooth", "steam": "ACH_SWEET_TOOTH", "title": "Sweet Tooth",
		"text": "Toss a greedy patient the treat it has been begging for.",
		"group": "Rescue and care", "scope": "you", "check": "event"},

	# --- Secrets (hidden until earned) ---------------------------------------------------
	{"id": "fair_enough", "steam": "ACH_FAIR_ENOUGH", "title": "Fair Enough",
		"text": "Get your thumb pinched by a creature you scooped up.",
		"group": "Secrets", "scope": "you", "check": "event", "hidden": true},
	{"id": "butterfingers", "steam": "ACH_BUTTERFINGERS", "title": "Butterfingers",
		"text": "Let a wriggly creature slip out of your arms.",
		"group": "Secrets", "scope": "you", "check": "event", "hidden": true},
	{"id": "man_overboard", "steam": "ACH_MAN_OVERBOARD", "title": "Man Overboard!",
		"text": "Fall into the open sea and get fished out by the crew.",
		"group": "Secrets", "scope": "you", "check": "event", "hidden": true},
	{"id": "night_owl", "steam": "ACH_NIGHT_OWL", "title": "Night Owl",
		"text": "Be out on an island at three in the morning.",
		"group": "Secrets", "scope": "you", "check": "event", "hidden": true},
	{"id": "as_the_gull_flies", "steam": "ACH_AS_THE_GULL_FLIES", "title": "As the Gull Flies",
		"text": "Follow a flock towards an island the crew hasn't visited.",
		"group": "Out and about", "scope": "you", "check": "event"},
	{"id": "top_of_the_sky", "steam": "ACH_TOP_OF_THE_SKY", "title": "Top of the Sky",
		"text": "Fly the Pelicarn as high as she can go.",
		"group": "Secrets", "scope": "you", "check": "event", "hidden": true},
]


static func get_def(id: String) -> Dictionary:
	for a in LIST:
		if a.id == id:
			return a
	return {}


static func ids() -> Array:
	return LIST.map(func(a): return a.id)


## Every island the player can arrive at (hand-made and generated).
static func island_ids() -> Array:
	var out: Array = IslandsDB.ISLANDS.keys()
	for k in IslandsDB.HAND_ISLANDS:
		if k not in out:
			out.append(k)
	return out
