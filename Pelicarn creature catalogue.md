# Pelicarn creature catalogue

Last updated: 2026-12-12. Status: design draft, not yet in the game.

This is the full list of creatures the crew can rescue in Pelicarn. The world is split into several seas, each with its own regions and its own creatures, and the creatures are grouped that way here. Early regions have familiar real animals that the archive already knows a little about; later regions have invented creatures, and the rarer they are, the less anyone knows. Each entry also has a ready-made block of game data, so a coder can copy it straight into `game/scripts/data/species_db.gd`.

## The world map: seas and regions

The world is a set of separate seas, each with its own climate, islands and creatures, plus the open sky above them all. Each sea is closed off by a natural barrier (fog, a windless belt, ice, a storm front), and Pelicarn crosses it once the ship has the right upgrade. So a new sea is unlocked by improving the ship and earning a little reputation, and the regions inside a sea unlock one after another. Every region has its own creatures, so a new sea always means new rescues. A region can hold several islands; Puffin Isle and Bramble Isle, already in the game, are the first islands of their regions. For now the helm lets you fly to any known island, and the sea barriers come in once ship upgrades are built.

| Unlock | Sea | Regions (in unlock order) | How Pelicarn gets there | Creatures | Room to grow |
| - | - | - | - | - | - |
| 1 | **Hearthwater Sea** (`hearthwater`): Cool grey-green home waters of cliffs, fishing towns and rock pools. Where Pelicarn is based and every crew member starts. | Northern sea cliffs, Harbour town | Open from the start. | 13 | Later: a lighthouse islet, a kelp forest. |
| 2 | **Greenmantle Sea** (`greenmantle`): A mild, misty sea of wooded islands, rivers and wide marshes, often wrapped in soft fog. | Woodland isle, Reedmarsh flats | Past the Mistbank, a wall of thick fog. Needs the fog lantern on the beak and a little reputation from the first rescues. | 14 | Later: a river delta, an old orchard island. |
| 3 | **Sunspill Sea** (`sunspill`): Warm southern waters of coral lagoons and red desert coasts under a big hot sky. | Coral reef isles, Red badlands | Across the Stillwater, a windless belt where sails hang limp. Needs the steam boiler so the propellers can push through. | 14 | Later: a mangrove coast, a volcano isle. |
| 4 | **Frostcrown Sea** (`frostcrown`): A cold, bright far sea where snowy mountain islands rise straight out of the water. | High peaks | Through the Ice Gate, a strait of drifting ice. Needs brass hull plating and a warm boiler room. | 7 | Later: pack ice, a tundra island, a glacier cave. |
| 5 | **The Skyreach** (`skyreach`): The open sky above all the seas, where islands float among the clouds. | Sky islands | Up through the Cloudwall, a towering storm front. Needs a bigger gasbag and storm sails to climb above the weather. | 8 | Later: one sky region above each sea, each with its own invented creatures. |

## How to read an entry

| Field | What it means | Allowed values |
| - | - | - |
| id | The short name the game uses inside its code. Must be unique. | lowercase_with_underscores |
| Sea | Which sea the region belongs to (`ocean` in the data). | Hearthwater Sea (`hearthwater`), Greenmantle Sea (`greenmantle`), Sunspill Sea (`sunspill`), Frostcrown Sea (`frostcrown`), The Skyreach (`skyreach`) |
| Region | Where the creature lives and is found. Regions unlock in the order of this file. | Northern sea cliffs (`northern_cliffs`), Harbour town (`harbour_town`), Woodland isle (`woodland_isle`), Reedmarsh flats (`reed_marsh`), Coral reef isles (`reef_isles`), Red badlands (`badlands`), High peaks (`high_peaks`), Sky islands (`sky_islands`) |
| Rarity | How often you meet it, and how much the archive knows at first. | common, uncommon (real animals); rare, legendary (invented) |
| Real or invented | Real-world animal, or a creature made up for Pelicarn. | real, invented |
| Size / carry | How big it is and how you get it aboard. | small (basket), medium (crate), large (cart, stretcher or guide), huge (guide, lure or on site). basket: carry in your hands or the carry basket; crate: carry in a crate; cart: push it aboard on a cart; stretcher: carry on a stretcher (two people, or a crewmate helps); guide: walk it aboard on a halter or by leading it; lure: too big to carry; lure it up the beak ramp with its favourite food; on_site: too big to bring aboard; set up a field camp next to it and care for it there |
| Care days | Days of good care it needs before release. Missed needs make it slower. | 2 to 7 |
| Active / bedtime | When it is awake and when it wants its space quiet. | one of the bedtime settings below |
| Injury types | Why it needs help. Always gentle: tangles, tiredness, small hurts, lost young. | free text |
| Found by | The signs that lead you to it on a discovery run. | free text |
| Archive description | The line the archivist reads out when the creature is identified (`intro` in the data). Legendary ones say there is no entry yet. | one or two short sentences |
| Known at start | Needs the archive already knows on the very first rescue. | food, shelter, bathing, bedtime, or none |
| Locals' story | A hint from someone who lives there. Most useful for rare and legendary creatures. | optional |
| Gets along with | Other creatures (by id) that can share space aboard. | optional |
| needs | Four needs, always `food`, `shelter`, `bath`, `bedtime`. The data key is `water` instead of `bath` when the label is Water, as for the hedgehog in the game. Each has a `label` (the name shown on screen), a `setting` (the enclosure station: `food`, `nook`, `basin` or `lamp`), a `value` (the option on that station that meets it), `archive` (the plain instruction once it is confirmed), `clue` (what you notice in the habitat) and `known_at_start` (true or false). | `bath` uses the label Water for drinkers and Wading for waders; settings from the list below |

## All creatures at a glance

| # | id | Name | Sea | Region | Rarity | Real / invented | Size / carry | Care days | Bedtime |
| - | - | - | - | - | - | - | - | - | - |
| 1 | `puffin` | Atlantic puffin | Hearthwater Sea | Northern sea cliffs | common | real | small, basket | 3 | dusk |
| 2 | `eider` | Common eider | Hearthwater Sea | Northern sea cliffs | common | real | medium, crate | 3 | dusk |
| 3 | `kittiwake` | Black-legged kittiwake | Hearthwater Sea | Northern sea cliffs | common | real | small, basket | 2 | dusk |
| 4 | `grey_seal` | Grey seal pup | Hearthwater Sea | Northern sea cliffs | uncommon | real | large, stretcher | 5 | dusk |
| 5 | `otter` | Eurasian otter | Hearthwater Sea | Northern sea cliffs | uncommon | real | medium, crate | 4 | shade_at_noon |
| 6 | `gannet` | Northern gannet | Hearthwater Sea | Northern sea cliffs | uncommon | real | medium, crate | 4 | dusk |
| 7 | `bellshell_crab` | Bellshell crab | Hearthwater Sea | Northern sea cliffs | rare | invented | small, basket | 5 | day |
| 8 | `herring_gull` | Herring gull | Hearthwater Sea | Harbour town | common | real | medium, crate | 2 | dusk |
| 9 | `pigeon` | Feral pigeon | Hearthwater Sea | Harbour town | common | real | small, basket | 2 | dusk |
| 10 | `fox_cub` | Red fox cub | Hearthwater Sea | Harbour town | common | real | medium, crate | 3 | shade_at_noon |
| 11 | `pipistrelle` | Common pipistrelle | Hearthwater Sea | Harbour town | uncommon | real | small, basket | 4 | day |
| 12 | `swift` | Common swift | Hearthwater Sea | Harbour town | uncommon | real | small, basket | 4 | dusk |
| 13 | `cogmouse` | Cogmouse | Hearthwater Sea | Harbour town | rare | invented | small, basket | 5 | day |
| 14 | `red_squirrel` | Red squirrel | Greenmantle Sea | Woodland isle | common | real | small, basket | 3 | dusk |
| 15 | `hedgehog` | European hedgehog | Greenmantle Sea | Woodland isle | uncommon | real | small, basket | 3 | day |
| 16 | `tawny_owl` | Tawny owl | Greenmantle Sea | Woodland isle | common | real | medium, crate | 3 | day |
| 17 | `badger` | European badger | Greenmantle Sea | Woodland isle | uncommon | real | medium, crate | 4 | day |
| 18 | `roe_fawn` | Roe deer fawn | Greenmantle Sea | Woodland isle | uncommon | real | medium, crate | 4 | shade_at_noon |
| 19 | `lanternwing` | Lanternwing moth | Greenmantle Sea | Woodland isle | rare | invented | small, basket | 5 | late_dark |
| 20 | `hollowhorn` | Hollowhorn | Greenmantle Sea | Woodland isle | legendary | invented | huge, on_site | 7 | shade_at_noon |
| 21 | `mallard` | Mallard | Greenmantle Sea | Reedmarsh flats | common | real | small, basket | 2 | dusk |
| 22 | `grey_heron` | Grey heron | Greenmantle Sea | Reedmarsh flats | common | real | medium, crate | 3 | dusk |
| 23 | `water_vole` | Water vole | Greenmantle Sea | Reedmarsh flats | common | real | small, basket | 2 | dusk |
| 24 | `bittern` | Eurasian bittern | Greenmantle Sea | Reedmarsh flats | uncommon | real | medium, crate | 4 | shade_at_noon |
| 25 | `pond_turtle` | European pond turtle | Greenmantle Sea | Reedmarsh flats | uncommon | real | small, basket | 4 | early_nights |
| 26 | `kettle_newt` | Kettle newt | Greenmantle Sea | Reedmarsh flats | rare | invented | small, basket | 5 | day |
| 27 | `mistwader` | Mistwader | Greenmantle Sea | Reedmarsh flats | legendary | invented | huge, guide | 7 | early_dawn |
| 28 | `green_turtle` | Green sea turtle | Sunspill Sea | Coral reef isles | uncommon | real | large, cart | 5 | dusk |
| 29 | `brown_pelican` | Brown pelican | Sunspill Sea | Coral reef isles | common | real | medium, crate | 3 | dusk |
| 30 | `hermit_crab` | Caribbean hermit crab | Sunspill Sea | Coral reef isles | common | real | small, basket | 2 | day |
| 31 | `red_footed_booby` | Red-footed booby | Sunspill Sea | Coral reef isles | common | real | medium, crate | 3 | dusk |
| 32 | `flying_fox` | Large flying fox | Sunspill Sea | Coral reef isles | uncommon | real | medium, crate | 4 | day |
| 33 | `sunsail_gecko` | Sunsail gecko | Sunspill Sea | Coral reef isles | rare | invented | small, basket | 5 | early_nights |
| 34 | `reefback` | Reefback | Sunspill Sea | Coral reef isles | legendary | invented | huge, on_site | 7 | dusk |
| 35 | `fennec` | Fennec fox | Sunspill Sea | Red badlands | common | real | small, basket | 3 | day |
| 36 | `desert_tortoise` | Desert tortoise | Sunspill Sea | Red badlands | uncommon | real | medium, crate | 5 | early_nights |
| 37 | `roadrunner` | Greater roadrunner | Sunspill Sea | Red badlands | common | real | small, basket | 2 | dusk |
| 38 | `camel_calf` | Dromedary calf | Sunspill Sea | Red badlands | uncommon | real | large, guide | 5 | dusk |
| 39 | `burrowing_owl` | Burrowing owl | Sunspill Sea | Red badlands | common | real | small, basket | 3 | shade_at_noon |
| 40 | `sandglass_beetle` | Sandglass beetle | Sunspill Sea | Red badlands | rare | invented | small, basket | 5 | early_dawn |
| 41 | `sundial_tortoise` | Sundial tortoise | Sunspill Sea | Red badlands | legendary | invented | huge, lure | 7 | early_nights |
| 42 | `marmot` | Alpine marmot | Frostcrown Sea | High peaks | common | real | medium, crate | 3 | early_nights |
| 43 | `ibex_kid` | Alpine ibex kid | Frostcrown Sea | High peaks | uncommon | real | medium, crate | 4 | dusk |
| 44 | `golden_eagle` | Golden eagle | Frostcrown Sea | High peaks | uncommon | real | large, cart | 5 | dusk |
| 45 | `chough` | Alpine chough | Frostcrown Sea | High peaks | common | real | small, basket | 2 | dusk |
| 46 | `mountain_hare` | Mountain hare | Frostcrown Sea | High peaks | common | real | medium, crate | 3 | shade_at_noon |
| 47 | `cragling` | Whistling cragling | Frostcrown Sea | High peaks | rare | invented | small, basket | 5 | early_nights |
| 48 | `starmane` | Starmane | Frostcrown Sea | High peaks | legendary | invented | huge, guide | 7 | late_dark |
| 49 | `bar_headed_goose` | Bar-headed goose | The Skyreach | Sky islands | uncommon | real | medium, crate | 4 | dusk |
| 50 | `cloudgrazer` | Cloudgrazer | The Skyreach | Sky islands | rare | invented | large, guide | 6 | dusk |
| 51 | `driftbell` | Driftbell | The Skyreach | Sky islands | rare | invented | small, basket | 5 | day |
| 52 | `sparkfinch` | Sparkfinch | The Skyreach | Sky islands | rare | invented | small, basket | 5 | early_dawn |
| 53 | `kitefox` | Kitefox | The Skyreach | Sky islands | rare | invented | medium, crate | 6 | shade_at_noon |
| 54 | `rainsnail` | Rainsnail | The Skyreach | Sky islands | rare | invented | small, basket | 5 | dusk |
| 55 | `windloom_ray` | Windloom ray | The Skyreach | Sky islands | legendary | invented | huge, lure | 7 | early_dawn |
| 56 | `dawn_heron` | Dawn heron | The Skyreach | Sky islands | legendary | invented | large, stretcher | 6 | early_dawn |

