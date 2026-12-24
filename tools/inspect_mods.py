# Import several tuning part .yft files (with optional ytd) and dump their structure.
# Usage: blender.exe -b -P inspect_mods.py -- <mods_dir> <out.blend> <report.txt> <ytd_name_or_-> <yft1> <yft2> ...
import os
import sys
import traceback

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:]
mods_dir = os.path.abspath(argv[0])
out_blend = os.path.abspath(argv[1])
report = os.path.abspath(argv[2])
ytd_name = argv[3]
yft_names = argv[4:]

lines = []


def P(*a):
    s = ' '.join(str(x) for x in a)
    print(s, flush=True)
    lines.append(s)


bpy.ops.wm.read_factory_settings(use_empty=True)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    traceback.print_exc()

files = [{'name': n} for n in ([ytd_name] if ytd_name not in ('-', '') else []) + yft_names]
P('IMPORT', mods_dir, files)
try:
    res = bpy.ops.sollumz.import_assets(directory=mods_dir, files=files)
    P('RESULT', res)
except Exception:
    traceback.print_exc()

bpy.ops.wm.save_as_mainfile(filepath=out_blend)
P('SAVED', out_blend)

P('\n=== OBJECTS ===')
for o in sorted(bpy.data.objects, key=lambda o: o.name.lower()):
    if o.type == 'MESH':
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
            hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        P(f'MESH {o.name!r:42} parent={(o.parent.name if o.parent else None)!r:30} mesh={o.data.name!r:34} tris={tris:6} bbox_min=({lo.x:.2f},{lo.y:.2f},{lo.z:.2f}) bbox_max=({hi.x:.2f},{hi.y:.2f},{hi.z:.2f}) mats={[m.name if m else None for m in o.data.materials][:6]} mods={[(m.type, getattr(getattr(m, "object", None), "name", None)) for m in o.modifiers]}')
    else:
        P(f'{o.type:9} {o.name!r:42} parent={(o.parent.name if o.parent else None)!r:30} loc={tuple(round(v,2) for v in o.matrix_world.translation)}')

P('\n=== MATERIALS ===')
for m in sorted(bpy.data.materials, key=lambda m: m.name.lower()):
    sp = getattr(m, 'shader_properties', None)
    shader = getattr(sp, 'filename', '') if sp else ''
    bucket = getattr(sp, 'renderbucket', '') if sp else ''
    P(f'MAT {m.name!r:48} shader={shader!r:30} bucket={bucket:6} users={m.users}')
P('\n=== IMAGES ===')
for i in sorted(bpy.data.images, key=lambda i: i.name.lower()):
    if i.size[0] > 0:
        P(f'IMG {i.name!r} {tuple(i.size)} packed={bool(i.packed_file)}')

with open(report, 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines))
P('REPORT', report)
