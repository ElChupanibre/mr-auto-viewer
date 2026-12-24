import sys

import bpy

blend = sys.argv[sys.argv.index('--') + 1]
bpy.ops.wm.open_mainfile(filepath=blend)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    pass

seen = set()
for mat in sorted(bpy.data.materials, key=lambda m: m.name.lower()):
    if mat.name in seen:
        continue
    seen.add(mat.name)
    nt = mat.node_tree
    sp = getattr(mat, 'shader_properties', None)
    shader = getattr(sp, 'filename', '') if sp else ''
    bucket = getattr(sp, 'renderbucket', '') if sp else ''
    sol = getattr(mat, 'sollum_type', '')
    if sol != 'sollumz_material_shader':
        continue

    def tex(node_name):
        n = nt.nodes.get(node_name) if nt else None
        if n and n.type == 'TEX_IMAGE' and n.image:
            img = n.image
            return f'{img.name}[{img.size[0]}x{img.size[1]}]'
        return '-'

    print(f'{mat.name!r:55} shader={shader:32} bucket={bucket:6} users={mat.users:2} diff={tex("DiffuseSampler"):48} bump={tex("BumpSampler")}')