Totals: 56 creatures. 37 real, 19 invented. Common 20, uncommon 17, rare 12, legendary 7.

## Enclosure settings this catalogue needs

Each need names a station (`setting`) and an option on it (`value`), the same way the game's `species_db.gd` does since milestone 2. Food options go on the food crate, shelter options on the nook, bath and water options on the basin, and bedtime schedules on the lamp. Today the game has: food crate fish, insects, berries; nook none, burrow, leaves; basin empty, fresh, sea; lamp bright, dusk, day. Options marked 'in the game now' already exist; the rest are new. Food is given at a feeding station, one food type per creature.

### Food (17)

| Setting | What it is | Used by | Note |
| - | - | - | - |
| `fish` | Small fish such as sand eels, sprats and minnows. | 6 | in the game now (`fish`, shown as sand eels) |
| `whole_fish` | Bigger whole fish such as herring and mackerel. | 5 |  |
| `shellfish` | Mussels and small crabs. | 1 |  |
| `sea_greens` | Seagrass and seaweed. | 2 |  |
| `scraps` | Shore scraps: bits of fish and seaweed. | 2 |  |
| `grain` | Grain and dry seeds. | 4 |  |
| `nuts` | Hazelnuts, pine seeds, acorns and beech nuts. | 2 |  |
| `fresh_greens` | Fresh grass, leaves, shoots and flowers. | 6 |  |
| `berries` | Ripe fruit and berries. | 4 | in the game now (`berries`) |
| `insects` | Beetles, crickets, mealworms and small flying insects. | 9 | in the game now (`insects`, shown as beetles and worms) |
| `worms_grubs` | Earthworms, grubs and snails. | 3 |  |
| `small_prey` | Mice, voles and rabbit, for hunters. | 3 |  |
| `milk_bottle` | A warm milk bottle, for young ones. | 3 |  |
| `lichen` | Rock lichen scraped from the crags. | 2 |  |
| `night_nectar` | Nectar from flowers that open at night (invented). | 1 |  |
| `cloud_moss` | Silvery moss from where clouds brush the rock (invented). | 1 |  |
| `sky_plankton` | Sparkling specks that drift on warm air (invented). | 2 |  |

### Shelter (14)

| Setting | What it is | Used by | Note |
| - | - | - | - |
| `burrow` | A dark underground nook. | 8 | in the game now (`burrow`) |
| `rock_ledge` | A high, narrow ledge to perch or nest on. | 5 |  |
| `rock_den` | A rocky den, crack or shady overhang. | 5 |  |
| `tree_hollow` | A snug hole in a tree, also used as a bat crevice. | 4 |  |
| `high_branch` | A tall branch to roost or hang from. | 6 |  |
| `leaves` | A deep heap of dry or damp leaves. | 2 | in the game now (`leaves`) |
| `tall_cover` | A screen of tall reeds, grass, bracken or thorny scrub. | 7 |  |
| `ground_nest` | A shallow ground nest lined with grass and down. | 2 |  |
| `sand_haulout` | A patch of sand or sandbar to rest on out of the water. | 3 |  |
| `roof_eaves` | A sheltered roof spot under the eaves. | 3 |  |
| `basking_rock` | A warm stone under a heat lamp. | 4 |  |
| `boiler_nook` | A warm nook by the ship's boiler pipes. | 2 |  |
| `spare_shells` | A tray of spare shells and bell caps to move into. | 2 |  |
| `cloud_canopy` | A canopy that holds a small cloud of mist (invented, needs a cloud machine). | 3 |  |

### Bath and water (8)

| Setting | What it is | Used by | Note |
| - | - | - | - |
| `sea` | Basin filled with seawater. | 7 | in the game now (`sea`) |
| `fresh` | Basin filled with fresh water (also used for wading). | 15 | in the game now (`fresh`) |
| `pool_sea` | A deep seawater pool to swim in. | 3 |  |
| `shallow_dish` | A shallow water dish to drink from (need label Water). | 8 |  |
| `dust_bath` | A tray of fine dust or sand to roll in. | 7 |  |
| `mud_wallow` | A pool of cool mud. | 2 |  |
| `mist_spray` | A mister that keeps the space damp, like rain, dew or fog. | 11 |  |
| `snow_bank` | A cold bank of snow to roll and lie on. | 3 |  |

### Bedtime schedules (6)

| Setting | What it is | Used by | Note |
| - | - | - | - |
| `dusk` | Day creatures. Dim from 18:00 to 06:00. | 24 | in the game now (`dusk`) |
| `day` | Night creatures. Dark and quiet from 06:00 to 18:00. | 11 | in the game now (`day`, dim by day) |
| `shade_at_noon` | Dawn and dusk creatures. Quiet from 11:00 to 16:00 and from 00:00 to 04:00. | 8 |  |
| `early_nights` | Sun lovers that cool down early. Dim from 16:00 to 08:00. | 6 |  |
| `late_dark` | Deep-night creatures. Fully dark from 22:00 to 04:00, quiet by day. | 2 |  |
| `early_dawn` | Dawn creatures. Light from 04:00, quiet from 15:00. | 5 |  |

## Sea 1: Hearthwater Sea

_Cool grey-green home waters of cliffs, fishing towns and rock pools. Where Pelicarn is based and every crew member starts. Open from the start._

### Northern sea cliffs

_Windy grassy cliffs, rock pools and a little fishing jetty. Puffin Isle in the game is the first island here, where every new crew member starts._

#### 1. Atlantic puffin (`puffin`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 3
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** hurt wing
- **Found by:** Scattered feathers, small webbed tracks in the sand and a distress call that gets louder as you get close to the rock pools.
- **Archive description:** A small seabird with a bright, striped beak. Lives on grassy sea cliffs and dives for fish.
- **Known at start:** food
- **Locals' story:** Old Maren the fisher remembers the puffins bobbing by the far rocks and flying home all at once at dusk.
- **Gets along with:** `eider`, `kittiwake`

```gdscript
"puffin": {
	"name": "Atlantic puffin",
	"scene": "res://scenes/props/injured_puffin.tscn",
	"intro": "A small seabird with a bright, striped beak. Lives on grassy sea cliffs and dives for fish.",
	"rarity": "common",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 3,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fish",
			"archive": "Favourite food: sand eels. Feed it once a day.",
			"clue": "",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Shelters in a dark burrow. Build it a burrow nook.",
			"clue": "Burrows dug into the grassy slope, lined with dry grass. Puffins shelter underground.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Bathes in seawater to keep its feathers waterproof. Fill its basin with seawater.",
			"clue": "Puffins bob and splash in the sea by the rocks, keeping their feathers waterproof.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles down at dusk. Dim the lamp at dusk.",
			"clue": "At dusk the puffins all fly home to their burrows at once and go quiet.",
			"known_at_start": false,
		},
	},
},
```

#### 2. Common eider (`eider`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** oiled feathers, tangled in fishing line
- **Found by:** Soft grey down caught on the rocks and a low, cooing ah-ooo call from along the tideline.
- **Archive description:** A big, calm sea duck famous for its soft down. Dives for mussels along rocky shores.
- **Known at start:** food
- **Gets along with:** `puffin`

```gdscript
"eider": {
	"name": "Common eider",
	"scene": "res://scenes/creatures/eider.tscn",
	"intro": "A big, calm sea duck famous for its soft down. Dives for mussels along rocky shores.",
	"rarity": "common",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "shellfish",
			"archive": "Favourite food: mussels. Feed it once a day.",
			"clue": "Empty mussel shells piled on the rocks where the eider come ashore at low tide.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "ground_nest",
			"archive": "Nests on the ground in a hollow lined with soft down. Give it a down-lined ground nest.",
			"clue": "Shallow hollows among the grass above the beach, lined with soft grey down. Eider nest on the ground.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Dives and washes in seawater. Fill its basin with seawater.",
			"clue": "A raft of eider bobs together in the bay, ducking under and shaking off to wash.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "As the light fades, around 18:00, the eider gather close on the calm water and tuck their heads in.",
			"known_at_start": false,
		},
	},
},
```

#### 3. Black-legged kittiwake (`kittiwake`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** tangled in netting, worn out after a storm
- **Found by:** A thin kitti-waake call from the foot of the cliff and a small white feather floating in a rock pool.
- **Archive description:** A gentle little gull with black legs and a soft yellow beak. Nests in noisy groups on sheer cliffs.
- **Known at start:** food
- **Gets along with:** `puffin`

```gdscript
"kittiwake": {
	"name": "Black-legged kittiwake",
	"scene": "res://scenes/creatures/kittiwake.tscn",
	"intro": "A gentle little gull with black legs and a soft yellow beak. Nests in noisy groups on sheer cliffs.",
	"rarity": "common",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fish",
			"archive": "Favourite food: sprats and sand eels. Feed it once a day.",
			"clue": "Kittiwakes dip to the surface out at sea, picking up little silver fish.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_ledge",
			"archive": "Nests on a narrow cliff ledge. Give it a high rock ledge.",
			"clue": "Tiny nests of mud and seaweed stuck to the narrowest ledges of the sheer cliff.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Bathes in fresh water to clean the salt off. Fill its basin with fresh water.",
			"clue": "Kittiwakes gather where the stream runs across the beach, splashing in the fresh water.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles on its ledge at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the cliff goes quiet and the kittiwakes sit tight on their ledges, heads tucked in.",
			"known_at_start": false,
		},
	},
},
```

#### 4. Grey seal pup (`grey_seal`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** large, stretcher
- **Care days:** 5
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** separated from its mother in a storm, netting caught round its neck
- **Found by:** Long drag marks in the sand and a wailing cry, almost like a child, from the far cove.
- **Archive description:** A young seal with big dark eyes and a speckled coat. Grey seals rest on quiet beaches and hunt fish at sea.
- **Known at start:** none

```gdscript
"grey_seal": {
	"name": "Grey seal pup",
	"scene": "res://scenes/creatures/grey_seal.tscn",
	"intro": "A young seal with big dark eyes and a speckled coat. Grey seals rest on quiet beaches and hunt fish at sea.",
	"rarity": "uncommon",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 5,
	"size": "large",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "whole_fish",
			"archive": "Favourite food: herring. Feed it once a day.",
			"clue": "Seals surface in the bay with a fish, then roll and dive again.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "sand_haulout",
			"archive": "Rests hauled out on a quiet beach. Give it a sandy haul-out spot.",
			"clue": "Smooth, seal-shaped dents in the sand of the quiet cove, where seals haul out to rest.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "pool_sea",
			"archive": "Swims every day to stay comfortable. Give it a deep seawater pool.",
			"clue": "Seals swim and roll in the deep water off the cove, with only their heads showing.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Sleeps through the night. Keep its space dim and quiet in the evening.",
			"clue": "After sunset the seals in the cove lie still on the sand and snort softly in their sleep.",
			"known_at_start": false,
		},
	},
},
```

#### 5. Eurasian otter (`otter`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** cut paw, thin and tired after a stormy week
- **Found by:** Webbed paw prints, a smelly spraint mark on a flat rock and a high, squeaky whistle from the stream mouth.
- **Archive description:** A sleek, playful swimmer with a thick brown coat. Fishes along the coast and in streams.
- **Known at start:** none

```gdscript
"otter": {
	"name": "Eurasian otter",
	"scene": "res://scenes/creatures/otter.tscn",
	"intro": "A sleek, playful swimmer with a thick brown coat. Fishes along the coast and in streams.",
	"rarity": "uncommon",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "whole_fish",
			"archive": "Favourite food: fish such as small herring. Feed it once a day.",
			"clue": "Fish bones and scales left on a flat rock by the stream mouth, an otter's dinner table.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_den",
			"archive": "Rests in a snug den among rocks. Give it a rocky den.",
			"clue": "A hollow between big boulders above the tideline, with a smooth, well-used entrance. An otter holt.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Rinses the salt from its fur in fresh water every day. Fill its basin with fresh water.",
			"clue": "A little freshwater pool where the stream meets the shore, its banks flattened by wet paw prints.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "Otters play in the stream mouth at dawn and dusk. In the middle of the day, from 11:00 to 16:00, the holt is silent.",
			"known_at_start": false,
		},
	},
},
```

