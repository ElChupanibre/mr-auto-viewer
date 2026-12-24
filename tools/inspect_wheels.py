import bpy
import sys
from mathutils import Vector

blend = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.open_mainfile(filepath=blend)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    pass

print('--- wheel-like objects ---')
for o in bpy.data.objects:
    if any(k in o.name.lower() for k in ('wheel', 'hub', 'tire', 'suspension')):
        loc = o.matrix_world.translation
        dims = o.dimensions if o.type == 'MESH' else None
        print(
            f'{o.name!r:30} type={o.type:9} parent={(o.parent.name if o.parent else None)!r} '
            f'ptype={o.parent_type} pbone={o.parent_bone!r} loc=({loc.x:.2f},{loc.y:.2f},{loc.z:.2f}) '
            f'dims={tuple(round(v,2) for v in dims) if dims else None} '
            f'vis={o.visible_get()} hide_render={o.hide_render} hide_vp={o.hide_viewport} '
            f'mods={[(m.name, m.type, getattr(getattr(m, "object", None), "name", None)) for m in o.modifiers]} '
            f'vg={[g.name for g in o.vertex_groups][:6]} cols={[c.name for c in o.users_collection]}'
        )
print('--- scene objects count', len(bpy.context.scene.objects), 'all', len(bpy.data.objects))
print('--- view layer collections ---')
for c in bpy.context.view_layer.layer_collection.children:
    print('  ', c.name, 'exclude=', c.exclude, 'hide=', c.hide_viewport, 'holdout=', c.holdout, 'indirect=', c.indirect_only)
print('--- armatures ---')
for o in bpy.data.objects:
    if o.type == 'ARMATURE':
        print(o.name, 'bones', len(o.data.bones), 'parent', o.parent.name if o.parent else None, 'loc', tuple(round(v,2) for v in o.matrix_world.translation), 'scale', tuple(round(v,2) for v in o.matrix_world.to_scale()))
print('--- scenes ---')
for s in bpy.data.scenes:
    print(s.name, 'objects', len(s.objects))
