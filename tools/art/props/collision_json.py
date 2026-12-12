"""Writes game/assets/props/collision.json from PROPS.md's collision column.
Each prop -> {"shape": "cylinder"|"box"|"sphere"|"convex"|"trimesh"|"none", ...}
Sizes are in prop units (scale 1), shapes sit on the origin (base at y 0).
Props marked "none" that a player would expect to bump into (rocks, stumps,
logs, barrels, crates, bushes taller than knee height) become "convex"."""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "..")
props_md = open(os.path.join(ROOT, "game/assets/props/PROPS.md")).read()
stats = json.load(open(os.path.join(HERE, "stats.json")))
SOLID_WORDS = ("rock", "stump", "log", "barrel", "crate", "bush", "boulder", "post", "beehive",
               "basin", "coral_brain", "hoodoo", "cactus", "ice", "boat", "tent", "supply", "bones",
               "lobster", "sign", "fence", "lamp", "campfire", "mound", "driftwood", "tussock", "shell_conch")
out = {}
for line in props_md.splitlines():
    m = re.match(r"\|\s*`([a-z0-9_]+)`\s*\|(.*)", line)
    if not m:
        continue
    name, rest = m.group(1), m.group(2)
    if name not in stats:
        continue
    col = rest.split("|")[-2].strip().lower()
    h = stats[name]["h"]
    entry = {"shape": "none"}
    if col.startswith("walkable") or "trimesh" in col and "cylinder" not in col:
        entry = {"shape": "trimesh"}
    elif (c := re.search(r"cylinder r([\d.]+) h([\d.]+)", col)):
        entry = {"shape": "cylinder", "radius": float(c.group(1)), "height": float(c.group(2))}
    elif (b := re.search(r"box ([\d.]+) x ([\d.]+) x ([\d.]+)", col)) and not col.startswith("none"):
        entry = {"shape": "box", "size": [float(b.group(1)), float(b.group(3)), float(b.group(2))]}
    elif (s := re.search(r"sphere r([\d.]+)", col)) and not col.startswith("none"):
        entry = {"shape": "sphere", "radius": float(s.group(1))}
    if entry["shape"] == "none" and h >= 0.35 and any(w in name for w in SOLID_WORDS):
        entry = {"shape": "convex"}
    entry["note"] = col
    out[name] = entry
missing = sorted(set(stats) - set(out))
for name in missing:
    out[name] = {"shape": "convex" if stats[name]["h"] >= 0.35 else "none", "note": "not in PROPS.md table"}
json.dump(out, open(os.path.join(ROOT, "game/assets/props/collision.json"), "w"), indent=1, sort_keys=True)
from collections import Counter
print(Counter(v["shape"] for v in out.values()), "missing:", missing)