#### 6. Northern gannet (`gannet`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** tangled in old netting, hurt wing
- **Found by:** A long white feather with a black tip on the cliff path and a harsh, rattling call from below.
- **Archive description:** A big white seabird with a golden head and dagger beak. Dives into the sea from high up to catch fish.
- **Known at start:** none

```gdscript
"gannet": {
	"name": "Northern gannet",
	"scene": "res://scenes/creatures/gannet.tscn",
	"intro": "A big white seabird with a golden head and dagger beak. Dives into the sea from high up to catch fish.",
	"rarity": "uncommon",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "whole_fish",
			"archive": "Favourite food: mackerel. Feed it once a day.",
			"clue": "Gannets fold their wings and plunge into the sea in a splash, coming up with a fish.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_ledge",
			"archive": "Nests on wide cliff ledges. Give it a high rock ledge.",
			"clue": "The top of the stack is white with gannets, each pair on its own bit of ledge.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Washes on the sea after diving. Fill its basin with seawater.",
			"clue": "After a dive the gannets sit on the water, dipping their heads and preening.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the gannets stop diving and crowd back onto the stack, settling down for the night.",
			"known_at_start": false,
		},
	},
},
```

#### 7. Bellshell crab (`bellshell_crab`)
- **Sea:** Hearthwater Sea · **Region:** Northern sea cliffs · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** lost its bell in a storm, stuck in a bottle
- **Found by:** A faint ting-ting from under the jetty, like a tiny bell, and little scratch marks leading to a cracked old bell.
- **Archive description:** A shy shore crab that lives in old brass bells and horn mouthpieces washed up from ships. It rings softly when startled.
- **Known at start:** none
- **Locals' story:** Old Maren: When the fog rolls in you can hear little bells under the jetty. My grandad said it's the crabs calling each other home.
- **Gets along with:** `hermit_crab`

```gdscript
"bellshell_crab": {
	"name": "Bellshell crab",
	"scene": "res://scenes/creatures/bellshell_crab.tscn",
	"intro": "A shy shore crab that lives in old brass bells and horn mouthpieces washed up from ships. It rings softly when startled.",
	"rarity": "rare",
	"ocean": "hearthwater",
	"region": "northern_cliffs",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "scraps",
			"archive": "Eats washed-up scraps of fish and seaweed. Leave it a small dish of shore scraps each day.",
			"clue": "Crabs pick over the line of seaweed and fish bits left by the high tide.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "spare_shells",
			"archive": "Moves into a bigger bell or shell as it grows. Give it a tray of spare shells and bell caps.",
			"clue": "A heap of old thimbles, bottle caps and brass bits under the jetty, some with crabs tucked inside.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Keeps its gills damp in seawater. Fill its basin with seawater.",
			"clue": "The crabs climb down into the rock pools every few hours and sit in the water.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Comes out at night. Keep its space dark and quiet from 06:00 to 18:00.",
			"clue": "Only after dark, from 20:00, the jetty fills with little tinkling crabs. By day they stay hidden.",
			"known_at_start": false,
		},
	},
},
```

### Harbour town

_A busy brick-and-brass port of rooftops, chimneys, back gardens and docks, full of town wildlife._

#### 8. Herring gull (`herring_gull`)
- **Sea:** Hearthwater Sea · **Region:** Harbour town · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** tangled in fishing line, sore foot
- **Found by:** Loud laughing calls from the dock and a gull standing on one leg on a stack of crates, not flying off.
- **Archive description:** A big, bold gull with a grey back and a red spot on its beak. At home on beaches and rooftops alike.
- **Known at start:** food
- **Gets along with:** `pigeon`

```gdscript
"herring_gull": {
	"name": "Herring gull",
	"scene": "res://scenes/creatures/herring_gull.tscn",
	"intro": "A big, bold gull with a grey back and a red spot on its beak. At home on beaches and rooftops alike.",
	"rarity": "common",
	"ocean": "hearthwater",
	"region": "harbour_town",
	"care_days": 2,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "scraps",
			"archive": "Eats almost anything, but stays healthiest on fish and shore scraps. Feed it once a day.",
			"clue": "Gulls squabble over fish scraps by the fishmonger's stall on the quay.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "roof_eaves",
			"archive": "Nests on rooftops. Give it a sheltered roof spot under the eaves.",
			"clue": "Messy nests of grass and string on the flat roofs and chimney tops above the harbour.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Bathes in fresh water. Fill its basin with fresh water.",
			"clue": "Gulls splash and flap in the fountain on the square, then preen on its rim.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the gulls line up along the warehouse roofs and quieten down.",
			"known_at_start": false,
		},
	},
},
```

#### 9. Feral pigeon (`pigeon`)
- **Sea:** Hearthwater Sea · **Region:** Harbour town · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** string tangled round its toes
- **Found by:** A pigeon hopping awkwardly by the bakery, with a scrap of string trailing from one foot.
- **Archive description:** The town's own pigeon, in greys, whites and rusty browns. Lives on buildings and eats seeds and grain.
- **Known at start:** food, shelter
- **Gets along with:** `herring_gull`

```gdscript
"pigeon": {
	"name": "Feral pigeon",
	"scene": "res://scenes/creatures/pigeon.tscn",
	"intro": "The town's own pigeon, in greys, whites and rusty browns. Lives on buildings and eats seeds and grain.",
	"rarity": "common",
	"ocean": "hearthwater",
	"region": "harbour_town",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "grain",
			"archive": "Favourite food: grain and seeds. Feed it once a day.",
			"clue": "Pigeons crowd round the grain spilled by the mill's loading door.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "roof_eaves",
			"archive": "Roosts on ledges under the eaves. Give it a sheltered roof spot.",
			"clue": "Rows of pigeons tucked on the ledges under the town hall's eaves.",
			"known_at_start": true,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Loves a bath in fresh water. Fill its basin with fresh water.",
			"clue": "Pigeons hop into a rain puddle, fluff up and splash with one wing raised.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk every pigeon in the square flies up under the eaves and goes still.",
			"known_at_start": false,
		},
	},
},
```

#### 10. Red fox cub (`fox_cub`)
- **Sea:** Hearthwater Sea · **Region:** Harbour town · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** caught in garden netting, lost young
- **Found by:** Small dog-like prints under a garden shed and a high yelping call at dusk.
- **Archive description:** A fluffy, curious young fox with a bright tail tip. Town foxes live in gardens and quiet corners.
- **Known at start:** food

```gdscript
"fox_cub": {
	"name": "Red fox cub",
	"scene": "res://scenes/creatures/fox_cub.tscn",
	"intro": "A fluffy, curious young fox with a bright tail tip. Town foxes live in gardens and quiet corners.",
	"rarity": "common",
	"ocean": "hearthwater",
	"region": "harbour_town",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "small_prey",
			"archive": "Favourite food: mice, with a little fruit. Feed it once a day.",
			"clue": "Fallen apples nibbled in the orchard, and fox prints round the compost heap.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Sleeps in a den underground. Build it a burrow nook.",
			"clue": "A sandy hole dug under the old shed, with cub-sized prints all round it.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Drinks from garden puddles. Give it a shallow water dish.",
			"clue": "A bird bath in the back garden, with muddy fox prints on its stone rim.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "The cubs tumble out to play at dawn and dusk, and doze in the shed's shade at midday.",
			"known_at_start": false,
		},
	},
},
```

#### 11. Common pipistrelle (`pipistrelle`)
- **Sea:** Hearthwater Sea · **Region:** Harbour town · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 4
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** found on the ground, too tired to fly
- **Found by:** A tiny furry thing clinging low on a wall by a doorway, squeaking faintly.
- **Archive description:** A tiny bat, small enough to fit in a matchbox. Catches midges in the air at dusk.
- **Known at start:** none

```gdscript
"pipistrelle": {
	"name": "Common pipistrelle",
	"scene": "res://scenes/creatures/pipistrelle.tscn",
	"intro": "A tiny bat, small enough to fit in a matchbox. Catches midges in the air at dusk.",
	"rarity": "uncommon",
	"ocean": "hearthwater",
	"region": "harbour_town",
	"care_days": 4,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Eats tiny flying insects. Give it a dish of small insects each day.",
			"clue": "Clouds of midges dance over the canal at dusk, and tiny bats zip through them.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tree_hollow",
			"archive": "Squeezes into narrow cracks to sleep. Give it a snug tree hollow.",
			"clue": "Tiny dark droppings under a narrow gap beside the roof tiles of the old warehouse.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Drinks by skimming still water. Give it a shallow water dish.",
			"clue": "Bats dip down to touch the still water of the canal basin, again and again.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Sleeps through the day. Keep its space dark from 06:00 to 18:00.",
			"clue": "Just after sunset, around 18:30, tiny bats pour out one by one from the gap under the warehouse roof.",
			"known_at_start": false,
		},
	},
},
```

#### 12. Common swift (`swift`)
- **Sea:** Hearthwater Sea · **Region:** Harbour town · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 4
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** grounded after a storm and unable to take off from flat ground
- **Found by:** A sooty, sickle-winged bird flat on the cobbles, and thin screams from the sky above.
- **Archive description:** A dark, sickle-winged bird that lives almost its whole life in the air. Can't take off from flat ground.
- **Known at start:** none

```gdscript
"swift": {
	"name": "Common swift",
	"scene": "res://scenes/creatures/swift.tscn",
	"intro": "A dark, sickle-winged bird that lives almost its whole life in the air. Can't take off from flat ground.",
	"rarity": "uncommon",
	"ocean": "hearthwater",
	"region": "harbour_town",
	"care_days": 4,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Eats flying insects. Give it a dish of small insects each day.",
			"clue": "Swifts race low over the rooftops, snapping up insects in the warm air.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "roof_eaves",
			"archive": "Nests in gaps under the eaves. Give it a sheltered roof spot.",
			"clue": "Swifts shoot straight into a narrow gap under the eaves of the chapel roof.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Bathes by flying through rain. Mist its feathers lightly each day.",
			"clue": "When a shower passes, the swifts fly up into the rain instead of hiding from it.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the swifts scream round the rooftops in a gang, then vanish under the eaves.",
			"known_at_start": false,
		},
	},
},
```

#### 13. Cogmouse (`cogmouse`)
- **Sea:** Hearthwater Sea · **Region:** Harbour town · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** tail pinched in a clock gear
- **Found by:** A line of tiny brass screws laid neatly along the clockmaker's window, and a tick-tick-tick from inside a broken clock.
- **Archive description:** A tiny mouse with brass-coloured fur and big round ears. Nests inside old clocks and tidies loose screws.
- **Known at start:** none
- **Locals' story:** The clockmaker: My clocks lose their screws at night and get them back by morning, all sorted by size. Somebody tidies up in there.

```gdscript
"cogmouse": {
	"name": "Cogmouse",
	"scene": "res://scenes/creatures/cogmouse.tscn",
	"intro": "A tiny mouse with brass-coloured fur and big round ears. Nests inside old clocks and tidies loose screws.",
	"rarity": "rare",
	"ocean": "hearthwater",
	"region": "harbour_town",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "grain",
			"archive": "Eats seeds and crumbs. Leave it a small dish of grain each day.",
			"clue": "Seed husks tucked behind the bakery's flour sacks, all stacked in a tidy pile.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "boiler_nook",
			"archive": "Likes a warm, ticking spot. Put it in a nook by the boiler pipes.",
			"clue": "A nest of cotton thread inside the warm back of the steam clock on the square.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Cleans its fur by rolling in fine dust. Give it a dust bath.",
			"clue": "Little round hollows in the sawdust on the clockmaker's floor, rolled smooth.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Comes out at night. Keep its space dark and quiet from 06:00 to 18:00.",
			"clue": "Only after the shop shuts, from 20:00, the ticking moves from clock to clock.",
			"known_at_start": false,
		},
	},
},
```

## Sea 2: Greenmantle Sea

_A mild, misty sea of wooded islands, rivers and wide marshes, often wrapped in soft fog. Past the Mistbank, a wall of thick fog. Needs the fog lantern on the beak and a little reputation from the first rescues._

### Woodland isle

_Green islands of oak and birch woods, mossy streams, ponds and bracken glades. Bramble Isle in the game, with Tobias the beekeeper, is the first island here._

#### 14. Red squirrel (`red_squirrel`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 3
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** fell from a tree in strong wind, sprained paw
- **Found by:** Chewed pine cones scattered under a tall pine and an angry chattering from the ground.
- **Archive description:** A small rusty-red squirrel with tufted ears. Lives in pine and mixed woods and stores nuts for later.
- **Known at start:** food
- **Gets along with:** `hedgehog`

