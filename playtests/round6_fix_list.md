# Round 6 fix list (from Astra's video review)

Source: `playtests/round6_video_astra.md` (5:47 clip, build after PRs 43-49). Scores against round 5: overall 5 (5), clarity 4 (4), feel 4 (4), onboarding 6, buy no (no). Quit point moved from 1:53 (pen camera) to 2:50 (overboard under the ship). The clip covered much more this time (flight, map, ship customisation, Saltmere), and the round 5 tier 1 problems (pen glass, pen camera, bubbles, stale messages) were not raised again.

Read together: the opening's *order* now works (onboarding 6), but the rescue moment is still buried under messages, the rewards feel unearned, and the world outside the ship looks much cheaper than the loading picture. Falling off the ship with no quick way back is the new quit point.

Recording notes for Romke (not game fixes): record fullscreen from an exported build or with the game window maximised, not inside the editor; start from "New game" on an empty slot (the clip opened on "overwrite save?"). The co-op panel at 5:46 is the old F8 test panel; it will now only appear when asked for.

## Tier 1: the rescue moment and things that look broken (build now)

1. **Nothing competes with the first rescue** (0:32-0:42). While Wren leads the opening: no achievement cards at all (they wait and arrive as one card once the patient is in its pen), no "New species" stamp or species counter chips, no status chips. The first card shows once the puffin is safe.
2. **Clue spots stop glowing like a sun** (0:38-0:40). Much smaller, dimmer sparkle; no glow during the opening near the hurt animal; the "Look closer" prompt only when close.
3. **The hurt puffin stands out** (0:35). Make the hurt animal readable from a distance: its drooping wing pose stronger, and the wild healthy ones keep a little distance from it during the opening.
4. **No floating numbers or announcements** (1:34, 2:08). Remove "+25% healing" and "In the bowl: sand eels" floating text; replace with one short plain message ("Wing supported. It will mend faster.") and let the food heap in the bowl show itself.
5. **Recovery is explained, not "0%"** (3:30). Wren's goodbye says the patient heals overnight and to check on it in the morning; the archivist's report says "resting, it mends overnight" on day 1 instead of "0% recovery".
6. **Wren doesn't hand over too early** (2:14). Her goodbye waits until the bowl and water are done, and her last line says what happens next (sleep, check in the morning) instead of "it's your call".
7. **Quick way back aboard** (2:47-3:26). Rope ladders down both sides of the hull, reachable from the water and the beach; a swimmer near the ship gets "E: Climb aboard". Close the gap behind the pens that led over the side.
8. **No prompts through walls** (2:31). An interactable must be in clear view (no wall or glass between eye and target) to get focus; covers the cabin pennant.
9. **Prompts never sit on faces** (5:20). For people, the prompt goes beside the head at chest height, not over the face.
10. **Personal space** (1:08, 1:20, 5:14). Wren keeps at least ~2.2 m from the player and stays out of the camera line; talking to an NPC stops the player at a comfortable distance.
11. **Carried animal faces sideways** (1:04). The basket turns so the animal's face/side shows, not its back.
12. **Nothing walks into the close-up** (1:00). Other animals near the patient are moved out of the close-up shot while first aid or the table runs.
13. **Food crate in front of the pen** (2:04). Move each pen's pantry crate out of the side passage to beside the gate.
14. **The F8 test panel only on request** (5:46). Debug builds need `--coop-panel` to add it.

## Tier 2: calmer, warmer look (build now, looks only)

15. **Less fluorescent green** on islands: lower saturation and add warm ground variation (straw, earth, moss) toward the loading picture.
16. **Grass**: shorter, softer, fewer dark blades; no hiding small animals.
17. **Green mounds and blob bushes**: smaller, rougher, more varied colour so they stop reading as clay lumps.
18. **Sea**: tone down the broad white streaks, especially seen from swimming height; swimmers keep their colours (no pale ghost).
19. **Distance haze and the deck mist patch** (3:54, 4:30): lighter haze; cloud banks never pass through the deck at the ship's own height.
20. **Chimney smoke** on Saltmere: fewer, softer puffs.
21. **Mini-game panels** (0:54, 1:28): already a paper strip since push 1; check it isn't drawn dark anywhere, enlarge small text.
22. **Small text**: Wren's subtitles, flight legend and livery labels one size up.

## Tier 3: bigger pushes (already in the v1 plan)

23. **Islands look like the loading picture**, Saltmere as a real harbour (docks, boats, nets, people working). v1 push 2 continues (other islands).
24. **A complete first rescue you see through**: the first patient visibly better next morning, release shown. (Push 1 built the release moment; make the first night shorter or the first recovery faster so it's reached early.)
25. **Pens that feel like a home**: bedding, plants, a burrow per species; fill the empty deck (crew working, animals on deck). v1 push 3.
26. **People and feel**: animation weight, hands on the animal during first aid, conversation framing. v1 push 5.
27. **Show the flying ship earlier** in the opening (a short arrival flight before Puffin Isle, or the title screen camera).
28. **Shorter wait on the loading picture** and a softer jump from picture to game.

## Second review (5:02 fullscreen run) and Gemini's care-cycle report: what was built

Built on 2026-12-15 together with tiers 1-2 above:

- Back deck reachable again: pen C moved 1 m aft so both walkways round it open (aft corner props plus the PR 39 glass walls had closed them); `tests/smoke_deck_paths.gd` walks the whole deck.
- Quiet opening: no achievement cards at all while Wren walks the first rescue (they come as one card after her goodbye), no "New species" stamp or stinger, clues hidden and unusable.
- The shelter clue moved ~11 m from the hurt puffin, to the burrow mounds up the hill (Gemini: it stole E from first aid).
- No floating "+N% healing" or "Basin: seawater" words; the stations only press, and the table says "patched up, will mend faster tonight".
- The archivist never says "0% recovery": "resting, mends overnight, sleep and look in on it in the morning".
- Wren stays until the pen has food and the right water ("Now water: fill a bucket at the pump..."), then says it mends while it sleeps; she keeps 2.2 m from you when standing.
- Stale tips: "Pour it into a basin" goes once your bucket is empty; first-aid lines no longer say "can be lifted" after it's in the basket; "worn out, now's your chance" only when someone can see it.
- Gemini: a healed animal reads "healed puffin", not "injured puffin"; toasts never draw inside the dialogue box; healing takes two nights with every need met (so the check-up happens); a hungry patient gets a clear "very weak, feed it today" warning, and before the crew's first release it survives one more hungry day.
- F8 co-op test panel only with `-- --coop-panel`.
- Not done yet: stronger look for the hurt puffin, the dark diagram card behind table mini-games, glider shot gold pole (ship part), standing on a covered roof pulls the camera in.
