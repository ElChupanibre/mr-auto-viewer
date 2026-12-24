import bpy
import os
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:]
base_blend = os.path.abspath(argv[0]) if len(argv) > 0 else os.path.abspath('chry300-processed.blend')
mod_blend = os.path.abspath(argv[1]) if len(argv) > 1 else os.path.abspath('mods-probe.blend')


def bbox(obj, evaluated=False):
    dg = bpy.context.evaluated_depsgraph_get()
    if evaluated:
        eo = obj.evaluated_get(dg)
        me = eo.to_mesh()
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        for v in me.vertices:
            p = eo.matrix_world @ v.co
            lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
            hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
        eo.to_mesh_clear()
    else:
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        for v in obj.data.vertices:
            p = obj.matrix_world @ v.co
            lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
            hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
    return tuple(round(v, 3) for v in lo), tuple(round(v, 3) for v in hi)


print('=== BASE ===')
bpy.ops.wm.open_mainfile(filepath=base_blend)
for o in bpy.data.objects:
    if o.type == 'MESH':
        print('BASE', o.name, bbox(o), 'tris', sum(len(p.vertices) - 2 for p in o.data.polygons))

print('=== MOD PROBE ===')
bpy.ops.wm.open_mainfile(filepath=mod_blend)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    pass
for o in bpy.data.objects:
    if o.type == 'MESH':
        print('MOD', o.name, 'raw', bbox(o), 'eval', bbox(o, True), 'vgroups', [(g.name, g.index) for g in o.vertex_groups], 'parent', o.parent.name if o.parent else None, 'parent_type', o.parent_type)
        print('   modifiers', [(m.name, m.type, getattr(getattr(m, 'object', None), 'name', None), getattr(m, 'use_vertex_groups', None)) for m in o.modifiers])
        print('   matrix_world', [round(v, 3) for row in o.matrix_world for v in row])
        for arm in [m.object for m in o.modifiers if m.type == 'ARMATURE' and m.object]:
            print('   ARMATURE', arm.name, 'bones', len(arm.data.bones))
            for b in arm.data.bones[:40]:
                h = b.head_local
                print('     bone', b.name, 'head', (round(h.x, 3), round(h.y, 3), round(h.z, 3)))