```gdscript
"red_squirrel": {
	"name": "Red squirrel",
	"scene": "res://scenes/creatures/red_squirrel.tscn",
	"intro": "A small rusty-red squirrel with tufted ears. Lives in pine and mixed woods and stores nuts for later.",
	"rarity": "common",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 3,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "nuts",
			"archive": "Favourite food: hazelnuts and pine seeds. Feed it once a day.",
			"clue": "Cracked hazelnut shells in a neat pile on a mossy stump, split cleanly in half.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tree_hollow",
			"archive": "Sleeps in a snug drey or tree hole high up. Give it a tree hollow.",
			"clue": "A round ball of twigs and moss high in a pine, and a tree hole in an old oak stuffed with moss.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Drinks from small pools of rainwater. Give it a shallow water dish.",
			"clue": "Rainwater pooled in the hollow of a fallen log, with tiny paw prints on the wet moss around it.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles in its drey before dusk. Keep its space dim in the evening.",
			"clue": "By 18:00 the squirrels have all gone up into their dreys and the treetops are still.",
			"known_at_start": false,
		},
	},
},
```

#### 15. European hedgehog (`hedgehog`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 3
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** tangled in an old fence net, cold and tired
- **Found by:** Tiny hand-shaped prints in the mud and loud snuffling from under the brambles.
- **Archive description:** A small, spiny mammal of hedges and woodland edges. Only one record: a sighting on Bramble Isle.
- **Known at start:** none
- **Locals' story:** Tobias the beekeeper on Bramble Isle hears something snuffling round his hives at night, and finds beetle shells by the rotten log in the morning.
- **Gets along with:** `red_squirrel`

```gdscript
"hedgehog": {
	"name": "European hedgehog",
	"scene": "res://scenes/props/injured_hedgehog.tscn",
	"intro": "A small, spiny mammal of hedges and woodland edges. Only one record: a sighting on Bramble Isle.",
	"rarity": "uncommon",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 3,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Eats beetles and worms. Feed it once a day.",
			"clue": "Beetle shells and snuffle marks all around the rotten log. Something has been feasting here.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "leaves",
			"archive": "Nests in piles of dry leaves. Give it a leaf pile.",
			"clue": "Flattened, still-warm leaf piles under the bushes. Something small sleeps in here.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "fresh",
			"archive": "Drinks fresh water. Fill its basin with fresh water.",
			"clue": "Tiny tracks lead down to the edge of the pond and back.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Sleeps by day and wakes at night. Dim the lamp by day.",
			"clue": "In the dark, a hedgehog snuffles past, hunting beetles. They sleep all day and come out at night.",
			"known_at_start": false,
		},
	},
},
```

#### 16. Tawny owl (`tawny_owl`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** hurt wing after a windy night, a fledgling out of its nest
- **Found by:** Grey pellets of fur under an old oak, a fluffy brown feather and a soft hiss from the ferns.
- **Archive description:** A round, brown woodland owl with big dark eyes. Hunts mice and voles at night.
- **Known at start:** food

```gdscript
"tawny_owl": {
	"name": "Tawny owl",
	"scene": "res://scenes/creatures/tawny_owl.tscn",
	"intro": "A round, brown woodland owl with big dark eyes. Hunts mice and voles at night.",
	"rarity": "common",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "small_prey",
			"archive": "Favourite food: mice and voles. Feed it once a day.",
			"clue": "Owl pellets full of mouse fur gathered under one favourite branch.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tree_hollow",
			"archive": "Roosts in a tree hole by day. Give it a tree hollow.",
			"clue": "A big hole in the old oak, with a few soft feathers stuck on the bark around it.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Bathes now and then in shallow water. Give it a shallow dish.",
			"clue": "Wing marks and a damp feather beside a shallow puddle in the glade.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Sleeps through the day. Keep its space dark from 06:00 to 18:00.",
			"clue": "After dark, from 21:00, a hoo-hoo call drifts through the wood and another owl answers ke-wick.",
			"known_at_start": false,
		},
	},
},
```

#### 17. European badger (`badger`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** leg caught in old wire, sore and tired
- **Found by:** Broad five-toed prints, a worn path under the fence and a low grumbling sound from the bushes.
- **Archive description:** A sturdy, striped-faced digger that lives in family groups in big underground setts.
- **Known at start:** none

```gdscript
"badger": {
	"name": "European badger",
	"scene": "res://scenes/creatures/badger.tscn",
	"intro": "A sturdy, striped-faced digger that lives in family groups in big underground setts.",
	"rarity": "uncommon",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "worms_grubs",
			"archive": "Favourite food: earthworms. Feed it once a day.",
			"clue": "Patches of lawn scuffed up in the glade where something dug for worms in the night.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Sleeps underground on fresh bedding. Build it a burrow nook with dry grass.",
			"clue": "A big hole in the bank with piles of dry grass and bracken dragged inside. A badger sett.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Drinks at a quiet pool. Give it a shallow water dish.",
			"clue": "A muddy drinking spot at the stream, covered in broad five-toed prints.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Sleeps through the day. Keep its space dark from 06:00 to 18:00.",
			"clue": "Just after dark, around 20:00, striped faces poke out of the sett and sniff the air.",
			"known_at_start": false,
		},
	},
},
```

#### 18. Roe deer fawn (`roe_fawn`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** lost young after its mother was startled, small cut on its leg
- **Found by:** A thin, high peeping bleat from the bracken and tiny pointed hoof prints by a broken fence. Only a fawn that is truly hurt needs rescuing.
- **Archive description:** A spotted baby deer with big ears. Roe deer mothers hide their fawns in long grass and come back to feed them.
- **Known at start:** none

```gdscript
"roe_fawn": {
	"name": "Roe deer fawn",
	"scene": "res://scenes/creatures/roe_fawn.tscn",
	"intro": "A spotted baby deer with big ears. Roe deer mothers hide their fawns in long grass and come back to feed them.",
	"rarity": "uncommon",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "milk_bottle",
			"archive": "Still drinks milk. Give it a warm milk bottle each day.",
			"clue": "A doe stands at the edge of the glade, calling softly, as if looking for a little one to feed.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Hides lying still in long grass or bracken. Give it tall cover to tuck into.",
			"clue": "Flattened little beds in the bracken, just the size of a curled-up fawn.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Drinks from a quiet stream. Give it a shallow water dish.",
			"clue": "Small pointed hoof prints at the edge of the stream where the water is still.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "Deer come out to graze the glade at dawn and dusk. From 11:00 to 16:00 they lie hidden.",
			"known_at_start": false,
		},
	},
},
```

#### 19. Lanternwing moth (`lanternwing`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** deep night; wakes 22:00, settles 04:00
- **Injury types:** wing dust rubbed off on a lantern glass, dazed
- **Found by:** A soft amber glow bobbing low between the trees after dark and glittering dust on a fern.
- **Archive description:** A large, furry moth whose wings glow amber like a ship's lantern. Drawn to warm brass lamps.
- **Known at start:** none
- **Locals' story:** The woodcutter: On still nights the woods fill with little lamps. My mother said never to leave a lantern burning in the glade, or they come to visit.

```gdscript
"lanternwing": {
	"name": "Lanternwing moth",
	"scene": "res://scenes/creatures/lanternwing.tscn",
	"intro": "A large, furry moth whose wings glow amber like a ship's lantern. Drawn to warm brass lamps.",
	"rarity": "rare",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "night_nectar",
			"archive": "Drinks nectar from flowers that open at night. Give it a dish of night nectar.",
			"clue": "Pale flowers in the glade that only open after dark, from 21:00, with glowing dust on their petals.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tree_hollow",
			"archive": "Rests in a dark tree hole by day, its glow switched off. Give it a tree hollow.",
			"clue": "Inside a hollow birch, a row of grey moths hangs still, their wings folded and dark.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Sips dew from leaves. Mist its space lightly each day.",
			"clue": "At first light the moths sip the dew drops beaded along the ferns.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "late_dark",
			"archive": "Wakes late at night. Keep its space fully dark from 22:00 to 04:00 and quiet by day.",
			"clue": "The glade only starts to glow at 22:00, and the last lights go out before 04:00.",
			"known_at_start": false,
		},
	},
},
```

#### 20. Hollowhorn (`hollowhorn`)
- **Sea:** Greenmantle Sea · **Region:** Woodland isle · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** huge, on_site
- **Care days:** 7
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** antlers tangled in old ship's rigging caught in the treetops, very tired
- **Found by:** Acorns gone from under every oak, hoof prints as big as plates filled with moss, and branches bent high above the path.
- **Archive description:** No archive entry. Woodland stories tell of a stag so old that small trees grow from its antlers.
- **Known at start:** none
- **Locals' story:** The woodcutter: When the acorns vanish overnight from the old oak, Hollowhorn has passed by. It drinks where the stream turns to mud.

```gdscript
"hollowhorn": {
	"name": "Hollowhorn",
	"scene": "res://scenes/creatures/hollowhorn.tscn",
	"intro": "No archive entry. Woodland stories tell of a stag so old that small trees grow from its antlers.",
	"rarity": "legendary",
	"ocean": "greenmantle",
	"region": "woodland_isle",
	"care_days": 7,
	"size": "huge",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "nuts",
			"archive": "Feeds on acorns and beech nuts. Leave a big heap of nuts each day.",
			"clue": "Every acorn under the great oak is gone, and the ground is pressed flat by huge hooves.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Rests deep in tall bracken. Give it plenty of tall cover.",
			"clue": "A wide hollow in the bracken, as big as a cart, where something huge lay down.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mud_wallow",
			"archive": "Rolls in cool mud. Give it a mud wallow.",
			"clue": "A churned-up mud pool where the stream spreads out, with moss caught on the bank.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Moves at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "At dusk, around 19:00, birds rise all at once from the far trees as something big walks under them.",
			"known_at_start": false,
		},
	},
},
```

### Reedmarsh flats

_Wide reedbeds, slow channels and soft mudflats, misty at dawn, with warm springs at the far edge._

#### 21. Mallard (`mallard`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** fishing line wrapped round a leg
- **Found by:** Loud, cross quacking from the reeds and a feather with a shiny blue patch floating in the channel.
- **Archive description:** A familiar dabbling duck. Males have a glossy green head. Feeds on seeds, plants and small water creatures.
- **Known at start:** food
- **Gets along with:** `water_vole`, `pond_turtle`

```gdscript
"mallard": {
	"name": "Mallard",
	"scene": "res://scenes/creatures/mallard.tscn",
	"intro": "A familiar dabbling duck. Males have a glossy green head. Feeds on seeds, plants and small water creatures.",
	"rarity": "common",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "grain",
			"archive": "Favourite food: grain and seeds. Feed it once a day, and never bread.",
			"clue": "Ducks upending in the shallows, tails in the air, nibbling seeds and weed from the bottom.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Rests tucked into reeds. Give it tall cover.",
			"clue": "A grassy nest bowl hidden at the base of the reeds, lined with a few downy feathers.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Splashes and preens in fresh water. Fill its basin with fresh water.",
			"clue": "Mallards splash, dip and flap in the channel, then preen on the bank.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the ducks paddle to the middle of the pool and doze in a quiet group.",
			"known_at_start": false,
		},
	},
},
```

#### 22. Grey heron (`grey_heron`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** fishing line tangled round its legs
- **Found by:** A harsh fraank call and long, three-toed prints pressed deep in the mud.
- **Archive description:** A tall, patient grey bird with a dagger beak. Stands still in shallow water waiting for fish.
- **Known at start:** food
- **Gets along with:** `mistwader`, `dawn_heron`

```gdscript
"grey_heron": {
	"name": "Grey heron",
	"scene": "res://scenes/creatures/grey_heron.tscn",
	"intro": "A tall, patient grey bird with a dagger beak. Stands still in shallow water waiting for fish.",
	"rarity": "common",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "whole_fish",
			"archive": "Favourite food: fish such as roach and eels. Feed it once a day.",
			"clue": "A heron stands frozen in the shallows, then stabs down and comes up with a fish.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "high_branch",
			"archive": "Roosts and nests high in tall trees. Give it a high branch.",
			"clue": "Big, untidy stick nests at the tops of the trees at the marsh edge. A heronry.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Wading", "setting": "basin", "value": "fresh",
			"archive": "Wades in shallow fresh water. Fill its basin with fresh water.",
			"clue": "Herons wade knee-deep in the slow channels, moving one careful step at a time.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the herons fly slowly to the tall trees and stand hunched and still.",
			"known_at_start": false,
		},
	},
},
```

#### 23. Water vole (`water_vole`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** flooded out of its burrow, cold and tired
- **Found by:** A plop in the water, tiny prints on the mud and neatly nibbled reed stems.
- **Archive description:** A round-faced little swimmer with a chocolate-brown coat. Lives in burrows in soft riverbanks.
- **Known at start:** food
- **Gets along with:** `mallard`

