"""Shared helpers for Pelicarn concept/marketing renders (Blender bpy, Cycles CPU).

Run scripts with the bpy venv:  /opt/tools/venv/bin/python tools/art/concept/<script>.py
Renders go to a work folder (default /tmp/concept); paint.py turns them into finished images.
"""
import math
import os
import random

import bpy
import mathutils
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
GAME = os.path.join(ROOT, "game")
OUT = os.environ.get("CONCEPT_OUT", "/tmp/concept")
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 2
    sc.cycles.volume_bounces = 0
    sc.cycles.transparent_max_bounces = 4
    sc.render.threads_mode = "AUTO"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.world = bpy.data.worlds.new("World")
    sc.world.use_nodes = True
    return sc


def import_glb(path, name=None, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Import a GLB under one empty and return the empty."""
    if not os.path.isabs(path):
        path = os.path.join(GAME, path)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new(name or os.path.basename(path), None)
    bpy.context.scene.collection.objects.link(root)
    for o in new:
        if o.parent is None:
            o.parent = root
    root.location = loc
    root.rotation_euler = rot
    root.scale = (scale, scale, scale)
    # Stop any imported animation from moving things at render time.
    for o in new:
        if o.animation_data:
            o.animation_data.action = None
    return root


def bounds(root):
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    bpy.context.view_layer.update()
    for o in [root] + list(root.children_recursive):
        if o.type != "MESH" or o.hide_render:
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            mn = Vector(map(min, mn, w))
            mx = Vector(map(max, mx, w))
    return mn, mx


def sky_world(sun_elev=12.0, sun_rot=40.0, strength=1.0, air=1.0, dust=1.0, ozone=1.0, tint=None):
    """Physical sky light. The visible sky is replaced in paint.py, so this is mostly light."""
    w = bpy.context.scene.world
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "NISHITA"
    except Exception:
        try:
            sky.sky_type = "MULTIPLE_SCATTERING"
        except Exception:
            pass
    for attr, val in (("sun_elevation", math.radians(sun_elev)), ("sun_rotation", math.radians(sun_rot)),
                      ("air_density", air), ("dust_density", dust), ("ozone_density", ozone)):
        if hasattr(sky, attr):
            setattr(sky, attr, val)
    if hasattr(sky, "sun_disc"):
        sky.sun_disc = False
    last = sky.outputs[0]
    if tint:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        nt.links.new(last, mix.inputs[6])
        mix.inputs[7].default_value = (*tint, 1)
        last = mix.outputs[2]
    nt.links.new(last, bg.inputs[0])
    bg.inputs[1].default_value = strength
    nt.links.new(bg.outputs[0], out.inputs[0])
    return sky


def flat_world(color=(0.6, 0.7, 0.85), strength=1.0):
    w = bpy.context.scene.world
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = (*color, 1)
    bg.inputs[1].default_value = strength
    nt.links.new(bg.outputs[0], out.inputs[0])


def sun(elev=12.0, azim=40.0, energy=4.0, color=(1.0, 0.82, 0.6), angle=2.0, name="Sun"):
    """azim: compass direction the light comes FROM (deg, 0 = +Y)."""
    d = bpy.data.lights.new(name, "SUN")
    d.energy = energy
    d.color = color
    d.angle = math.radians(angle)
    o = bpy.data.objects.new(name, d)
    bpy.context.scene.collection.objects.link(o)
    e = math.radians(elev)
    a = math.radians(azim)
    src = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    o.rotation_euler = (-src).to_track_quat("-Z", "Y").to_euler()
    return o


def point(loc, energy=200.0, color=(1.0, 0.7, 0.4), radius=0.2, name="Lamp"):
    d = bpy.data.lights.new(name, "POINT")
    d.energy = energy
    d.color = color
    d.shadow_soft_size = radius
    o = bpy.data.objects.new(name, d)
    o.location = loc
    bpy.context.scene.collection.objects.link(o)
    return o


def area(loc, target, energy=500.0, size=4.0, color=(1, 1, 1), name="Area"):
    d = bpy.data.lights.new(name, "AREA")
    d.energy = energy
    d.size = size
    d.color = color
    o = bpy.data.objects.new(name, d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def camera(loc, target, lens=35.0, name="Cam", shift=(0, 0)):
    c = bpy.data.cameras.new(name)
    c.lens = lens
    c.clip_start = 0.1
    c.clip_end = 20000
    c.shift_x, c.shift_y = shift
    o = bpy.data.objects.new(name, c)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    bpy.context.scene.camera = o
    return o


def mat(name, color, rough=0.6, metal=0.0, emit=None, emit_strength=0.0, sss=0.0, alpha=1.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = emit_strength
    if sss:
        b.inputs["Subsurface Weight"].default_value = sss
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
    return m


def noise_mat(name, c1, c2, scale=4.0, rough=0.8, detail=6.0, bump=0.3, metal=0.0, mix_bias=0.5):
    """Two-colour noise material with bump: rock, ground, weathered wood."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = scale
    nz.inputs["Detail"].default_value = detail
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = max(0.0, mix_bias - 0.15)
    ramp.color_ramp.elements[1].position = min(1.0, mix_bias + 0.15)
    ramp.color_ramp.elements[0].color = (*c1, 1)
    ramp.color_ramp.elements[1].color = (*c2, 1)
    nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = bump
    nt.links.new(nz.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def assign(obj, m):
    obj.data.materials.clear()
    obj.data.materials.append(m)
    return obj


def link(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


def smooth(obj, angle=40):
    for p in obj.data.polygons:
        p.use_smooth = True
    try:
        obj.data.set_sharp_from_angle(angle=math.radians(angle))
    except Exception:
        pass
    return obj


def shadow_catcher(size=400, z=0.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    p = bpy.context.active_object
    p.is_shadow_catcher = True
    return p


def render(name, w=1920, h=1080, samples=None, transparent=False, mist=None, pct=100):
    """Render to OUT/<name>.exr (multilayer: Combined + Mist when mist=(start, depth)).
    paint.py reads it. Mist is 0 near .. 1 far."""
    sc = bpy.context.scene
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = pct
    if samples:
        sc.cycles.samples = samples
    sc.render.film_transparent = transparent
    vl = sc.view_layers[0]
    vl.use_pass_mist = bool(mist)
    vl.use_pass_material_index = bool(mist)
    if mist:
        sc.world.mist_settings.start = mist[0]
        sc.world.mist_settings.depth = mist[1]
        sc.world.mist_settings.falloff = "LINEAR"
    bpy.ops.render.render(write_still=False)
    img = bpy.data.images["Render Result"]
    path = os.path.join(OUT, name + ".png")
    if hasattr(sc.render.image_settings, "media_type"):
        sc.render.image_settings.media_type = "IMAGE"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "8"
    img.save_render(path, scene=sc)
    if mist:
        ims = sc.render.image_settings
        if hasattr(ims, "media_type"):
            ims.media_type = "MULTI_LAYER_IMAGE"
        ims.file_format = "OPEN_EXR_MULTILAYER"
        ims.color_depth = "16"
        img.save_render(os.path.join(OUT, name + ".exr"), scene=sc)
    print("RENDERED", path)
    return path
