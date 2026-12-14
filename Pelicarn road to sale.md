# Pelicarn: road to sale

Written 2026-12-12 by the design thread. This is the prioritised plan for turning the working game into one a 15 to 25 year old would pay about 10 to 13 dollars for. Clunky is fine. Thin is not.

It builds on "Pelicarn game plan.md" and "Pelicarn plan status.md" and does not replace them.

## The short version

Pelicarn has lots of content (56 creatures, 13 islands, 5 seas, crew, upgrades, an ending) but only one thing to do: walk somewhere, press E, pick from a menu. Rocks can be walked through, water drops you out of the world, creatures sit still in baskets, and the ship flies itself. Players call that "cute but boring", and it is the most common reason cozy games get bad reviews.

The fix is not more content. It is **more to do with your hands**:

1. Make the world solid (rocks, water, swimming).
2. Let the creatures out of the basket, so you deal with an animal, not a menu.
3. Make care a physical act (carry the food, fill the basin, bandage the wing).
4. Make the airship the star (fly it yourself, creatures roam the deck, decorate it).
5. Then polish what a buyer sees first (first 15 minutes, trailer moment, demo).

No new species, islands or seas until steps 1 to 4 are in.

## The pitch we are building towards

> Fly a clanking pelican-shaped airship across the sky, catch injured wild animals by hand, and nurse them back to health while they slowly take over your ship.

The ten-second trailer moment: the player runs along the deck, jumps off the pelican's beak, glides down onto an island, scoops up a fleeing puffin, and is winched back up with it wriggling in their arms as the ship turns away. Every priority below either makes that moment possible or makes the minutes around it fun.

## What the market says

Summary of research done 2026-12-12 (figures are third-party estimates; sources listed at the end).

- **Cheap co-op games with a shared vehicle or shared jobs sell the most** in this age group (7 to 10 dollars, funny failures, easy to clip). A crewed pelican airship fits that pattern very well once co-op exists.
- **The best-reviewed small cozy creature games make every action hands-on**: observe a creature to learn what it likes, gather, prepare, deliver. Players praise working things out themselves without being told.
- **"Boring" in reviews means fetch quests, waiting and travel with nothing to do.** Pelicarn's crew jobs, sleeping to skip nights and watching the flight are exactly these.
- **Short is forgiven at about 8 to 13 dollars, not above.** Aim for 6 to 10 good hours (our estimate, not a sourced number).
- **Not forgiven**: falling through the world, broken saves, awkward movement, confusing menus, bad performance.
- **Forgiven**: simple art, funny jank, short length at a low price.
- **Rescue-and-care has demand** (a cat rescue game got about 100,000 wishlists in three days), and no wildlife rescue game owns the space yet.
- **Cozy is crowded** (over 1,000 releases in 2026) and AI-made games get called "slop" quickly. Pelicarn needs one unmistakable image, and it already has one: the pelican airship full of animals.
- **Selling**: the Steam trailer's first six seconds must be gameplay, a demo out months before a Steam Next Fest earns far more wishlists, and short videos of one funny moment drive most discovery.

## Priorities

Each item says who builds it: **Gameplay** ("Build Pelicarn's life aboard and upgrades"), **Art** ("Make creature art and art pass"), **Sound/UI** ("Add sound, menus and tutorial").

### Priority 0: a solid world (do first)

Nothing else matters while the world feels like a painted backdrop.

| # | Item | Who |
| - | - | - |
| 0.1 | Everything you can see is solid: rocks, trees, buildings, props, ship parts. Rule for all future art: a model comes with a collision shape, or is small enough not to need one. | Gameplay + Art |
| 0.2 | Water you can be in: swim at the surface, slower, with a splash and wet-foot sounds. Never fall through. If you drift too far out, the crew winches you back to the ship with a joke line. | Gameplay, Sound/UI |
| 0.3 | Movement that feels good: short jump buffer, a little air control, step up small ledges, slide off steep slopes, camera that doesn't clip through walls. Sprint has a visible run. | Gameplay |
| 0.4 | No dead ends: an "I'm stuck" button in the pause menu that returns you to the ship. | Sound/UI |
| 0.5 | Things react: bushes rustle when walked through, small props can be knocked over, footsteps change by surface, birds scatter. | Art, Sound/UI |