```gdscript
"water_vole": {
	"name": "Water vole",
	"scene": "res://scenes/creatures/water_vole.tscn",
	"intro": "A round-faced little swimmer with a chocolate-brown coat. Lives in burrows in soft riverbanks.",
	"rarity": "common",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fresh_greens",
			"archive": "Favourite food: fresh grasses and reed shoots. Feed it once a day.",
			"clue": "Little piles of grass stems by the water, each one cut off at a sharp slant.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Lives in a burrow in the bank. Build it a burrow nook.",
			"clue": "Small round holes in the steep bank just above the water, with a neat lawn nibbled round them.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Swims every day. Fill its basin with fresh water.",
			"clue": "A vole paddles across the channel with just its nose above the water.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Busy by day and settles at night. Keep its space dim in the evening.",
			"clue": "By dusk the bank goes quiet. The voles are tucked up in their burrows.",
			"known_at_start": false,
		},
	},
},
```

#### 24. Eurasian bittern (`bittern`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** weak after a cold snap, hurt wing
- **Found by:** A deep boom, like someone blowing over a giant bottle, and a striped brown feather caught in the reeds.
- **Archive description:** A shy, streaky brown heron that hides in reedbeds by pointing its beak to the sky.
- **Known at start:** none

```gdscript
"bittern": {
	"name": "Eurasian bittern",
	"scene": "res://scenes/creatures/bittern.tscn",
	"intro": "A shy, streaky brown heron that hides in reedbeds by pointing its beak to the sky.",
	"rarity": "uncommon",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fish",
			"archive": "Favourite food: small fish and eels. Feed it once a day.",
			"clue": "Tiny fish flick in the clear channels deep inside the reedbed.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Hides deep in thick reeds. Give it tall cover.",
			"clue": "A flattened platform of reeds deep in the reedbed, hidden from every side.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Wading", "setting": "basin", "value": "fresh",
			"archive": "Wades in shallow fresh water. Fill its basin with fresh water.",
			"clue": "Narrow footprints lead along the muddy edge of a shallow channel in the reeds.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "The booming starts at dawn and again at dusk. In the middle of the day the reeds are silent.",
			"known_at_start": false,
		},
	},
},
```

#### 25. European pond turtle (`pond_turtle`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 4
- **Active / bedtime:** warm hours of the day; settles at 16:00, wakes 08:00
- **Injury types:** scraped shell after a tumble into a ditch
- **Found by:** Small clawed prints leading from the channel and a turtle wedged under a fallen log.
- **Archive description:** A dark, freckled turtle that lives in quiet, weedy ponds and loves to sunbathe.
- **Known at start:** none
- **Gets along with:** `mallard`

```gdscript
"pond_turtle": {
	"name": "European pond turtle",
	"scene": "res://scenes/creatures/pond_turtle.tscn",
	"intro": "A dark, freckled turtle that lives in quiet, weedy ponds and loves to sunbathe.",
	"rarity": "uncommon",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 4,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "worms_grubs",
			"archive": "Favourite food: worms, snails and water insects. Feed it once a day.",
			"clue": "Turtles nose along the muddy bottom of the shallows, snapping up snails.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "basking_rock",
			"archive": "Warms up on a sunny spot every morning. Give it a warm basking rock.",
			"clue": "On sunny mornings a row of turtles lines up on a half-sunk log to warm up.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Swims in fresh water. Fill its basin with fresh water.",
			"clue": "The turtles slip off the log into the warm, shallow channel when you get close.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_nights",
			"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
			"clue": "By 16:00 the log is empty. The turtles have sunk into the soft mud to sleep.",
			"known_at_start": false,
		},
	},
},
```

#### 26. Kettle newt (`kettle_newt`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** strayed from its warm spring and got chilled
- **Found by:** A thin trail of steam over the cold mud, like a kettle left outside, and a soft peep.
- **Archive description:** A plump orange newt from the warm springs at the marsh edge. A thin wisp of steam rises from its back.
- **Known at start:** none
- **Locals' story:** The reed-cutter: Follow the steam on cold mornings, my dad used to say, and you'll find the kettles.

```gdscript
"kettle_newt": {
	"name": "Kettle newt",
	"scene": "res://scenes/creatures/kettle_newt.tscn",
	"intro": "A plump orange newt from the warm springs at the marsh edge. A thin wisp of steam rises from its back.",
	"rarity": "rare",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "worms_grubs",
			"archive": "Eats worms and tiny water insects. Leave it a dish of worms and grubs each day.",
			"clue": "Little worms wriggle in the warm mud right at the spring's edge.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "boiler_nook",
			"archive": "Needs warmth to stay well. Put it in a warm nook by the boiler pipes.",
			"clue": "Newts curled on flat stones beside the spring, where the ground is warm to the touch.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Its skin must stay damp. Mist its space with warm water each day.",
			"clue": "Steam drifts over the spring all day and the newts' skin glistens wet with it.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Comes out at night. Keep its space dark and quiet from 06:00 to 18:00.",
			"clue": "Only after dark, from 20:00, little wisps of steam move across the mud. The newts are out hunting.",
			"known_at_start": false,
		},
	},
},
```

#### 27. Mistwader (`mistwader`)
- **Sea:** Greenmantle Sea · **Region:** Reedmarsh flats · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** huge, guide
- **Care days:** 7
- **Active / bedtime:** dawn; wakes 04:00, settles 15:00
- **Injury types:** leg tangled in an old mooring chain, very tired
- **Found by:** Footprints as wide as a plate set far apart in the mud, which start and stop for no reason, and a low hum in the fog at dawn.
- **Archive description:** No archive entry. Marsh folk tell of a tall, pale wader with shaggy grey fur that only walks when the fog is thick.
- **Known at start:** none
- **Locals' story:** The reed-cutter: It only walks when the fog can hide it. Go out at first light, before the sun burns the mist away.
- **Gets along with:** `grey_heron`

```gdscript
"mistwader": {
	"name": "Mistwader",
	"scene": "res://scenes/creatures/mistwader.tscn",
	"intro": "No archive entry. Marsh folk tell of a tall, pale wader with shaggy grey fur that only walks when the fog is thick.",
	"rarity": "legendary",
	"ocean": "greenmantle",
	"region": "reed_marsh",
	"care_days": 7,
	"size": "huge",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fish",
			"archive": "Feeds on small fish from the shallows. Leave it a big dish of small fish each day.",
			"clue": "At dawn the fish in the shallow pools scatter in rings around something tall that you can't quite see.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Rests among the tallest reeds. Give it plenty of tall cover.",
			"clue": "A path pushed through reeds taller than you, ending in a wide, trampled resting place.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Needs cool fog around it. Keep its space misted all day.",
			"clue": "Where the fog lies thickest over the pools, the reeds are bent and beaded with water.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_dawn",
			"archive": "Wakes before sunrise. Keep its space light from 04:00 and quiet after 15:00.",
			"clue": "The humming starts in the fog at 04:00 and fades as the mist burns off in the afternoon.",
			"known_at_start": false,
		},
	},
},
```

## Sea 3: Sunspill Sea

_Warm southern waters of coral lagoons and red desert coasts under a big hot sky. Across the Stillwater, a windless belt where sails hang limp. Needs the steam boiler so the propellers can push through._

### Coral reef isles

_Warm turquoise lagoons, white sand, palm groves and coral shallows under a big tropical sky._

#### 28. Green sea turtle (`green_turtle`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** large, cart
- **Care days:** 5
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** flippers tangled in a drifting ghost net
- **Found by:** Wide flipper tracks across the beach that end at a tangle of old fishing net.
- **Archive description:** A big, gentle sea turtle with a smooth shell. Grazes on seagrass in warm, shallow water.
- **Known at start:** none

```gdscript
"green_turtle": {
	"name": "Green sea turtle",
	"scene": "res://scenes/creatures/green_turtle.tscn",
	"intro": "A big, gentle sea turtle with a smooth shell. Grazes on seagrass in warm, shallow water.",
	"rarity": "uncommon",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 5,
	"size": "large",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "sea_greens",
			"archive": "Favourite food: seagrass and seaweed. Feed it once a day.",
			"clue": "Bare patches in the seagrass meadow, grazed short like a lawn.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "sand_haulout",
			"archive": "Rests on warm sand in the sun. Give it a sandy haul-out spot.",
			"clue": "Big, flat dents in the sand of a quiet beach, where turtles come up to bask.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "pool_sea",
			"archive": "Swims every day. Give it a deep seawater pool.",
			"clue": "Turtles glide slowly over the reef, coming up now and then for a breath.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Rests through the night. Keep its space dim in the evening.",
			"clue": "At dusk the turtles drift down under the coral ledges and stay still till morning.",
			"known_at_start": false,
		},
	},
},
```

#### 29. Brown pelican (`brown_pelican`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** fishing line caught round its pouch
- **Found by:** A huge grey-brown feather on the jetty and a pelican sitting hunched on the sand, not flying away.
- **Archive description:** A big seabird with a stretchy throat pouch. Dives for fish. The crew are always glad to see one.
- **Known at start:** food
- **Gets along with:** `red_footed_booby`

```gdscript
"brown_pelican": {
	"name": "Brown pelican",
	"scene": "res://scenes/creatures/brown_pelican.tscn",
	"intro": "A big seabird with a stretchy throat pouch. Dives for fish. The crew are always glad to see one.",
	"rarity": "common",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "whole_fish",
			"archive": "Favourite food: small oily fish. Feed it once a day.",
			"clue": "Pelicans dive bill-first into the shoals, then tip the water out of their pouches.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "high_branch",
			"archive": "Roosts on high branches. Give it a high branch.",
			"clue": "Pelicans perched in a row on the mangrove tops, wings half open to dry.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Bathes in seawater. Fill its basin with seawater.",
			"clue": "Pelicans dip and splash in the lagoon, then shake their heads hard.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the pelicans glide in low lines to the mangroves and settle for the night.",
			"known_at_start": false,
		},
	},
},
```

#### 30. Caribbean hermit crab (`hermit_crab`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** lost its shell, too small for the one it found
- **Found by:** Little dragging tracks in the sand that end at a crab with no shell, hiding under a palm leaf.
- **Archive description:** A land crab with one big purple claw. Carries a borrowed shell and swaps it for a bigger one as it grows.
- **Known at start:** food
- **Gets along with:** `bellshell_crab`

```gdscript
"hermit_crab": {
	"name": "Caribbean hermit crab",
	"scene": "res://scenes/creatures/hermit_crab.tscn",
	"intro": "A land crab with one big purple claw. Carries a borrowed shell and swaps it for a bigger one as it grows.",
	"rarity": "common",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "berries",
			"archive": "Favourite food: fallen fruit. Feed it once a day.",
			"clue": "Hermit crabs crowd round a fallen mango under the palms.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "spare_shells",
			"archive": "Needs a bigger shell to move into. Give it a tray of spare shells.",
			"clue": "A line of crabs waiting by an empty shell, each trying it on in turn.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Dips in seawater to keep its gills damp. Fill its basin with seawater.",
			"clue": "Crabs wander down to the tideline and sit in the shallow wash of the waves.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Comes out at night. Keep its space dark and quiet from 06:00 to 18:00.",
			"clue": "After dark, from 20:00, the whole beach clicks and rustles with crabs.",
			"known_at_start": false,
		},
	},
},
```

#### 31. Red-footed booby (`red_footed_booby`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** worn out after a storm, tangled in line
- **Found by:** A loud squawk from the bushes and a brown feather snagged high in a shrub, with bright red feet just visible.
- **Archive description:** A seabird with bright red feet and a pale blue beak. Unlike most boobies, it nests in trees.
- **Known at start:** food
- **Gets along with:** `brown_pelican`

```gdscript
"red_footed_booby": {
	"name": "Red-footed booby",
	"scene": "res://scenes/creatures/red_footed_booby.tscn",
	"intro": "A seabird with bright red feet and a pale blue beak. Unlike most boobies, it nests in trees.",
	"rarity": "common",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fish",
			"archive": "Favourite food: flying fish and squid. Feed it once a day.",
			"clue": "Boobies follow the shoals of flying fish, diving as they skip over the waves.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "high_branch",
			"archive": "Nests and roosts in trees. Give it a high branch.",
			"clue": "Stick nests in the low trees behind the beach, each with a red-footed bird on top.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "sea",
			"archive": "Bathes in seawater. Fill its basin with seawater.",
			"clue": "Boobies sit on the lagoon, ducking their heads and splashing their wings.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the boobies come home from sea and crowd into the trees.",
			"known_at_start": false,
		},
	},
},
```

#### 32. Large flying fox (`flying_fox`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** caught in fruit-tree netting
- **Found by:** Half-eaten mangoes under a tree, and a big bat flapping in the net over the fruit garden.
- **Archive description:** A big fruit bat with a fox-like face and wide leathery wings. Eats ripe fruit and spreads seeds.
- **Known at start:** none

