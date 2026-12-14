# Pelicarn achievements

Built 2026-12-13 (thread "Add achievements system"). Romke asked for the base now: at least 25 good achievements, 3 to 5 of them hidden; the rest can be added closer to launch. There are 39, 5 of them hidden. On 2026-12-14 the legends and island-mending work added 8 more, and the creature natures work 3, and ship upgrades 3 (53 in all, still 5 hidden).

## How it works

- The list is plain data in `game/scripts/data/achievements_db.gd`. The autoload `Achievements` (`game/scripts/autoload/achievements.gd`) keeps what you earned and shows a small "Achievement unlocked" card at the top right.
- Achievements belong to the player, not to a save slot (like on Steam). They are kept in `user://achievements.cfg` and stay when you start a new game.
- See them from the title screen or the pause menu: **Achievements**. Secret ones show as "Secret achievement" until earned. Counters show progress, for example "4 / 10".
- **Crew** achievements come from the shared save (notebook, releases, upgrades, rank). The host earns what the save already shows. A friend who joins earns them when the crew reaches the goal while they are playing, so joining a finished save doesn't hand out everything at once.
- **You** achievements are what you did yourself (catching, treating, gliding, the helm, islands you set foot on, salvage you reeled in). In co-op each player earns their own on their own machine.

## Steam later

Each achievement already has a Steam "API name" (the second column). When the game goes on Steam:

1. In Steamworks (Stats & Achievements), add each achievement with exactly that API name, its title and description below, and mark the secret ones as hidden.
2. Add the INT stats `STAT_SPECIES_FOUND`, `STAT_RELEASES`, `STAT_SALVAGE` and `STAT_ISLANDS` if you want Steam to show progress bars.
3. Add GodotSteam. `Achievements` already calls `setAchievement`, `setStatInt` and `storeStats` when it finds Steam, and re-sends everything earned at start.
4. Icons (64x64, earned and grey versions) are still to be made, by the art thread.

## The list

### Field notebook

| Achievement | How to get it | Who | Steam API name |
| - | - | - | - |
| First Page | Spot your first species and write it in the field notebook. | crew | `ACH_FIRST_PAGE` |
| Keen Eye | Discover 10 different species. | crew | `ACH_KEEN_EYE` |
| Halfway Through the Notebook | Discover half of all the species in the world. | crew | `ACH_HALFWAY_THERE` |
| Every Page Filled | Discover every species. The field notebook is complete! | crew | `ACH_EVERY_PAGE` |
| Stuff of Legends | Discover a legendary creature. | crew | `ACH_STUFF_OF_LEGENDS` |
| Charted Waters | Chart a sea: discover every creature that lives in it. | crew | `ACH_CHARTED_WATERS` |
| Master Cartographer | Chart all five seas. | crew | `ACH_MASTER_CARTOGRAPHER` |
| Nature Watcher | Quietly watch two wild animals groom each other, play or squabble. | you | `ACH_NATURE_WATCHER` |
| Ruffled Feathers | Watch two wild animals have a squabble. Someone always gives way. | you | `ACH_RUFFLED_FEATHERS` |
| On the Trail | Find all three signs of a legendary creature. | you | `ACH_ON_THE_TRAIL` |

### Rescue and care

| Achievement | How to get it | Who | Steam API name |
| - | - | - | - |
| Gently Does It | Catch your first hurt creature. | you | `ACH_GENTLY_DOES_IT` |
| Sweet Tooth | Toss a greedy patient the treat it has been begging for. | you | `ACH_SWEET_TOOTH` |
| Homeward Bound | Nurse a creature back to health and release it where it was found. | crew | `ACH_HOMEWARD_BOUND` |
| Second Nature | Release 10 creatures. | crew | `ACH_SECOND_NATURE` |
| Safe Harbour | Release 25 creatures. | crew | `ACH_SAFE_HARBOUR` |
| Every Kind of Creature | Release a creature of each of the eight families: hoppers, burrowers, runners, swimmers, climbers, shells, night folk and legends. | crew | `ACH_EVERY_KIND` |
| Rare Kindness | Release a rare creature. | crew | `ACH_RARE_KINDNESS` |
| Legend Returned | Release a legendary creature. | crew | `ACH_LEGEND_RETURNED` |
| Legend in Hand | Catch a legendary creature yourself. | you | `ACH_LEGEND_IN_HAND` |
| Unsnarled | Free a legendary creature caught in old wreckage. | crew | `ACH_UNSNARLED` |
| Old Storms Undone | Free all seven legendary creatures. | crew | `ACH_EVERY_LEGEND_FREE` |
| Steady Hands | Do perfect work at the treatment table. | you | `ACH_STEADY_HANDS` |
| Field Medic | Bandage, pull thorns and give medicine: do each treatment at least once. | you | `ACH_FIELD_MEDIC` |
| Full House | Have a patient in all three enclosures at once. | crew | `ACH_FULL_HOUSE` |

