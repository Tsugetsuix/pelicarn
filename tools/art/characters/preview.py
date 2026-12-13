"""Quick Cycles preview of the grounded character parts (no rig, no export).

    /opt/tools/venv/bin/python -I tools/art/characters/preview.py <out.png> [what] [views]

what:  face (head + eyes + brows + nose + look0 hair), player, elder, npc_heads, ...
views: comma list of yaw degrees (0 = front), default 0,35,90
Renders each view side by side into one PNG (Blender's own Cycles, CPU, few samples).
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.join(HERE, "..", "..", "creature_art"))

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import rig  # noqa: E402


def setup(res=None):
    res = res or tuple(int(v) for v in os.environ.get("PREV_RES", "520x620").split("x"))
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    sc.world = w
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.2
    sun.angle = 0.2
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(30))
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return co


def render(out, target, dist, lens, yaws):
    co = setup()
    co.data.lens = lens
    files = []
    for i, y in enumerate(yaws):
        a = math.radians(y)
        t = Vector(target)
        co.location = t + Vector((math.sin(a) * dist, math.cos(a) * dist, 0.02))
        d = t - co.location
        co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        f = "/tmp/_prev_%d_%d.png" % (os.getpid(), i)
        bpy.context.scene.render.filepath = f
        bpy.ops.render.render(write_still=True)
        files.append(f)
    import subprocess
    code = ("import sys\nfrom PIL import Image\nims=[Image.open(f) for f in sys.argv[2:]]\n"
            "s=Image.new('RGB',(sum(i.width for i in ims),ims[0].height))\nx=0\n"
            "for im in ims:\n    s.paste(im,(x,0)); x+=im.width\ns.save(sys.argv[1])\n")
    subprocess.run(["/usr/bin/python3", "-c", code, out] + files, check=True)
    print("preview", out)


def main():
    out = sys.argv[1]
    what = sys.argv[2] if len(sys.argv) > 2 else "face"
    yaws = [float(v) for v in (sys.argv[3] if len(sys.argv) > 3 else "0,35,90").split(",")]
    rig.reset()
    import build as build_chars
    target, dist, lens = build_chars.preview_parts(what)
    for obj, group, w in rig._parts:
        pass
    render(out, target, dist, lens, yaws)


if __name__ == "__main__":
    main()
