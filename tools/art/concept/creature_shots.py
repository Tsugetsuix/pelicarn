"""Studio portraits of every creature model (transparent PNG each) for the field-guide sheet.

python creature_shots.py [ids...]   -> CONCEPT_OUT/creatures/<id>.png
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402

CREATURES = os.path.join(kit.GAME, "assets", "creatures")


def shoot(cid, size=520, samples=24):
    kit.reset()
    kit.flat_world((0.62, 0.66, 0.74), 0.55)
    kit.sun(elev=40, azim=-130, energy=4.0, color=(1.0, 0.86, 0.70))
    kit.sun(elev=15, azim=70, energy=1.6, color=(0.65, 0.75, 1.0), angle=12, name="Rim")
    root = kit.import_glb(os.path.join(CREATURES, cid, cid + ".glb"), cid)
    # hide the bandage if the model has one
    for o in root.children_recursive:
        if "bandage" in o.name.lower():
            o.hide_render = True
    mn, mx = kit.bounds(root)
    c = (mn + mx) / 2
    ext = max((mx - mn).x, (mx - mn).y, (mx - mn).z)
    # creatures face +Y in Blender after glTF import (-Z in Godot)? Look from front-left, slightly above.
    d = Vector((-0.75, -1.0, 0.45)).normalized()
    dist = ext * 2.3
    cam = kit.camera(c + d * dist * -1 * -1, c, 50)
    cam.location = c + Vector((-0.8, 1.0, 0.45)).normalized() * dist
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    path = kit.render(os.path.join("creatures", cid), size, size, samples=samples, transparent=True)
    return path


if __name__ == "__main__":
    os.makedirs(os.path.join(kit.OUT, "creatures"), exist_ok=True)
    ids = sys.argv[1:] or sorted(d for d in os.listdir(CREATURES) if os.path.isdir(os.path.join(CREATURES, d)))
    for cid in ids:
        if os.path.exists(os.path.join(CREATURES, cid, cid + ".glb")):
            shoot(cid)
