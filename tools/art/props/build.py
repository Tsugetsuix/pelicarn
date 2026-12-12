"""Build Pelicarn scenery props.

    /opt/tools/venv/bin/python tools/art/props/build.py            # all props
    /opt/tools/venv/bin/python tools/art/props/build.py tree_round_a log
    /opt/tools/venv/bin/python tools/art/props/build.py --family reef

Writes game/assets/props/<name>.glb (one mesh, one surface per colour, base
centre at the origin) and regenerates game/assets/props/PROPS.md.
Each family module in families/ lists PROPS = [(name, fn, theme, collision)].
"""
import importlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pkit  # noqa: E402
import kit  # noqa: E402

OUT = os.environ.get("PROPS_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "props")
FAMILIES = ["generic", "woodland", "clues", "cliffs", "harbour", "marsh", "reef", "badlands", "peaks", "sky"]
STATS = os.path.join(HERE, "stats.json")


def all_props():
    out = []
    for fam in FAMILIES:
        mod = importlib.import_module("families." + fam)
        for name, fn, theme, collision in mod.PROPS:
            out.append((fam, name, fn, theme, collision))
    return out


def write_catalogue(props, stats):
    lines = [
        "# Pelicarn scenery props",
        "",
        "Built by `tools/art/props/build.py` (Blender scripts, one module per family in",
        "`tools/art/props/families/`). Edit the script and rebuild; don't edit the .glb.",
        "",
        "How to use: instance `res://assets/props/<name>.glb` (each is one MeshInstance3D,",
        "no collision, no animation). Scale 1 = the size below, in metres. The origin is the",
        "**base centre**: put it on the ground surface (on the generated islands the ground top",
        "is y = 1.5; the old CSG placeholders started at y = 0 inside the ground). The front",
        "(signs, tent door, boat bow, house door) faces -Z in Godot. Rotate freely around Y",
        "and vary scale 0.8-1.2 for variety. Rocks and lumps sink a little below 0 on purpose",
        "so they sit into slopes.",
        "",
        "Collision: add a StaticBody3D with the suggested simple shape (centred at half its",
        "height above the origin), or none for small decoration the player walks through.",
        "",
        "Size = width (x) x depth (z) x height (y) in metres; tris = triangle count.",
        "Exceptions to 'base on the ground': `jetty_section` (deck top at +0.2, pilings reach",
        "3 m below), `boardwalk` (deck at +0.35, posts reach 0.8 below), `floating_rock`",
        "(origin at its bottom tip, place in mid-air), `cloud_lump_*` (origin under the cloud),",
        "`lily_pads*` (put the origin on the water surface).",
        "",
        "## Placeholder -> prop (scale 1, origin on ground top, i.e. placeholder p + (0, 1.5, 0))",
        "",
        "| placeholder | prop |",
        "|---|---|",
        "| island_terrain `_tree(p, s)` | `tree_round_a` at scale s (or `tree_round_b`, `tree_oak_big` at s*0.8) |",
        "| island_terrain `_house(p, i)` | `house_a` / `house_b` / `house_c` (i % 3), door facing the island centre |",
        "| island_terrain `_crate(p)` | `crate` |",
        "| island_terrain `_reeds(p, 9)` / `_reeds(p, 6)` | `reed_bed` / `cattails` + `reeds_clump` |",
        "| island_terrain `_palm(p)`, shell_cay `_palm` | `palm_a` / `palm_b` |",
        "| island_terrain `_crystal(p, i)` | `crystal_cluster_a` (+ `crystal_cluster_b` around it) |",
        "| cliffs edge column (r3.6, h~7-11 + white top) | `cliff_column` / `cliff_column_tall` / `sea_stack` |",
        "| cliffs habitat column (r1.5, h3) | `nesting_rock`; habitat pond oval -> `tide_pool` |",
        "| harbour basin (r1.6, h0.8) | `water_basin` |",
        "| woodland leaf mound oval | `clue_leaf_pile` |",
        "| reef coral ovals | `coral_brain`, `coral_branch`, `coral_tubes`, `coral_fan` |",
        "| expedition `_mesa(p, h, w)` | `mesa_large` (h 8.5, r 4.6) scaled by (w/4.6, h/8.5, w/4.6); `mesa_small` |",
        "| expedition `_pine(p)` | `pine_snow` (alpine) / `tree_pine` (no snow) |",
        "| expedition `_cactus(p)` | `cactus_tall` |",
        "| peaks edge cone (r9, h~15-22) | `peak_snowy` (scale y to taste) |",
        "| alpine glacier column | `ice_shard`; peaks habitat snow oval -> `snow_mound` |",
        "| sky white cloud oval (6 x 2.2 x 4) | `cloud_lump_small` (x1.1) / `cloud_lump_large` |",
        "| test_island Rock1-3 (CSG boxes) | `rock_large_a`, `rock_medium_a`, `rock_large_b` |",
        "| test_island Cliff (r9, h10, grassy top) | `cliff_block_grassy` at scale 1.5 x 1.25 x 1.5 |",
        "| bramble_isle TreeN | `tree_round_b`; BushN -> `bush_a`/`bush_b`/`bush_berry`; RottenLog -> `log`; LeafPile -> `clue_leaf_pile` (x0.7); Hive -> `beehive` |",
        "| gather_spot Wood logs | `supply_planks` or `supply_crates` |",
        "| shell_cay shore rocks | `beach_rock` (scale up 2-3x for the big shore boulders) |",
        "",
    ]
    fam = None
    for f, name, fn, theme, collision in props:
        if f != fam:
            fam = f
            lines += ["", f"## {f}", "", "| prop | size w x d x h (m) | tris | theme | collision |", "|---|---|---|---|---|"]
        s = stats.get(name)
        size = f"{s['w']:.1f} x {s['d']:.1f} x {s['h']:.1f}" if s else "?"
        tris = s["tris"] if s else "?"
        lines.append(f"| `{name}` | {size} | {tris} | {theme} | {collision} |")
    lines.append("")
    with open(os.path.join(OUT, "PROPS.md"), "w") as fh:
        fh.write("\n".join(lines))


def main(args):
    props = all_props()
    if args[:1] == ["--family"]:
        sel = [p for p in props if p[0] in args[1:]]
    elif args:
        sel = [p for p in props if p[1] in args]
    else:
        sel = props
    os.makedirs(OUT, exist_ok=True)
    stats = json.load(open(STATS)) if os.path.exists(STATS) else {}
    for fam, name, fn, theme, collision in sel:
        kit.reset()
        pkit._count[0] = 0
        fn()
        st = pkit.finish(name)
        st["family"] = fam
        stats[name] = st
        pkit.export(os.path.join(OUT, name + ".glb"))
        print(f"built {name:22s} {st['w']:.2f} x {st['d']:.2f} x {st['h']:.2f}  tris {st['tris']}")
    names = {p[1] for p in props}
    stats = {k: v for k, v in stats.items() if k in names}
    json.dump(stats, open(STATS, "w"), indent=1)
    write_catalogue(props, stats)


if __name__ == "__main__":
    main(sys.argv[1:])