### Ship and crew

| Achievement | How to get it | Who | Steam API name |
| - | - | - | - |
| Shipwright | Build your first upgrade at Nell's workbench. | crew | `ACH_SHIPWRIGHT` |
| Fully Fitted | Build every upgrade and tool for the Pelicarn. | crew | `ACH_FULLY_FITTED` |
| Open Skies | Open the way into all five seas. | crew | `ACH_OPEN_SKIES` |
| Through the Weather | Fly the Pelicarn through a sea barrier for the first time. | crew | `ACH_THROUGH_THE_WEATHER` |
| Full Steam Ahead | Push the throttle past Full ahead to Full steam. | you | `ACH_FULL_STEAM` |
| Overnight Delivery | Wake up to a ship part Nell built for you overnight. | crew | `ACH_OVERNIGHT_DELIVERY` |
| Warden | Earn the rank of Warden. | crew | `ACH_WARDEN` |
| Legend of the Pelicarn | Earn the highest rank there is. | crew | `ACH_LEGEND_OF_THE_PELICARN` |
| Hands on the Wheel | Take the helm and fly the Pelicarn yourself. | you | `ACH_HANDS_ON_THE_WHEEL` |
| Smooth Landing | Dock at an island while you're at the helm. | you | `ACH_SMOOTH_LANDING` |
| Sky Scavenger | Reel 10 drifting salvage crates aboard with the winch. | you | `ACH_SKY_SCAVENGER` |
| Every Wild Thing | Find every creature and open every sea: the Pelicarn's journey is complete. | crew | `ACH_EVERY_WILD_THING` |

### Out and about

| Achievement | How to get it | Who | Steam API name |
| - | - | - | - |
| Island Hopper | Arrive at every island in the five seas. | you | `ACH_ISLAND_HOPPER` |
| Umbrella Weather | Open your steam umbrella and glide. | you | `ACH_UMBRELLA_WEATHER` |
| Riding the Breeze | Stay up on your umbrella for 30 seconds in one glide. | you | `ACH_RIDING_THE_BREEZE` |
| Up the Rope | Ride the winch line all the way up to the deck. | you | `ACH_UP_THE_ROPE` |
| Green Fingers | Mend a damaged patch of an island. | crew | `ACH_GREEN_FINGERS` |
| Thriving | Mend every damaged patch of one island, so its wildlife comes back. | crew | `ACH_THRIVING` |
| Every Island Green | Make all 13 islands thrive again. | crew | `ACH_EVERY_ISLAND_GREEN` |

### Together

| Achievement | How to get it | Who | Steam API name |
| - | - | - | - |
| Crewmates | Play together online with a friend. | you | `ACH_CREWMATES` |
| Full Crew | Play with four players aboard the Pelicarn. | you | `ACH_FULL_CREW` |
| Helping Hand | Hold a patient still while a crewmate treats it. | you | `ACH_HELPING_HAND` |
| Heave Ho | Heave a fallen trunk or rockfall aside with a crewmate pushing at the same time. | you | `ACH_HEAVE_HO` |
| All Hands | Free a legendary creature with a full crew of four there. | you | `ACH_ALL_HANDS` |

### Secrets

| Achievement | How to get it | Who | Steam API name |
| - | - | - | - |
| Fair Enough (secret) | Get your thumb pinched by a creature you scooped up. | you | `ACH_FAIR_ENOUGH` |
| Butterfingers (secret) | Let a wriggly creature slip out of your arms. | you | `ACH_BUTTERFINGERS` |
| Man Overboard! (secret) | Fall into the open sea and get fished out by the crew. | you | `ACH_MAN_OVERBOARD` |
| Night Owl (secret) | Be out on an island at three in the morning. | you | `ACH_NIGHT_OWL` |
| Top of the Sky (secret) | Fly the Pelicarn as high as she can go. | you | `ACH_TOP_OF_THE_SKY` |

## To add one

Add an entry to `LIST` in `achievements_db.gd`. If it is a counter the game already tracks, give it a `check` and `goal` (see the comments there). If it is something that happens, call `Achievements.award(id, player)` on the host where it happens (or `Achievements.unlock(id)` for something only this machine sees). `game/tests/smoke_achievements.gd` checks the list.