### Priority 1: hands-on rescue and care (the heart of the game)

This replaces "press E, pick from menu" with things you do.

**1.1 Creatures out of the basket (Gameplay).** An injured creature is loose, nervous and moving. One shared behaviour brain (wander, notice you, flee, calm down, follow food) with a few numbers per species. Use about eight behaviour families so all 56 species are covered without 56 scripts:

| Family | How it gets away | How you catch it |
| - | - | - |
| Hopper birds (puffin, gull) | flutters short hops | approach slowly, crouch |
| Burrowers (hedgehog, badger) | curls up or dives into cover | wait quietly, lure with food |
| Runners (fox cub, fawn) | sprints and circles back | toss food, let it come to you |
| Swimmers (seal, otter, turtle) | heads for water | cut it off from the shore, or swim |
| Climbers (squirrel, ibex) | goes up | shake the tree or bring a treat |
| Shell and crawl (crabs, tortoise) | hides in its shell | just pick it up, it pinches |
| Night flyers (owl, bat) | only out at night | lantern off, stay still |
| Legendary (invented species) | each has one special trick | needs the lure satchel plus its clue |

Crouch (quiet), toss food (lure) and pick up are the three new verbs. Carrying a scared creature makes it wriggle; sprinting or jumping may make it slip out. The existing tools become real: binoculars let you zoom, the crate stops wriggling, the cart is pushed, the satchel gives better lures.

**1.2 Learn by watching, not by reading (Gameplay).** Replace most sparkle text clues with healthy wild creatures of the same species living on the island. Watch them (binoculars help) to see what they eat, where they sleep, whether they bathe, when they are awake. A field-note line is added when you have watched long enough. Keep locals' stories for the rare and legendary ones, as the original plan says.

**1.3 Creatures show what they need (Gameplay + Art).** Aboard, the animal tells you by behaviour, with a small picture bubble: shivers (wrong light or warmth), paces (no proper nook), sniffs and turns away (wrong food), scratches at the basin. Getting it right gets a visible happy reaction. Being wrong is safe to try and easy to undo.

**1.4 Care with your hands (Gameplay).** Enclosure settings stay as the record, but you set them by doing:

- Food: carry the right food from the pantry (stocked by gathering and island shops) and put it in the bowl, or hand-feed once the creature trusts you.
- Basin: fill a bucket at the pump or over the side, pour it in.
- Nook: carry in the nook item (leaf pile, shell box, rock ledge) from the workshop store.
- Lamp: turn the lamp dial by hand.
- Cleaning: sweep or hose the pen once a day. Quick and satisfying.

