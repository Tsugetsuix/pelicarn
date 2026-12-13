"""Builds the ambient-life models (ship's cat, sailing boat) as GLBs.

    /opt/tools/venv/bin/python -I tools/art/life/build.py [ship_cat] [sailboat]

Writes game/assets/life/<name>.glb. Uses the creature kit
(tools/creature_art/kit.py) for shapes, materials and rigid-part animation.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "creature_art"))
sys.path.insert(0, HERE)

import kit  # noqa: E402

OUT = os.environ.get("LIFE_OUT", os.path.join(ROOT, "game", "assets", "life"))
MODELS = ["ship_cat", "sailboat"]


def main(names):
    os.makedirs(OUT, exist_ok=True)
    for name in names or MODELS:
        kit.reset()
        mod = __import__(name)
        mod.build()
        path = os.path.join(OUT, name + ".glb")
        kit.export(path)
        print("wrote", path)


if __name__ == "__main__":
    main(sys.argv[1:])