```gdscript
"flying_fox": {
	"name": "Large flying fox",
	"scene": "res://scenes/creatures/flying_fox.tscn",
	"intro": "A big fruit bat with a fox-like face and wide leathery wings. Eats ripe fruit and spreads seeds.",
	"rarity": "uncommon",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "berries",
			"archive": "Favourite food: ripe figs and mangoes. Feed it once a day.",
			"clue": "Chewed pulp of figs and mango dropped under the fruit trees each morning.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "high_branch",
			"archive": "Hangs upside down from high branches. Give it a high branch.",
			"clue": "A noisy colony hanging from the tallest trees, wrapped in their wings.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Dips into fresh water to drink and cool off. Fill its basin with fresh water.",
			"clue": "At dusk the bats swoop low over the river and dip their bellies in the water.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Sleeps through the day. Keep its space dark from 06:00 to 18:00.",
			"clue": "At 18:00 the colony stirs and streams out over the island to the fruit trees.",
			"known_at_start": false,
		},
	},
},
```

#### 33. Sunsail gecko (`sunsail_gecko`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** warm hours of the day; settles at 16:00, wakes 08:00
- **Injury types:** blown off course by a gust, tired and cold
- **Found by:** A tiny sail-shaped shadow fluttering at the foot of a palm, and sticky little toe prints on the lighthouse glass.
- **Archive description:** A bright green gecko with a fan-shaped crest like a little sail. Glides from palm to palm on sea breezes.
- **Known at start:** none
- **Locals' story:** The lighthouse keeper: When the wind turns, the palms get these little green kites in them. They come down to the warm stones at noon.

```gdscript
"sunsail_gecko": {
	"name": "Sunsail gecko",
	"scene": "res://scenes/creatures/sunsail_gecko.tscn",
	"intro": "A bright green gecko with a fan-shaped crest like a little sail. Glides from palm to palm on sea breezes.",
	"rarity": "rare",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Eats small insects. Leave it a dish of insects each day.",
			"clue": "Geckos snap at the moths that gather round the lighthouse lamp.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "basking_rock",
			"archive": "Warms up on sunny stone. Give it a warm basking rock.",
			"clue": "Geckos spread their sails flat on the hot stones of the old sea wall at noon.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Licks drops of dew. Mist its space each morning.",
			"clue": "At dawn the geckos lick dew drops off the palm fronds.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_nights",
			"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
			"clue": "As the stones cool, around 16:00, the geckos fold their sails and tuck into the palm crowns.",
			"known_at_start": false,
		},
	},
},
```

#### 34. Reefback (`reefback`)
- **Sea:** Sunspill Sea · **Region:** Coral reef isles · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** huge, on_site
- **Care days:** 7
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** flipper caught in an old anchor chain, very tired
- **Found by:** A new reef in the bay that is not on the chart, sea birds circling a patch of calm water, and a slow sound like a huge sigh at low tide.
- **Archive description:** No archive entry. Island stories tell of a turtle as big as a boat, with a living reef growing on its shell.
- **Known at start:** none
- **Locals' story:** An old islander: The reef in the bay moved last year. When the tide is lowest at dawn, you can hear it breathe.

```gdscript
"reefback": {
	"name": "Reefback",
	"scene": "res://scenes/creatures/reefback.tscn",
	"intro": "No archive entry. Island stories tell of a turtle as big as a boat, with a living reef growing on its shell.",
	"rarity": "legendary",
	"ocean": "sunspill",
	"region": "reef_isles",
	"care_days": 7,
	"size": "huge",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "sea_greens",
			"archive": "Grazes on seagrass meadows. Leave a big pile of sea greens each day.",
			"clue": "A whole seagrass meadow grazed bare overnight, in a wide path out to sea.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "sand_haulout",
			"archive": "Rests on a sandbar at low tide. Give it a wide sandy haul-out.",
			"clue": "A smooth, shell-shaped hollow in the sandbar, big enough to park the ship's boat in.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "pool_sea",
			"archive": "Must stay in deep seawater most of the day. Give it a deep seawater pool.",
			"clue": "Tiny fish dart in and out of the coral on the moving reef as it sinks back into the deep water.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Rests through the night. Keep its space dim in the evening.",
			"clue": "At dusk the moving reef settles in the bay and the sea birds land on it to roost.",
			"known_at_start": false,
		},
	},
},
```

### Red badlands

_Red rock canyons, dunes and dry scrub around an old mining town. Baking by day, cold at night._

#### 35. Fennec fox (`fennec`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 3
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** thorn in its paw, thirsty
- **Found by:** Tiny paw prints in the dune sand and two huge ears poking out from behind a rock.
- **Archive description:** A tiny desert fox with enormous ears that help it stay cool and hear insects under the sand.
- **Known at start:** food

```gdscript
"fennec": {
	"name": "Fennec fox",
	"scene": "res://scenes/creatures/fennec.tscn",
	"intro": "A tiny desert fox with enormous ears that help it stay cool and hear insects under the sand.",
	"rarity": "common",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 3,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Favourite food: beetles and crickets. Feed it once a day.",
			"clue": "Little dug-out pits in the sand where something hunted for beetles in the night.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Sleeps in a cool burrow by day. Build it a burrow nook.",
			"clue": "A sandy burrow under a bush, with several entrances and tiny prints at each one.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Cleans its fur by rolling in sand. Give it a dust bath.",
			"clue": "Rolled patches in the soft sand near the burrows, with a few pale hairs.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Sleeps through the hot day. Keep its space dark from 06:00 to 18:00.",
			"clue": "The dunes are still all day. After dark, from 19:00, little foxes trot out to hunt.",
			"known_at_start": false,
		},
	},
},
```

#### 36. Desert tortoise (`desert_tortoise`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 5
- **Active / bedtime:** warm hours of the day; settles at 16:00, wakes 08:00
- **Injury types:** flipped on its back, scraped shell, thirsty
- **Found by:** A long, scraped trail in the dust and a tortoise stuck upside down in a dry gully.
- **Archive description:** A slow, high-domed tortoise that digs burrows to escape the heat. Can go a long time without water.
- **Known at start:** none

```gdscript
"desert_tortoise": {
	"name": "Desert tortoise",
	"scene": "res://scenes/creatures/desert_tortoise.tscn",
	"intro": "A slow, high-domed tortoise that digs burrows to escape the heat. Can go a long time without water.",
	"rarity": "uncommon",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 5,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fresh_greens",
			"archive": "Favourite food: grasses, wildflowers and cactus pads. Feed it once a day.",
			"clue": "Wildflowers bitten off neatly at the same low height along the gully.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Digs a burrow to escape the heat. Build it a burrow nook.",
			"clue": "Half-moon shaped holes dug under the bushes, just the shape of a tortoise shell.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Soaks and drinks in shallow water after rain. Give it a shallow water dish.",
			"clue": "After rain, tortoises sit in shallow puddles in the rock, drinking for a long time.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_nights",
			"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
			"clue": "By 16:00 the tortoises have all crawled back into their burrows.",
			"known_at_start": false,
		},
	},
},
```

#### 37. Greater roadrunner (`roadrunner`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** tangled in old fence wire
- **Found by:** X-shaped footprints in the dust and a cooing call from a thorny bush.
- **Archive description:** A speedy, crested ground bird that prefers running to flying. Hunts insects and lizards.
- **Known at start:** food

```gdscript
"roadrunner": {
	"name": "Greater roadrunner",
	"scene": "res://scenes/creatures/roadrunner.tscn",
	"intro": "A speedy, crested ground bird that prefers running to flying. Hunts insects and lizards.",
	"rarity": "common",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Favourite food: grasshoppers and beetles. Feed it once a day.",
			"clue": "A roadrunner dashes along the track and snaps up a grasshopper on the run.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Nests low in thick, thorny scrub. Give it tall cover.",
			"clue": "A stick nest hidden deep in a thorny bush, just above the ground.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Cleans its feathers in dust. Give it a dust bath.",
			"clue": "Bowl-shaped dusty hollows by the track, with a few striped feathers in them.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the roadrunners hop up into the thorny scrub and go quiet.",
			"known_at_start": false,
		},
	},
},
```

#### 38. Dromedary calf (`camel_calf`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** large, guide
- **Care days:** 5
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** lost young after a sandstorm, sore feet
- **Found by:** Big, soft, round footprints that wander in circles and a loud, unhappy bawl from the dunes.
- **Archive description:** A gangly young one-humped camel with soft, woolly fur. Camels are built for long journeys across hot sand.
- **Known at start:** none

```gdscript
"camel_calf": {
	"name": "Dromedary calf",
	"scene": "res://scenes/creatures/camel_calf.tscn",
	"intro": "A gangly young one-humped camel with soft, woolly fur. Camels are built for long journeys across hot sand.",
	"rarity": "uncommon",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 5,
	"size": "large",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "milk_bottle",
			"archive": "Still drinks milk. Give it a big warm milk bottle each day.",
			"clue": "Camel mothers stand by the well with their calves, letting them feed.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_den",
			"archive": "Rests in the shade of rocks in the heat of the day. Give it a shady rocky den.",
			"clue": "Camels lying in the shade under a big rock overhang at midday.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Rolls in sand to clean its coat. Give it a dust bath.",
			"clue": "A wide, rolled-flat patch of sand with tufts of camel wool.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the camels fold their legs and settle down together by the well.",
			"known_at_start": false,
		},
	},
},
```

#### 39. Burrowing owl (`burrowing_owl`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 3
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** dazed after a sandstorm, sore wing
- **Found by:** A small owl standing on long legs beside a burrow, with one wing held low, and a quick, soft coo-coo.
- **Archive description:** A small, long-legged owl that lives in burrows in open, dry ground.
- **Known at start:** food

```gdscript
"burrowing_owl": {
	"name": "Burrowing owl",
	"scene": "res://scenes/creatures/burrowing_owl.tscn",
	"intro": "A small, long-legged owl that lives in burrows in open, dry ground.",
	"rarity": "common",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 3,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Favourite food: beetles and grasshoppers. Feed it once a day.",
			"clue": "Shiny beetle wing cases scattered round a burrow entrance.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Lives underground in an old burrow. Build it a burrow nook.",
			"clue": "An owl peeping out of an old burrow in the flat ground, then ducking back in.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Cleans its feathers in dust. Give it a dust bath.",
			"clue": "Small dusty scrapes beside the burrows, scattered with tiny feathers.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "The owls hunt at dawn and dusk. In the midday heat, from 11:00 to 16:00, they stay inside.",
			"known_at_start": false,
		},
	},
},
```

#### 40. Sandglass beetle (`sandglass_beetle`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** dawn; wakes 04:00, settles 15:00
- **Injury types:** stuck on its back, so its sand runs the wrong way
- **Found by:** A trail of tiny red sand grains in the dust and a soft trickling sound, like an egg timer.
- **Archive description:** A glossy beetle with a clear shell where a pinch of red sand trickles from end to end. It turns over every hour.
- **Known at start:** none
- **Locals' story:** The old prospector: You can set your watch by those beetles. They all flip over at the top of the hour.

```gdscript
"sandglass_beetle": {
	"name": "Sandglass beetle",
	"scene": "res://scenes/creatures/sandglass_beetle.tscn",
	"intro": "A glossy beetle with a clear shell where a pinch of red sand trickles from end to end. It turns over every hour.",
	"rarity": "rare",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "grain",
			"archive": "Eats dry seeds. Leave it a small dish of grain each day.",
			"clue": "Grass seeds gathered into tiny heaps at the foot of the rocks.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "basking_rock",
			"archive": "Warms up on sunny stone. Give it a warm basking rock.",
			"clue": "Beetles sitting in rows on the sunny side of a flat red rock.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Drinks the morning fog that gathers on its back. Mist its space at dawn.",
			"clue": "At dawn the beetles stand tail-up on the dune crest, and fog drops run down to their mouths.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_dawn",
			"archive": "Wakes before sunrise. Keep its space light from 04:00 and quiet after 15:00.",
			"clue": "The beetles climb the dunes at 04:00 to catch the fog, and dig in by 15:00.",
			"known_at_start": false,
		},
	},
},
```

#### 41. Sundial tortoise (`sundial_tortoise`)
- **Sea:** Sunspill Sea · **Region:** Red badlands · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** huge, lure
- **Care days:** 7
- **Active / bedtime:** warm hours of the day; settles at 16:00, wakes 08:00
- **Injury types:** shell ridge chipped by a rockfall, worn out after a long walk
- **Found by:** Ruts as wide as a cart in the canyon floor, every cactus stripped of its fruit, and a shadow on the cliff that moves like a clock hand.
- **Archive description:** No archive entry. The canyon town tells of a tortoise as big as a cart, whose shell ridges cast shadows that tell the hour.
- **Known at start:** none
- **Locals' story:** The old prospector: The town clock was first set by that tortoise, back when it passed through every hundred years.

