"""Transparent studio renders of the concept ship for the design sheet and the logo emblem.

python ship_views.py [views...]   views: side, front, three, top, back, night, deck
"""
import math
import sys

import bpy

sys.path.insert(0, __import__("os").path.dirname(__file__))
import kit  # noqa: E402
import ship_concept  # noqa: E402

VIEWS = {
    # (camera pos, target, lens or ortho scale, ortho?)
    "side": ((-200, 8, 14), (0, 8, 14), 118, True),
    "front": ((0, 220, 16), (0, 0, 16), 70, True),
    "top": ((0, 8, 220), (0, 8, 0), 120, True),
    "three": ((-82, 78, 36), (0, 6, 12), 30, False),
    "back": ((70, -95, 30), (0, 0, 12), 30, False),
    "deck": ((-16, -46, 16), (0, 6, 4), 24, False),
    "night": ((-82, 78, 30), (0, 6, 12), 30, False),
    "emblem": ((-200, 8, 14), (0, 8, 14), 125, True),
}


def run(views):
    for v in views:
        night = v == "night"
        kit.reset()
        ship_concept.build_ship(night=night, rigging=v != "emblem", wings_open=v != "emblem", detail=v != "emblem")
        if night:
            kit.flat_world((0.03, 0.04, 0.10), 1.0)
            kit.sun(elev=40, azim=60, energy=0.35, color=(0.6, 0.7, 1.0), name="Moon")
        else:
            kit.flat_world((0.55, 0.62, 0.75), 0.6)
            kit.sun(elev=35, azim=-120, energy=4.5, color=(1.0, 0.80, 0.60))
            kit.sun(elev=20, azim=60, energy=0.8, color=(0.6, 0.7, 1.0), name="Rim", angle=10)
        pos, tgt, lens, ortho = VIEWS[v]
        cam = kit.camera(pos, tgt, lens if not ortho else 35)
        if ortho:
            cam.data.type = "ORTHO"
            cam.data.ortho_scale = lens
        w, h = (1800, 1100) if v != "front" else (1100, 1100)
        if v == "top":
            w, h = (1100, 1800)
        kit.render("ship_" + v, w, h, samples=8 if v == "emblem" else 32, transparent=True)


if __name__ == "__main__":
    run(sys.argv[1:] or ["side", "front", "top", "three", "back", "deck", "night"])
