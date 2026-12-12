# Pelicarn milestone 5: depth (crew, tools, rooms, the ending)

Built 2026-12-12, alongside the whole-game art pass (done separately). This milestone gives the game more to work towards: new ship rooms and crew, rescue tools for bigger creatures, honours for your reputation, and an ending for helping every creature home.

## What's new

- **A new aft deck.** The first room you build behind the workshop and galley adds a deck to the back of the ship. Three rooms go there:

| Room | Supplies | Reputation | What it does |
| - | - | - | - |
| Third enclosure | 6 | 4 | Room for a third patient at once |
| Sick bay | 5 | 3 | Patients heal a quarter faster. Dr. Ada the vet joins |
| Map room | 5 | 5 | Juno the cartographer joins and marks the helm's map with islands that still hide creatures missing from the archive |

- **Two new crew with daily jobs.** Ada sends you to Agnes on Gullrock Skerries for seaweed salve. Juno sends you to Tam at Saltmere Harbour for sailors' sightings. Each job pays 3 supplies.
- **Rescue tools**, built at the workbench under "Rescue tools":

| Tool | Supplies | Reputation | What it does |
| - | - | - | - |
| Binoculars | 3 | 1 | A "!" floats over injured creatures you haven't met yet |
| Carry crate | 3 | 2 | Carry medium creatures (seal pup, otter, fox cub and 13 more) |
| Rescue cart | 6 | 6 | Move large creatures (camel calf, roe fawn and 4 more) |
| Lure satchel | 9 | 12 | Lead huge and legendary creatures home (reefback, starmane and 4 more) |

  Without the right tool the creature tells you what you need, and the goal line says so too.
- **Honours.** Reputation now gives you a title: Deckhand, Carer (5), Warden (15), Ranger (30), Sky Keeper (50), Legend of the Pelicarn (80). It shows next to your reputation.
- **Sea charts.** Help every creature of a sea home and that sea is charted, worth 5 extra reputation. The archive (Tab) shows how many creatures each sea has helped home.
- **The ending.** Once every sea is open and all 56 creatures have been helped home, Wren the archivist marks the archive complete. You can keep playing after.
- The top bar counts "Helped home X of 56".

## How to try it quickly

Start a new game (F9), rescue a couple of puffins to earn supplies and reputation, then open the workshop (the workbench next to Nell) and look at the "Rescue tools" section. Build the sick bay or third enclosure and walk to the back of the ship.

## Still placeholder

- The new rooms, crew and carry gear use simple shapes until the art pass reaches them.
- Large creatures ride a simple wooden cart; huge ones just follow you.

## For the next AI

- The aft deck, third enclosure, sick bay and map room are built in code (`_build_extra_rooms` in `scripts/ship/pelicarn_ship.gd`), not in the ship scene, so the art pass can restyle the scene freely. They borrow the deck and hull materials from the scene.
- Tests: `tests/smoke_depth.gd`. Screenshots with everything built: `tests/screenshot_depth.gd`.