```gdscript
"sundial_tortoise": {
	"name": "Sundial tortoise",
	"scene": "res://scenes/creatures/sundial_tortoise.tscn",
	"intro": "No archive entry. The canyon town tells of a tortoise as big as a cart, whose shell ridges cast shadows that tell the hour.",
	"rarity": "legendary",
	"ocean": "sunspill",
	"region": "badlands",
	"care_days": 7,
	"size": "huge",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "berries",
			"archive": "Loves cactus fruit. Leave a big pile of fruit each day.",
			"clue": "Every prickly pear along the canyon is gone, eaten clean, spines and all.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "basking_rock",
			"archive": "Basks in full sun. Give it a large warm basking rock.",
			"clue": "A huge flat rock at the canyon mouth, polished smooth by something heavy lying on it.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mud_wallow",
			"archive": "Soaks in mud after rain. Give it a mud wallow.",
			"clue": "A dried mud pool in the canyon floor, with a giant shell print in the middle.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_nights",
			"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
			"clue": "At 16:00 the shadow on the cliff stops moving and stays still until morning.",
			"known_at_start": false,
		},
	},
},
```

## Sea 4: Frostcrown Sea

_A cold, bright far sea where snowy mountain islands rise straight out of the water. Through the Ice Gate, a strait of drifting ice. Needs brass hull plating and a warm boiler room._

### High peaks

_Snowy summits, flower meadows and steep crags poking up above the clouds, with a goatherd's hut on the pass._

#### 42. Alpine marmot (`marmot`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** warm hours of the day; settles at 16:00, wakes 08:00
- **Injury types:** paw hurt in a small rockfall
- **Found by:** A sharp warning whistle from the rocks and a chubby, furry animal limping near a burrow.
- **Archive description:** A plump, sociable ground squirrel of mountain meadows. Families whistle to warn each other.
- **Known at start:** food
- **Gets along with:** `mountain_hare`

```gdscript
"marmot": {
	"name": "Alpine marmot",
	"scene": "res://scenes/creatures/marmot.tscn",
	"intro": "A plump, sociable ground squirrel of mountain meadows. Families whistle to warn each other.",
	"rarity": "common",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fresh_greens",
			"archive": "Favourite food: fresh grasses and meadow flowers. Feed it once a day.",
			"clue": "Marmots sit up in the meadow, munching flower heads held in their front paws.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "burrow",
			"archive": "Lives in a burrow. Build it a burrow nook.",
			"clue": "Round burrow holes among the boulders, with fresh soil and dry grass at the doorways.",
			"known_at_start": false,
		},
		"water": {
			"label": "Water", "setting": "basin", "value": "shallow_dish",
			"archive": "Drinks from snowmelt pools. Give it a shallow water dish.",
			"clue": "Marmots lapping at a clear little pool of snowmelt beside the path.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_nights",
			"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
			"clue": "By 16:00 the meadow is empty. The marmots have all gone underground.",
			"known_at_start": false,
		},
	},
},
```

#### 43. Alpine ibex kid (`ibex_kid`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** lost young after a rockfall, sore leg
- **Found by:** A small bleat echoing off the crags and tiny hoof prints that stop at a ledge.
- **Archive description:** A young wild mountain goat with soft fur. Ibex climb steep crags that no other animal can.
- **Known at start:** none

```gdscript
"ibex_kid": {
	"name": "Alpine ibex kid",
	"scene": "res://scenes/creatures/ibex_kid.tscn",
	"intro": "A young wild mountain goat with soft fur. Ibex climb steep crags that no other animal can.",
	"rarity": "uncommon",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "milk_bottle",
			"archive": "Still drinks milk. Give it a warm milk bottle each day.",
			"clue": "A nanny ibex calls from the crag, waiting for her little one to come and feed.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_ledge",
			"archive": "Rests on high, safe ledges. Give it a high rock ledge.",
			"clue": "Ibex lying on narrow ledges high on the cliff, far out of reach.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "snow_bank",
			"archive": "Cools off on snow in warm weather. Give it a snow bank.",
			"clue": "On warm afternoons the ibex climb up to the snow patches and lie down on them.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the ibex climb up to their sleeping ledges and lie down together.",
			"known_at_start": false,
		},
	},
},
```

#### 44. Golden eagle (`golden_eagle`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** large, cart
- **Care days:** 5
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** hurt wing in a storm, tangled in old wire
- **Found by:** A huge dark feather in the heather and a big bird sitting on the ground, too tired to take off.
- **Archive description:** A huge brown eagle with golden feathers on its neck. Soars over mountains on wide wings.
- **Known at start:** none

```gdscript
"golden_eagle": {
	"name": "Golden eagle",
	"scene": "res://scenes/creatures/golden_eagle.tscn",
	"intro": "A huge brown eagle with golden feathers on its neck. Soars over mountains on wide wings.",
	"rarity": "uncommon",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 5,
	"size": "large",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "small_prey",
			"archive": "Favourite food: rabbit and hare. Feed it once a day.",
			"clue": "An eagle circles high over the slopes where the rabbits graze.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_ledge",
			"archive": "Nests on a high crag. Give it a high rock ledge.",
			"clue": "A huge stick nest on a sheltered cliff ledge, with a view over the whole valley.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Bathes in streams. Fill its basin with fresh water.",
			"clue": "An eagle stands in a shallow stream, dipping and shaking its wings.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the eagle glides back to its crag and settles out of the wind.",
			"known_at_start": false,
		},
	},
},
```

#### 45. Alpine chough (`chough`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** common · **Real or invented:** real
- **Size / carry:** small, basket
- **Care days:** 2
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** hurt wing in a gust
- **Found by:** Playful whistling calls from the summit and a glossy black feather on the snow.
- **Archive description:** A glossy black crow with a yellow beak and red legs. Plays on mountain winds in noisy flocks.
- **Known at start:** food

```gdscript
"chough": {
	"name": "Alpine chough",
	"scene": "res://scenes/creatures/chough.tscn",
	"intro": "A glossy black crow with a yellow beak and red legs. Plays on mountain winds in noisy flocks.",
	"rarity": "common",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 2,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Favourite food: insects and berries. Feed it once a day.",
			"clue": "Choughs probe the meadow turf for grubs and beetles.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_ledge",
			"archive": "Roosts on cliff ledges. Give it a high rock ledge.",
			"clue": "A cliff face streaked white where the choughs roost on its ledges and in its cracks.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Bathes in fresh water. Fill its basin with fresh water.",
			"clue": "Choughs splash in a snowmelt puddle by the hut, one at a time.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the flock tumbles down into the crags with a last burst of calls.",
			"known_at_start": false,
		},
	},
},
```

#### 46. Mountain hare (`mountain_hare`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** common · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 3
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** hurt leg, caught in an old fence
- **Found by:** Big, wide-spaced hind prints in the snow and a hare crouched still by a broken fence.
- **Archive description:** A hare of high hills whose coat turns from brown to white in winter.
- **Known at start:** food
- **Gets along with:** `marmot`

```gdscript
"mountain_hare": {
	"name": "Mountain hare",
	"scene": "res://scenes/creatures/mountain_hare.tscn",
	"intro": "A hare of high hills whose coat turns from brown to white in winter.",
	"rarity": "common",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 3,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fresh_greens",
			"archive": "Favourite food: heather and grasses. Feed it once a day.",
			"clue": "Heather tips nibbled short all along the slope.",
			"known_at_start": true,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "tall_cover",
			"archive": "Rests in a shallow hollow in thick heather. Give it tall cover.",
			"clue": "A hare-shaped hollow pressed into the deep heather, still warm.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Cleans its fur by rolling in dry earth. Give it a dust bath.",
			"clue": "A bare, dusty patch on the slope with tufts of soft fur where hares have rolled.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "Hares come out to feed at dawn and dusk. From 11:00 to 16:00 they lie still in the heather.",
			"known_at_start": false,
		},
	},
},
```

#### 47. Whistling cragling (`cragling`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** warm hours of the day; settles at 16:00, wakes 08:00
- **Injury types:** squeezed out of its crack by frost, cold and tired
- **Found by:** A shrill, steam-like whistle from the scree whenever the wind changes, and tufts of grey fluff on the rocks.
- **Archive description:** A round, fluffy, rock-grey creature the size of a teapot, with a long snout. Whistles like a steam valve when the weather turns.
- **Known at start:** none
- **Locals' story:** The goatherd: When the crags start whistling, bring the goats down. There's a storm coming before supper.

```gdscript
"cragling": {
	"name": "Whistling cragling",
	"scene": "res://scenes/creatures/cragling.tscn",
	"intro": "A round, fluffy, rock-grey creature the size of a teapot, with a long snout. Whistles like a steam valve when the weather turns.",
	"rarity": "rare",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "lichen",
			"archive": "Eats rock lichen. Leave it a dish of lichen each day.",
			"clue": "Bare, scraped patches on the boulders where the orange lichen has been nibbled off.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_den",
			"archive": "Lives in narrow cracks in the rock. Give it a rocky den.",
			"clue": "Deep cracks in the boulders, the edges worn smooth and fluffy with grey hair.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "snow_bank",
			"archive": "Cleans its fur by rolling in fresh snow. Give it a snow bank.",
			"clue": "Little rolling marks in the fresh snow, with grey fluff left behind.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_nights",
			"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
			"clue": "The whistling stops by 16:00, when the sun leaves the scree and the rocks cool.",
			"known_at_start": false,
		},
	},
},
```

#### 48. Starmane (`starmane`)
- **Sea:** Frostcrown Sea · **Region:** High peaks · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** huge, guide
- **Care days:** 7
- **Active / bedtime:** deep night; wakes 22:00, settles 04:00
- **Injury types:** coat tangled in the ropes of a fallen weather balloon
- **Found by:** Long shimmering hairs caught on the rocks, huge round hoof prints in the snow, and a faint green glow on the ridge after 22:00.
- **Archive description:** No archive entry. A mountain legend of a huge, shaggy beast whose long coat shimmers green and violet on clear nights.
- **Known at start:** none
- **Locals' story:** The goatherd's gran: On the coldest clear night the peak glows. That's the Starmane, out grazing under the stars.

```gdscript
"starmane": {
	"name": "Starmane",
	"scene": "res://scenes/creatures/starmane.tscn",
	"intro": "No archive entry. A mountain legend of a huge, shaggy beast whose long coat shimmers green and violet on clear nights.",
	"rarity": "legendary",
	"ocean": "frostcrown",
	"region": "high_peaks",
	"care_days": 7,
	"size": "huge",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "lichen",
			"archive": "Grazes on lichen. Leave a big heap of lichen each day.",
			"clue": "Whole boulders scraped clean of lichen up on the ridge, as if by a giant tongue.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_den",
			"archive": "Rests under a rock overhang. Give it a rocky den.",
			"clue": "A deep overhang under the summit, its floor matted with long, glittering hair.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "snow_bank",
			"archive": "Rolls in fresh snow to clean its coat. Give it a snow bank.",
			"clue": "A huge rolled-flat patch in the snowfield, sparkling with loose hairs.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "late_dark",
			"archive": "Wakes late at night. Keep its space fully dark from 22:00 to 04:00 and quiet by day.",
			"clue": "The glow on the ridge only appears after 22:00 and is gone before 04:00.",
			"known_at_start": false,
		},
	},
},
```

## Sea 5: The Skyreach

_The open sky above all the seas, where islands float among the clouds. Up through the Cloudwall, a towering storm front. Needs a bigger gasbag and storm sails to climb above the weather._

### Sky islands

_Floating islands of meadow and stone high above the sea, linked by waterfalls, rope bridges and drifting clouds._

#### 49. Bar-headed goose (`bar_headed_goose`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** uncommon · **Real or invented:** real
- **Size / carry:** medium, crate
- **Care days:** 4
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** exhausted after a very high crossing, hurt wing
- **Found by:** A honking from the meadow below the waterfall and a pale grey feather with a dark bar on the grass.
- **Archive description:** A pale goose with two dark bars on its head. Flies higher than almost any other bird.
- **Known at start:** none

```gdscript
"bar_headed_goose": {
	"name": "Bar-headed goose",
	"scene": "res://scenes/creatures/bar_headed_goose.tscn",
	"intro": "A pale goose with two dark bars on its head. Flies higher than almost any other bird.",
	"rarity": "uncommon",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 4,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fresh_greens",
			"archive": "Favourite food: fresh grass and shoots. Feed it once a day.",
			"clue": "Short-cropped grass on the meadow, with geese grazing in a slow line.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "ground_nest",
			"archive": "Nests on the ground in a shallow scrape. Give it a ground nest.",
			"clue": "Shallow nests of grass and down on the little islands in the sky lake.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "fresh",
			"archive": "Bathes in fresh water. Fill its basin with fresh water.",
			"clue": "Geese wash and preen in the pool below the waterfall.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the geese gather on the lake shore and tuck their heads under their wings.",
			"known_at_start": false,
		},
	},
},
```

#### 50. Cloudgrazer (`cloudgrazer`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** large, guide
- **Care days:** 6
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** drifted too low, wool soaked and too heavy to float
- **Found by:** Clumps of soft white wool snagged on a rope bridge and a deep, gentle mooing from under a cloud bank.
- **Archive description:** A round, woolly grazing beast with little wing-shaped ears. It floats gently on the wind when its wool is dry.
- **Known at start:** none
- **Locals' story:** The bridge keeper: When the clouds come in low over the meadow, the grazers come with them. You can lead one anywhere with a handful of cloud moss.

