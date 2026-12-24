# Blender 4.5 + Sollumz 2.9.1: import a GTA V vehicle (.ytd + .yft) and export GLB.
# Usage: blender.exe -b -P import_vehicle.py -- <file.ytd> <file.yft> <out.glb> [preview.png]
import json
import math
import os
import sys
import traceback

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
def opt_path(index):
    if len(argv) <= index or not argv[index] or argv[index] == '-':
        return None
    return os.path.abspath(argv[index])


ytd_path = os.path.abspath(argv[0])
yft_path = os.path.abspath(argv[1])
out_glb = opt_path(2)
preview_png = opt_path(3)
save_blend = opt_path(4)

bpy.ops.wm.read_factory_settings(use_empty=True)

print('ADDON', flush=True)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    traceback.print_exc()


def report(tag):
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    print(f'--- {tag} ---', flush=True)
    print('objects', len(bpy.data.objects), 'meshes', len(meshes), flush=True)
    if meshes:
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        tris = 0
        for o in meshes:
            for c in o.bound_box:
                p = o.matrix_world @ Vector(c)
                lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
                hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
            try:
                tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
            except Exception:
                pass
        print('bounds min', tuple(round(v, 3) for v in lo), 'max', tuple(round(v, 3) for v in hi), flush=True)
        print('size', tuple(round(v, 3) for v in (hi - lo)), 'triangles~', tris, flush=True)
    for o in bpy.data.objects[:80]:
        parent = o.parent.name if o.parent else '-'
        mats = []
        if o.type == 'MESH':
            mats = [m.name if m else None for m in o.data.materials]
        st = getattr(o, 'sollum_type', '')
        print(f'  {o.type:9} {o.name!r:45} parent={parent!r:35} sollum={st} mats={mats[:4]}', flush=True)
    print('materials', [m.name for m in bpy.data.materials][:40], flush=True)
    print('images', [(i.name, tuple(i.size), i.channels, i.packed_file is not None) for i in bpy.data.images][:30], flush=True)


directory = os.path.dirname(yft_path)
files = [{'name': os.path.basename(ytd_path)}, {'name': os.path.basename(yft_path)}]
print('IMPORT', directory, files, flush=True)
try:
    res = bpy.ops.sollumz.import_assets(directory=directory, files=files)
    print('IMPORT RESULT', res, flush=True)
except Exception:
    traceback.print_exc()

# if ytd import failed (e.g. missing), try yft only too
if not any(o.type == 'MESH' for o in bpy.data.objects):
    print('RETRY yft only', flush=True)
    try:
        res = bpy.ops.sollumz.import_assets(directory=directory, files=[{'name': os.path.basename(yft_path)}])
        print('IMPORT RESULT 2', res, flush=True)
    except Exception:
        traceback.print_exc()

report('after import')

if save_blend:
    os.makedirs(os.path.dirname(save_blend), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=save_blend)
    print('SAVED_BLEND', save_blend, flush=True)

# list add-on data and scene stats
try:
    print('images total', len(bpy.data.images), flush=True)
except Exception:
    pass

if out_glb and any(o.type == 'MESH' for o in bpy.data.objects):
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    # Remove non-mesh helper objects that are not needed for a static viewer.
    # (collections/empties used by Sollumz for the vehicle skeleton are retained unless they are collision helpers)
    try:
        bpy.ops.export_scene.gltf(
            filepath=out_glb,
            export_format='GLB',
            use_selection=False,
            export_apply=True,
            export_yup=True,
            export_cameras=False,
            export_lights=False,
            export_animations=False,
            export_extras=False,
        )
        print('EXPORTED', out_glb, os.path.getsize(out_glb), flush=True)
    except Exception:
        traceback.print_exc()

if preview_png:
    try:
        scene = bpy.context.scene
        world = bpy.data.worlds.new('World')
        world.use_nodes = True
        bg = world.node_tree.nodes.get('Background')
        bg.inputs['Color'].default_value = (0.04, 0.045, 0.05, 1)
        bg.inputs['Strength'].default_value = 1.0
        scene.world = world
        bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
        ground = bpy.context.active_object
        gm = bpy.data.materials.new('Ground')
        gm.use_nodes = True
        gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.13, 0.14, 0.15, 1)
        gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.6
        ground.data.materials.append(gm)
        cam_data = bpy.data.cameras.new('Cam')
        cam = bpy.data.objects.new('Cam', cam_data)
        scene.collection.objects.link(cam)
        scene.camera = cam
        # figure centre/size
        meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o is not ground]
        lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
        for o in meshes:
            for c in o.bound_box:
                p = o.matrix_world @ Vector(c)
                lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
                hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
        center = (lo + hi) / 2
        size = hi - lo
        reach = max(size.x, size.y, size.z, 0.5)
        cam.location = (center.x + reach * 1.5, center.y - reach * 1.7, center.z + reach * 0.75)
        cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
        cam_data.lens = 55
        def area(name, loc, energy, sz, color):
            ld = bpy.data.lights.new(name, 'AREA'); ld.energy = energy; ld.size = sz; ld.color = color
            lo_ = bpy.data.objects.new(name, ld); scene.collection.objects.link(lo_); lo_.location = loc
            lo_.rotation_euler = (center - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        area('Key', center + Vector((reach, -reach, reach * 1.5)), 1200, reach * 1.2, (1, 0.96, 0.9))
        area('Fill', center + Vector((-reach * 1.4, -reach * 0.6, reach)), 500, reach * 1.8, (0.85, 0.9, 1))
        scene.render.engine = 'CYCLES'
        scene.cycles.device = 'CPU'
        scene.cycles.samples = 48
        scene.cycles.use_denoising = True
        scene.render.resolution_x = 960
        scene.render.resolution_y = 720
        scene.render.image_settings.file_format = 'PNG'
        scene.render.filepath = preview_png
        os.makedirs(os.path.dirname(preview_png), exist_ok=True)
        bpy.ops.render.render(write_still=True)
        print('RENDERED', preview_png, flush=True)
    except Exception:
        traceback.print_exc()