**1.5 Treatment table (Gameplay, Sound/UI).** Three short reusable mini-games, about 15 seconds each, at intake and once more mid-recovery: wrap the bandage (trace around the wing or leg), pull thorns or fishing line (pull steadily, don't jerk), give medicine (time it with the breathing). How well you do sets a recovery bonus; you can't fail outright. A calm, trusting creature is easier.

**1.6 Trust (Gameplay).** Each creature has a trust level that rises from hand-feeding, gentle petting (hold a button while it leans in), sitting nearby and good care. Stages you can see: hides, watches, approaches, follows, rides on your shoulder or at your heel. Each individual gets a name you can change and two traits (bold or shy, greedy or picky, cuddly or aloof, mischievous, sleepy) that change how it behaves.

**1.7 Release that means something (Gameplay, Art, Sound/UI).** At release it hesitates, looks back, then goes, with music. It leaves a keepsake (feather, quill, shell) for your wall. Released animals can later be seen on their island, healthy, and a bonded one may lead you to a clue or the next patient. If one dies of neglect, a small memorial entry appears in the archive. No punishment beyond that.

### Priority 2: the airship is the star

**2.1 Fly it yourself (Gameplay).** At the helm: throttle, wheel, and a lever to climb or sink. Heavy and floaty. The sky between islands has wind streams that speed you up, cloud banks, floating salvage to winch aboard (supplies), and flocks to follow to islands not yet on the map. The map stays as an autopilot, and sea barriers become things you see and fly through once you have the upgrade.

**2.2 Glider and winch (Gameplay).** A steam umbrella-glider to jump off the ship and float down, with updrafts on islands, and a winch line to haul yourself and a creature back up. Travel becomes play, and it gives the game its trailer moment.

**2.3 A deck full of animals (Gameplay + Art).** Patients who are nearly well earn deck time: they wander, nap in your hammock, sit on the helm. A few help (a gull spots salvage, a mole finds supplies on islands). Mischievous ones steal food. This is the picture that sells the game.

**2.4 Ship chores as toys, not errands (Gameplay).** Replace the "check three sparkles" and "fetch a bucket" jobs with things that use the new verbs and can happen during flight: shovel coal to keep speed, pump the bellows to climb, patch a steam leak with the hammer, catch the creature that got out. The crew ask for these, comment on them, and pay as now. In co-op these become the shared jobs.

**2.5 Make it yours (Gameplay + Art).** Paint for the hull, patterns for the gasbag, a choice of figureheads, and furniture, plants and keepsakes you can place freely in your cabin and on deck. Bought with supplies or found as salvage. Players in this age group love showing off their ship.

**2.6 Photo mode and creature journal (Gameplay, Sound/UI).** A camera you hold up (F): photos of creatures fill a picture page in the archive (wild, in care, released). Cheap to build, and it gives players pictures to share.

### Priority 3: pacing, goals and hooks

- **The first 15 minutes** (Sound/UI + Gameplay): start in the air on the ship, land, chase and catch the puffin, bandage it, watch wild puffins to learn one need, feed it by hand. One of each new verb, with the crew talking you through it. No walls of text.
- **A reason for one more day**: every day should offer one new thing. The lookout reports a new patient, a creature reaches a new trust stage, an upgrade becomes affordable, a rumour of a rare creature arrives.
- **Faster early progress**: first new sea within about an hour, a new tool or room roughly every 30 to 40 minutes after. Tune supplies and reputation prices to this. (Playtest round 4, 2026-12-14: the fog lantern dropped to reputation 1 so the first crossing follows the first release; the workshop now says how reputation is earned and the goal line / morning note name the next reputation step when supplies pile up. The gap from reputation 1 to the sick bay at 3 is the next thing to watch.)
- **Nights worth staying up for**: nocturnal creatures, glowing things, night flying. Sleeping stays as an option, not the main way time passes.
- **Light story thread**: each sea has one legendary creature that locals talk about, with a three-step rumour trail leading to it. Five small stories, told through the crew and islanders, ending in the existing archive ending.
- **Crew with a little heart**: each crew member has a favourite creature family and a few lines that change as you rescue more. Small, but it makes the ship feel lived in.

### Priority 4: ready to sell

| # | Item | Who |
| - | - | - |
| 4.1 | Main menu, pause menu, settings (volume, mouse speed, key rebinding, window mode, quality), several save slots | Sound/UI |
| 4.2 | Controller support: in (2026-12-14). The whole game plays on a gamepad / Steam Deck: prompts follow the device (Xbox, PlayStation, Nintendo names), controller rebinding in Settings, rumble. Chat still needs a keyboard (Steam Deck: Steam + X) | Sound/UI + Gameplay |
| 4.3 | Sound for everything you touch, a calm music set per sea, creature calls, ship creaks and engine | Sound/UI |
| 4.4 | Stable frame rate on an ordinary laptop; check with all islands loaded | Gameplay + Art |
| 4.5 | A distinct look: lean harder into the pelican ship, brass and warm lamplight so screenshots are recognisable at a glance | Art |
| 4.6 | A free demo: the first sea, about 45 minutes, ending as the Mistbank opens | all |
| 4.7 | Steam page: capsule showing the pelican ship and an animal in arms; trailer that opens on the beak jump | later, with Romke |
| 4.8 | Achievements: the base of 39 (5 secret) is in (2026-12-13, "Pelicarn achievements.md"); add more and their icons, then enter them in Steamworks with GodotSteam | Gameplay + Art, near launch |

### Co-op (decided 2026-12-12: at least 4 players at launch)

Romke decided that Pelicarn launches with online co-op for at least four players. Co-op is the single biggest sales lever for this audience, and everything above (shared ship jobs, chasing animals, flying) gets funnier with friends. It is also the largest piece of technical work, so it shapes how everything else is built from now on.

How it should play:

- One player hosts; up to three friends (or more) join through Steam. Everyone is a crew member on the same Pelicarn, sharing one save that belongs to the host.
- Everything in the plan works with one player and gets better with four: one flies while another shovels coal, two herd a runaway fawn, someone holds the creature still on the treatment table while another bandages.
- Text chat and emotes first, voice chat near each other if it fits.
- The game stays fully playable alone.

Rules for building (all threads, from now on):

- Every new system is written so the host decides what happens and the others are shown it: creatures, the ship, enclosures, supplies, the clock, trust, salvage.
- Nothing may assume there is exactly one player. "The player" becomes "the nearest player" or "the player who did it". Menus and mini-games open only for the player who used them and never pause the world.
- Players, carried creatures and the moving ship must stay in step for everyone; test early with players walking the deck while the ship flies.
- Sleeping skips the night only when every player aboard is in a hammock.
- Order: a small networking test (two players walking around the ship and one island together) comes right after the solid world, before the big new mechanics, so each mechanic is built and tested in co-op as it lands rather than converted later.

The demo should include co-op.

## What to cut or shrink

- **No more species, islands or seas for now.** The 56 creatures stay (the models exist), covered by the eight behaviour families.
- **Sparkle text clues**: replaced by watching wild creatures; keep a few for locals' stories.
- **Menu-only enclosure settings**: the menu becomes a readout.
- **Fetch jobs and "check three points" jobs**: replaced by chores that use the new verbs.
- **Watching the flight with nothing to do**: becomes autopilot only.
- **Sleep as the main time skip**: optional.
- **Ranks**: keep as they are, spend no more time on them.
- **The always-on goal line**: keep, but shorten and let players hide it once the tutorial is done.

## Suggested build order

1. Solid world, water and movement (priority 0).
1b. Co-op foundation: host and join, two to four players walking the ship and one island together. Everything after this is built and tested in co-op.
2. Loose creatures, catching and wriggly carrying (1.1), with sounds.
3. Hands-on care and creature needs behaviour (1.3, 1.4), then the treatment table (1.5).
4. Flying the ship, glider and winch (2.1, 2.2).
5. Watching wild creatures (1.2), trust and traits (1.6), release and keepsakes (1.7).
6. Deck animals, chores, customising, photos (2.3 to 2.6).
7. First 15 minutes, pacing pass, menus and settings, then the demo.

Romke playtests after steps 1, 2, 4 and 7. The test after each step: "did I do something with my hands every 30 seconds, and did anything make me laugh or go aww?"

## Rules for all build threads

- Original designs only. Take principles from other games, never their characters, names, levels or look.
- Stay cozy: no combat, nothing chases the player. Funny failure is welcome.
- Build for four-player co-op from the start (see "Co-op"): the host decides, nothing assumes one player.
- Every new mechanic gets a line in the headless tests and, where visual, a screenshot check.

## Sources

- Friendslop sales: https://appmagic.rocks/blog/friendslop-steam-games-2025
- Co-op revenue: https://alineaanalytics.substack.com/p/games-with-co-op-generated-over-4
- Young-skewing co-op hit: https://newsletter.gamediscover.co/p/how-yapyap-jammed-its-way-to-1-million
- Hands-on creature game review: https://punishedbacklog.com/creature-kitchen-review/
- Cozy niche numbers: https://www.steampageanalyzer.com/blog/cozy-games-steam-2026-niche-report
- "Cozy but boring" review: https://gamingtrend.com/reviews/locomoto-review-coziness-at-its-most-boring/
- Tactile cozy game sales: https://newsletter.gamediscover.co/p/how-hozy-went-cozy-to-sell-100k-on
- Next Fest numbers: https://howtomarketagame.com/2026/04/13/making-sense-of-the-february-2026-steam-next-fest/
- Wishlist conversion: https://alineaanalytics.substack.com/p/wishlist-to-buyer-conversions-for
- Cozy growth and AI flood: https://www.pcgamer.com/games/life-sim/are-we-in-the-cozy-gaming-gold-rush-era-cozy-has-grown-over-250-percent-on-steam-and-200-percent-in-my-inbox-since-2024/

Not verified: sales of any released wildlife rescue or vet game, and sales of photography games.
