"""Build creature models: python tools/creature_art/build.py puffin hedgehog
(or "all"). Writes game/assets/creatures/<id>/<id>.glb.
Needs the `bpy` package (pip install bpy) in the Python that runs it."""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import clips  # noqa: E402

OUT = os.environ.get("CREATURE_OUT") or os.path.join(HERE, "..", "..", "game", "assets", "creatures")


def main(ids):
    if ids == ["all"]:
        ids = sorted(f[:-3] for f in os.listdir(os.path.join(HERE, "creatures")) if f.endswith(".py") and not f.startswith("_"))
    for cid in ids:
        mod = importlib.import_module("creatures." + cid)
        kit.reset()
        mod.build()
        clips.add(cid)  # hide, eat, hop, swim (see clips.py)
        d = os.path.join(OUT, cid)
        os.makedirs(d, exist_ok=True)
        kit.export(os.path.join(d, cid + ".glb"))
        print("built", cid)


if __name__ == "__main__":
    main(sys.argv[1:] or ["all"])