```gdscript
"cloudgrazer": {
	"name": "Cloudgrazer",
	"scene": "res://scenes/creatures/cloudgrazer.tscn",
	"intro": "A round, woolly grazing beast with little wing-shaped ears. It floats gently on the wind when its wool is dry.",
	"rarity": "rare",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 6,
	"size": "large",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "cloud_moss",
			"archive": "Eats the damp moss that grows where clouds touch the rock. Leave it a pile of cloud moss each day.",
			"clue": "Silvery moss on the cliff edge where clouds brush past, nibbled down in patches.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "cloud_canopy",
			"archive": "Rests under a cloud. Give it a misty cloud canopy.",
			"clue": "Grazers dozing in a cloud bank caught on the island's edge, only their legs showing.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Keeps its wool soft with cloud mist. Mist its space each day.",
			"clue": "Grazers wander slowly through a passing cloud and come out damp and fluffy.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the grazers sink down onto the meadow and stop floating for the night.",
			"known_at_start": false,
		},
	},
},
```

#### 51. Driftbell (`driftbell`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** night; wakes at dusk (18:00), settles at dawn (06:00)
- **Injury types:** flattened after a cold night, too heavy to float
- **Found by:** A faint, glassy chime among the rocks and fine silky threads caught on the grass.
- **Archive description:** A see-through, bell-shaped creature that floats on warm air like a jellyfish of the sky, trailing silky threads.
- **Known at start:** none
- **Locals' story:** The bridge keeper: On a still night the air over the falls is full of little bells. Don't let them near a cold lamp, they shrink right up.

```gdscript
"driftbell": {
	"name": "Driftbell",
	"scene": "res://scenes/creatures/driftbell.tscn",
	"intro": "A see-through, bell-shaped creature that floats on warm air like a jellyfish of the sky, trailing silky threads.",
	"rarity": "rare",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "sky_plankton",
			"archive": "Catches tiny drifting specks in its threads. Leave it a dish of sky plankton each day.",
			"clue": "Sparkling specks drift on the warm air rising over the waterfall.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "cloud_canopy",
			"archive": "Rests inside soft cloud. Give it a misty cloud canopy.",
			"clue": "Driftbells hang still inside a small cloud caught under the island.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Must stay moist. Mist its space each day.",
			"clue": "Driftbells bob through the spray of the waterfall, then rise again glistening.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "day",
			"archive": "Comes out at night. Keep its space dark and quiet from 06:00 to 18:00.",
			"clue": "Only after dark, from 20:00, driftbells rise glowing from below the island's edge.",
			"known_at_start": false,
		},
	},
},
```

#### 52. Sparkfinch (`sparkfinch`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** dawn; wakes 04:00, settles 15:00
- **Injury types:** feathers frizzled after flying too close to a storm
- **Found by:** A tiny crackle like a struck match, a burnt-smelling copper feather and a chirp from the lightning rod.
- **Archive description:** A sparrow-sized finch with copper-tipped feathers that crackle with tiny sparks before a storm.
- **Known at start:** none
- **Locals' story:** The lighthouse keeper on the sky isle: If the finches spark at breakfast, take the washing in by lunch.

```gdscript
"sparkfinch": {
	"name": "Sparkfinch",
	"scene": "res://scenes/creatures/sparkfinch.tscn",
	"intro": "A sparrow-sized finch with copper-tipped feathers that crackle with tiny sparks before a storm.",
	"rarity": "rare",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "berries",
			"archive": "Eats small berries. Leave it a dish of fruit each day.",
			"clue": "Bright red berries pecked from the bushes around the lighthouse.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "high_branch",
			"archive": "Perches high up. Give it a high branch.",
			"clue": "Finches lined up along the tallest branches and the brass lightning rod.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Bathes in light rain. Mist its feathers lightly each day.",
			"clue": "When a shower passes, the finches fluff up and shake in the rain.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_dawn",
			"archive": "Wakes before sunrise. Keep its space light from 04:00 and quiet after 15:00.",
			"clue": "The finches start crackling at 04:00 and settle in the branches by 15:00.",
			"known_at_start": false,
		},
	},
},
```

#### 53. Kitefox (`kitefox`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** medium, crate
- **Care days:** 6
- **Active / bedtime:** dawn and dusk; rests 11:00 to 16:00 and 00:00 to 04:00
- **Injury types:** glide skin snagged on a rope bridge, sore shoulder
- **Found by:** Fox prints that stop at a cliff edge, a tuft of russet fur on a bridge rope and a yip from far across the gap.
- **Archive description:** A slim fox with soft skin folds from wrist to ankle. Glides between sky islands like a kite, steering with its tail.
- **Known at start:** none
- **Locals' story:** The bridge keeper: I've seen foxes cross the gap without the bridge. They jump at dusk when the wind is just right.

```gdscript
"kitefox": {
	"name": "Kitefox",
	"scene": "res://scenes/creatures/kitefox.tscn",
	"intro": "A slim fox with soft skin folds from wrist to ankle. Glides between sky islands like a kite, steering with its tail.",
	"rarity": "rare",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 6,
	"size": "medium",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "insects",
			"archive": "Hunts big moths and beetles. Leave it a dish of insects each day.",
			"clue": "Kitefoxes leap after big moths over the meadow at dusk.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "rock_den",
			"archive": "Sleeps in a rocky den near a cliff edge. Give it a rocky den.",
			"clue": "A den in the rocks right at the island's edge, with a smooth launching rock outside.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "dust_bath",
			"archive": "Rolls in dry dust to clean its fur. Give it a dust bath.",
			"clue": "A dusty hollow by the den, with tufts of russet fur.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
			"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
			"clue": "The foxes glide at dawn and dusk when the wind is gentle. At midday, from 11:00 to 16:00, they sleep.",
			"known_at_start": false,
		},
	},
},
```

#### 54. Rainsnail (`rainsnail`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** rare · **Real or invented:** invented
- **Size / carry:** small, basket
- **Care days:** 5
- **Active / bedtime:** day; settles at dusk (18:00), wakes 06:00
- **Injury types:** shell dried out and cloudy, stuck in a dry spot
- **Found by:** Silver trails across the rocks after a shower and a soft plink, like a drop falling into a glass.
- **Archive description:** A snail with a clear glass-like shell that fills with rainwater. Only comes out when it rains on the sky islands.
- **Known at start:** none
- **Locals' story:** The bridge keeper: You only see the glass snails when it rains. Look under the big leaves when the sun comes out.

```gdscript
"rainsnail": {
	"name": "Rainsnail",
	"scene": "res://scenes/creatures/rainsnail.tscn",
	"intro": "A snail with a clear glass-like shell that fills with rainwater. Only comes out when it rains on the sky islands.",
	"rarity": "rare",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 5,
	"size": "small",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fresh_greens",
			"archive": "Eats soft green leaves. Leave it a dish of fresh greens each day.",
			"clue": "Lacy holes nibbled in the big leaves by the waterfall.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "leaves",
			"archive": "Hides under damp leaves in dry weather. Give it a leaf pile.",
			"clue": "Snails sealed up under a heap of damp leaves when the sun comes out.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Needs rain to fill its shell. Mist its space each day.",
			"clue": "In the rain the snails' shells slowly fill up and shine like little lamps.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "dusk",
			"archive": "Settles at dusk. Keep its space dim in the evening.",
			"clue": "At dusk the snails stop and tuck into their shells on the undersides of leaves.",
			"known_at_start": false,
		},
	},
},
```

#### 55. Windloom ray (`windloom_ray`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** huge, lure
- **Care days:** 7
- **Active / bedtime:** dawn; wakes 04:00, settles 15:00
- **Injury types:** fin tangled in a torn airship sail
- **Found by:** A huge shadow passing over the island at dawn, scraps of torn sail on a crag, and a deep thrumming like a cello.
- **Archive description:** No archive entry. Sky sailors tell of a ray as wide as a ship that glides on the high winds and sings at dawn.
- **Known at start:** none
- **Locals' story:** The lighthouse keeper: It follows the plankton up at first light. Open your ship's mouth wide and fill it with sparkle, and it might just glide in.

```gdscript
"windloom_ray": {
	"name": "Windloom ray",
	"scene": "res://scenes/creatures/windloom_ray.tscn",
	"intro": "No archive entry. Sky sailors tell of a ray as wide as a ship that glides on the high winds and sings at dawn.",
	"rarity": "legendary",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 7,
	"size": "huge",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "sky_plankton",
			"archive": "Sifts drifting sky plankton. Leave a big tray of sky plankton each day.",
			"clue": "At dawn the sparkling specks rise in a great column off the island's edge.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "cloud_canopy",
			"archive": "Rests inside a cloud bank. Give it a large misty cloud canopy.",
			"clue": "A whole cloud bank hangs still below the island, stirred from inside by slow fins.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Bathing", "setting": "basin", "value": "mist_spray",
			"archive": "Keeps its fins damp in cloud. Mist its space each day.",
			"clue": "The ray dips through the waterfall spray and comes out shining.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_dawn",
			"archive": "Wakes before sunrise. Keep its space light from 04:00 and quiet after 15:00.",
			"clue": "The thrumming song starts at 04:00 and the shadow sinks into the clouds by 15:00.",
			"known_at_start": false,
		},
	},
},
```

#### 56. Dawn heron (`dawn_heron`)
- **Sea:** The Skyreach · **Region:** Sky islands · **Rarity:** legendary · **Real or invented:** invented
- **Size / carry:** large, stretcher
- **Care days:** 6
- **Active / bedtime:** dawn; wakes 04:00, settles 15:00
- **Injury types:** wing pinned under a fallen branch, tired
- **Found by:** A rose-gold glow on the highest island at sunrise, long thin footprints by the top pool, and a single shining feather.
- **Archive description:** No archive entry. A tall rose-gold heron whose feathers catch the first light so brightly it looks like a second sunrise.
- **Known at start:** none
- **Locals' story:** The bridge keeper's grandmother: Get up before the sun on the highest island and you'll see the sun rise twice.
- **Gets along with:** `grey_heron`

```gdscript
"dawn_heron": {
	"name": "Dawn heron",
	"scene": "res://scenes/creatures/dawn_heron.tscn",
	"intro": "No archive entry. A tall rose-gold heron whose feathers catch the first light so brightly it looks like a second sunrise.",
	"rarity": "legendary",
	"ocean": "skyreach",
	"region": "sky_islands",
	"care_days": 6,
	"size": "large",
	"needs": {
		"food": {
			"label": "Food", "setting": "food", "value": "fish",
			"archive": "Catches small fish in mountain pools. Leave it a dish of small fish each day.",
			"clue": "Silver fish dart in the clear pool at the top of the highest island.",
			"known_at_start": false,
		},
		"shelter": {
			"label": "Shelter", "setting": "nook", "value": "high_branch",
			"archive": "Roosts on a high branch. Give it a high branch.",
			"clue": "A bare old tree on the highest point, one branch worn smooth and dusted with gold.",
			"known_at_start": false,
		},
		"bath": {
			"label": "Wading", "setting": "basin", "value": "fresh",
			"archive": "Wades in clear fresh water. Fill its basin with fresh water.",
			"clue": "Long thin footprints in the shallows of the top pool, glowing faintly at dawn.",
			"known_at_start": false,
		},
		"bedtime": {
			"label": "Bedtime", "setting": "lamp", "value": "early_dawn",
			"archive": "Wakes before sunrise. Keep its space light from 04:00 and quiet after 15:00.",
			"clue": "The golden glow appears at 04:00, before sunrise, and fades by 15:00.",
			"known_at_start": false,
		},
	},
},
```

## Ideas for later

- **Companion needs.** Some creatures recover faster with a friend of the same kind or a `Gets along with` partner in the next enclosure, for example a lonely fox cub or a pair of kittiwakes.
- **Seasonal visitors.** Swifts, gannets and bar-headed geese only appear in some seasons, so the archive can note when to look for them.
- **Weather-only creatures.** Rainsnails in showers, sparkfinches before storms, the Mistwader in thick fog. A weather system would make these rescues feel special.
- **Baby and young rescues.** Young ones (fawn, ibex kid, camel calf, seal pup) could need feeding several times a day, and a reunion with a parent at release.
- **Field camps.** For on-site rescues like Hollowhorn and the Reefback, a small portable camp with its own stations, set up next to the creature.
- **Archive sketches.** Each confirmed need fills in part of a hand-drawn archive page, so a completed species page becomes a small reward.
- **Release follow-ups.** Released creatures might be seen again later with a family, or come to visit the ship.
- **Supply links.** Some foods (night nectar, cloud moss, lichen) could only be gathered in their home region, tying rescues to supply hauls.
