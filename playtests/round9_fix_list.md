# Round 9 fix list (Gemini 4 Hydrogen, Godot MCP run, 2026-12-16)

Full report: `D:\Projects\Pelicarn\playtests\round9_gemini-4-hydrogen.md` (+ `round9\` shots). Fixed in the round 9 PR; test `game/tests/smoke_round9.gd`.

| Bug | Cause | Fix |
|---|---|---|
| Feeding prompt flips to "Put down" | bowl had to be in front and within plain reach | a station that takes what you hold wins focus within reach + 1.2 m, any side within 2.4 m (`player.takes_carried`, `reach_for`; host `Net._in_reach` agrees); "Put down" prompt hidden while walking |
| Pens look alike | no label | name board by each pen's doorway (`ship/pen_sign.gd`): patient name or "Empty pen" |
| Bowl looks full when empty | `Progress.set_node_active` showed every hidden child (old placeholder kibble) | visibility set on the top node only |
| Check-up goal says "back to its pen" | in-care carried goal ignored `treatment_due()` | "Lay the X on the treatment table for its check-up." |
| Carrying a hurt kittiwake, hint says set it free | tutorial `when` looked at any ready creature | only the carried creature counts while carrying one |
| All pens full, no hint | goal had no case | "All enclosures are full... order another enclosure at Nell's workbench." |
| Driftwood keeps blocking | collected pile hid its look but kept its collider | `gather_spot.gd` turns collision off with the look |
| Bucket lost on load | held care items weren't saved | `carried_item` in the save, back in hand on load |
| Basket left on the pen floor | basket shown while in a pen | hidden while settled in a pen |
| "Let Ada finish" before the sick bay | fixed text | "the crew" until the sick bay is built |
| Thorn words in the fishing-line game | fixed text | "bits of line" for tangled cases |
| Hammock hard to use | 0.8 m any-side range | 2.2 m any side |
| Washing lines fill the camera | laundry at camera height in cabins walkway | laundry hides near the camera (`deck_dressing.gd`) |
| Restoration pieces inside rocks | no prop check | pieces slide off rock props (`restore_site.gd`) |

Not reproduced / left: map pin hitbox, notebook card switch, knee-deep burrow, WASD hint on day 2, winch line into the sea at Gullrock (by design, sea under the ship).
