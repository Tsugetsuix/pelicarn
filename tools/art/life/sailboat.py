"""A little sailing dinghy for the sea round the islands: rounded hull with a
white rail stripe, a mast, a big mainsail and a jib, a pennant on top.
About 6 m long, bow towards +Y (-Z in Godot). Materials boat_hull and
boat_sail are recoloured per boat by ambient_boat.gd."""
import math
from kit import *


def build():
    hull = mat("boat_hull", hexc("#c0433a"), rough=0.6)
    trim = mat("boat_trim", hexc("#f6f1e4"), rough=0.6)
    wood = mat("boat_wood", hexc("#b07a45"), rough=0.7)
    dark = mat("boat_dark", hexc("#5a3a26"), rough=0.7)
    sail = mat("boat_sail", hexc("#f6f1e4"), rough=0.9)
    flag = mat("boat_flag", hexc("#ffd23a"), rough=0.7)

    root = pivot("Root")
    blob("hull", hull, root, loc=(0, 0, 0.35), size=(1.0, 3.0, 0.6), segs=16)
    # Cut the top flat with a deck and a rail stripe.
    blob("rail", trim, root, loc=(0, 0, 0.62), size=(0.98, 2.92, 0.1), segs=16)
    blob("deck", wood, root, loc=(0, 0, 0.7), size=(0.86, 2.75, 0.05), segs=16)
    box("cabin", trim, root, loc=(0, -0.6, 0.9), size=(0.5, 0.7, 0.22), bevel=0.4)
    box("cabin_roof", dark, root, loc=(0, -0.6, 1.14), size=(0.55, 0.75, 0.04), bevel=0.4)
    for sx in (-1, 1):
        blob("porthole_%d" % sx, mat("boat_glass", hexc("#6fa8c8"), rough=0.2), root,
             loc=(0.5 * sx, -0.6, 0.92), size=(0.02, 0.08, 0.08), segs=8)
    cyl("mast", wood, root, loc=(0, 0.6, 0.7), r=0.06, depth=5.2, verts=8)
    cyl("boom", wood, root, loc=(0, 0.6, 1.5), r=0.045, depth=2.4, rot=(90, 0, 0), verts=8)
    # Mainsail: a triangle between mast and boom.
    import bmesh
    def tri(name, material, pts):
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in pts]
        bm.faces.new(vs)
        bm.faces.new(list(reversed([bm.verts.new(p) for p in pts])))
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(material)
        o.parent = root
        return o
    # Slightly bellied sail: two triangles bent outwards.
    tri("main_a", sail, [(0.0, 0.5, 1.6), (0.0, 0.55, 5.7), (0.35, -0.6, 3.0)])
    tri("main_b", sail, [(0.0, 0.5, 1.6), (0.35, -0.6, 3.0), (0.05, -1.75, 1.6)])
    tri("main_c", sail, [(0.35, -0.6, 3.0), (0.0, 0.55, 5.7), (0.05, -1.75, 1.6)])
    tri("jib", sail, [(0.0, 0.7, 5.2), (0.25, 2.7, 0.8), (0.0, 0.75, 1.2)])
    cyl("stay", trim, root, loc=(0, 0.6, 5.8), r=0.012, depth=5.5, rot=(118, 0, 0), verts=4)
    tri("pennant", flag, [(0.0, 0.6, 5.95), (0.0, 0.6, 5.65), (0.0, -0.3, 5.8)])
    blob("mast_top", mat("boat_brass", hexc("#e0b24a"), rough=0.3, metal=0.7), root, loc=(0, 0.6, 5.92), size=(0.08, 0.08, 0.08), segs=8)
