# Pelicarn gathering: food and medicine from the islands (2026-12-15)

Romke: "some food items or medicine could be a gatherable object, that respawns
on a randomized timer with delayed starts. Like plants or bushes, or throwing
out a fishing line. There were already grabable objects throughout the world
but i struggled to find out whether they were useful."

## What was built

- **Forage spots on every island** (`ForageDB.ISLANDS`, 5-8 per island):
  berry bushes, wild greens, hazelnuts, grub logs (grubs and bugs), rock
  lichen, night flowers (open 20:00-05:00, night nectar), cloud moss
  (Cloudreach), seaweed and rock pools on the shore, four healing herbs
  (comfrey, marigold, soapwort, wild thyme) and a fishing spot (all but the
  sky island).
- **You can see what's ripe:** a ripe spot shows berries, flowers, mussels,
  ripples with a fish jumping; a picked one is bare. No floating words. The
  prompt says what it's for: "E: Pick berries (food for the pantry)", "E: Pick
  comfrey (medicine for Ada's chest)".
- **Random regrow, staggered starts:** after picking, a spot grows back after
  a random 6-36 game hours depending on the kind (`regrow`). Spots nobody has
  picked yet: about half are ripe on the first morning, the rest ripen one by
  one over the next day and a half (`START_READY`, `START_SPREAD`).
- **Fishing:** E casts a line, the bobber bobs, after 3-8 s it is pulled under
  with a splash: E within 1.6 s lands sand eels (30%: a whole oily fish). Too
  early = empty hook; too late = it got away. After 3 fish the spot rests.
- **Tied into care:**
  - Food goes straight into the ship's pantry as *fresh* food (up to 8 of
    each). The pantry crates show "berries (3 fresh)" and hand out fresh food
    first; the ship's stores are still there when the pantry has none, so a
    patient never goes hungry because nobody gathered. A patient fed fresh food
    heals 20% faster that night.
  - Herbs go into Dr. Ada's medicine chest (up to 6 of each). At the treatment
    table the right herb is used by itself (comfrey for wings/legs/stuck,
    marigold for thorns/tangles, soapwort for oil, thyme for chills): the
    patient is calmer (easier game) and the bonus is a little higher. Without
    it Ada says once which herb would help.
- **Audit of the things you could already grab:** wreckage (now: "take it to
  the salvage crate at the landing"), seedlings ("plant it in the trampled
  patch"), supply piles (now: "+1 supplies for Nell's workbench", and they
  regrow on a random 16-30 hour timer instead of "once a day"), clue spots and
  job fittings (only show when they matter). Nothing useless was left, so
  nothing was removed.
- Achievements: Gone Fishing, Living off the Land (25 pickings), Hedge Doctor
  (10 herbs). One tip the first time you stand by something ripe.

All numbers are guesses until a playtest confirms them (`scripts/data/forage_db.gd`).
