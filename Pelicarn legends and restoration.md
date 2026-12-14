# Pelicarn: legends and mending the islands (2026-12-14)

Romke's choice for the long-term goal after the first hours was "Both": legendary creatures, and mending damaged island habitats so that more wildlife comes back. The legendary creatures live on the islands that have been mended. Both stay self-driven: nothing is a quest log, there are no markers to the damage, and the text is short.

## The story in one line

Old storms have scattered airship wreckage across the islands (rigging, sails, chains, crates). It has fouled beaches, trampled meadows and dammed streams, and it has also caught the seven legendary creatures. The crew clears up, the wildlife comes back, and the legends show themselves.

## Mending the islands

- **Damaged patches.** Each of the 13 islands has 1 to 3 damaged patches (24 in all), each in one of the island's named areas. You find them by exploring; there are no markers. Each one looks wrong: bare, brown ground with wreckage lying around, dead stumps, or a dry pond bed.
- **Three kinds, each done by hand:**
  - *Wreckage* (old crates, barrels, rope, sailcloth): pick each piece up and carry it to the salvage crate at the island's landing. Every two pieces earn a supply.
  - *Trampled ground*: take a seedling from the basket at the landing and plant it in each of the four bare holes.
  - *Blocked water* (a fallen trunk or a rockfall): press E again and again to heave it aside. It slides back if you stop. Friends pushing at the same time move it much faster.
- **When a patch is mended**, the ground turns green, flowers come up and (for water) the pool fills. The crew earns reputation. When every patch on an island is mended, the island is *thriving*: each wild group there has one more animal, its rare animals are out every day, and its legendary creature (if it has one) starts to leave signs.
- **Seeing progress**: the world map's island card says "Habitat: 1 of 2 damaged patches mended" (or "thriving") once you have been there, and the notebook's top line counts thriving islands. Nothing else counts it.

## Legendary rescues

There are seven legendary creatures, one or two in each sea past the first: Hollowhorn (Hollowwood), Mistwader (Reedmarsh), Reefback (Coral Isles), Sundial tortoise (Dune Spur), Starmane (Eagle Crags), and the Windloom ray and Dawn heron (Cloudreach). They no longer turn up as ordinary patients.

1. **Signs (clues).** Once its island is thriving, three signs of the legend appear somewhere on the island: huge prints, stripped trees, shimmering hairs. Looking closely at one writes a field note about it. After two signs, the legend itself can be found, caught in wreckage, somewhere in its home area.
2. **Calm it (the whole crew).** A tangled legend is frightened. Everyone near it (within 40 m) has to come close (within 8 m) and stay quiet (crouch, or move slowly). A ring of light on the ground fills up while the whole crew is calm. One friend running about empties it again. Alone, you do it yourself.
3. **Free it (special tools).** Three snags hold it: ropes, a chain, or a rock or branch. Each needs a tool from Nell's workbench (the *rigging knife*, *chain cutters* or *pry bar*) and three presses of E. Several players can each work a snag at once. If the crew gets loud, the ring empties and the snags can't be worked until it is calm again; snags that are already cut stay cut.
4. **Bring it home.** Freed and exhausted, it lets the crew lead it aboard with the lure satchel. It is cared for and set free like any patient. After that, healthy ones of its kind live on the island.

| Legend | Island | Snags | Tool |
| - | - | - | - |
| Hollowhorn | Hollowwood | ship's rigging in its antlers | rigging knife |
| Starmane | Eagle Crags | weather balloon ropes | rigging knife |
| Windloom ray | Cloudreach | torn airship sail | rigging knife |
| Mistwader | Reedmarsh | old mooring chain | chain cutters |
| Reefback | Coral Isles | anchor chain | chain cutters |
| Sundial tortoise | Dune Spur | rockfall on its shell | pry bar |
| Dawn heron | Cloudreach | fallen branch on its wing | pry bar |

## Co-op

The host decides everything. Restoration and legend state is one Net section (`restoration`), and clients build the same patches from it. Wreckage and seedlings are care items (`care_items` section), so carrying works as it already does. Interactions go through `Net.request_interact`. "Whole crew" means every player near the legend, so it still works alone.

## Achievements added

Green Fingers (mend your first patch), Thriving (make an island thrive), Every Island Green (all 13), On the Trail (find every sign of a legend), Unsnarled (free a legendary creature), Old Storms Undone (free all seven), Heave Ho (move a blockage with a crewmate pushing at the same time), All Hands (free one with a full crew of four there).

## Where it lives

`scripts/data/restore_db.gd` (`RestoreDB`: patches per island, legends), autoload `Restoration` (`scripts/world/restoration.gd`: state, saving, co-op, building patches near players), `scripts/world/restore_site.gd` (one patch), `scripts/world/restore_post.gd` (salvage crate and seedling basket at a landing), `scripts/world/legend_site.gd` (a legend's signs, snags and calm ring). Tests: `tests/smoke_restoration.gd`; co-op checks in `tests/net_test.gd`; screenshots: `tests/screenshot_restoration.gd`.

## Numbers to tune after a playtest

The number of wreckage pieces (4), holes (4) and heaves (10), the calm time (6 s), the calm and scene ranges (8 m and 40 m), the tool prices, and the thriving bonus.
