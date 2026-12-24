# Import vehicle (for inspection) and dump a detailed report; saves .blend for fast iterations.
# Usage: blender.exe -b -P inspect_vehicle.py -- <ytd> <yft> <out.blend> <report.txt>
import os
import sys
import traceback

import bpy

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
ytd_path = os.path.abspath(argv[0])
yft_path = os.path.abspath(argv[1])
out_blend = os.path.abspath(argv[2]) if len(argv) > 2 else None
report_path = os.path.abspath(argv[3]) if len(argv) > 3 else None

out_lines = []


def P(*args):
    s = ' '.join(str(a) for a in args)
    print(s, flush=True)
    out_lines.append(s)


bpy.ops.wm.read_factory_settings(use_empty=True)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    traceback.print_exc()

directory = os.path.dirname(yft_path)
files = [{'name': os.path.basename(ytd_path)}, {'name': os.path.basename(yft_path)}]
res = bpy.ops.sollumz.import_assets(directory=directory, files=files)
P('IMPORT RESULT', res)

if out_blend:
    bpy.ops.wm.save_as_mainfile(filepath=out_blend)
    P('SAVED', out_blend)

# ---------------- objects ----------------
P('\n=== OBJECTS ===')
tot_tris = 0
for o in sorted(bpy.data.objects, key=lambda o: o.name.lower()):
    kind = o.type
    extra = ''
    if kind == 'MESH':
        me = o.data
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        tot_tris += tris
        extra = f'mesh={me.name!r} verts={len(me.vertices)} polys={len(me.polygons)} tris={tris} mats={[m.name if m else None for m in me.materials]}'
        attrs = [a.name for a in me.attributes]
        extra += f' attrs={attrs}'
    elif kind == 'ARMATURE':
        extra = f'bones={len(o.data.bones)}'
    st = getattr(o, 'sollum_type', '')
    cols = [c.name for c in o.users_collection]
    P(f'{kind:9} {o.name!r:42} parent={(o.parent.name if o.parent else None)!r:36} sollum={st!r} hide={o.hide_viewport}/{o.hide_render} cols={cols} {extra}')
P('TOTAL tris', tot_tris)

# ---------------- attributes of key meshes ----------------
P('\n=== VERTEX ATTRS (some meshes) ===')
for name in ('bodyshell', 'bodyshell_very_high', 'door_dside_f', 'door_dside_f_very_high', 'windscreen', 'wheel_lf', 'bodyshell.col'):
    ob = bpy.data.objects.get(name)
    if not ob or ob.type != 'MESH':
        continue
    me = ob.data
    P('mesh', ob.name, 'attrs', [(a.name, a.data_type, a.domain) for a in me.attributes])
    P('  uv layers', [uv.name for uv in me.uv_layers], 'color attrs', [a.name for a in me.color_attributes])

# ---------------- materials ----------------
P('\n=== MATERIALS ===')


def val(v):
    try:
        return [round(x, 3) for x in v]
    except TypeError:
        try:
            return round(v, 3)
        except TypeError:
            return v


for m in sorted(bpy.data.materials, key=lambda m: m.name.lower()):
    sp = getattr(m, 'shader_properties', None)
    shader = getattr(sp, 'filename', None) if sp else None
    shname = getattr(sp, 'name', None) if sp else None
    bucket = getattr(sp, 'renderbucket', None) if sp else None
    users = m.users
    P(f'MAT {m.name!r} users={users} shader_filename={shader!r} shader_name={shname!r} bucket={bucket} sollum={getattr(m, "sollum_type", None)}')
    nt = m.node_tree
    if not nt:
        continue
    P('  nodes:', [(n.name, n.type, n.label) for n in nt.nodes])
    for n in nt.nodes:
        if n.type == 'TEX_IMAGE':
            img = n.image
            P(f'  TEX node={n.name!r} label={n.label!r} img={(img.name if img else None)!r} size={tuple(img.size) if img else None} cs={img.colorspace_settings.name if img else None} packed={bool(img.packed_file) if img else None} fp={(img.filepath if img else None)!r}')
            try:
                tp = n.texture_properties
                P('      texprops', {k: getattr(tp, k) for k in ('embedded',)})
            except Exception:
                pass
        elif n.type == 'BSDF_PRINCIPLED':
            vals = {}
            for key in ('Base Color', 'Metallic', 'Roughness', 'Alpha', 'Normal', 'Emission Color', 'Emission Strength', 'Coat Weight', 'Coat Roughness', 'Specular IOR Level', 'Transmission Weight', 'IOR'):
                inp = n.inputs.get(key)
                if inp is not None:
                    links = inp.links
                    if links:
                        vals[key] = f'<- {links[0].from_node.name}.{links[0].from_socket.name}'
                    else:
                        vals[key] = val(inp.default_value)
            P('  BSDF', vals)
        elif n.type in ('GROUP', 'GROUP_INPUT', 'GROUP_OUTPUT'):
            P(f'  {n.type} {n.name!r} tree={getattr(getattr(n, "node_tree", None), "name", None)!r}')
            if n.type == 'GROUP':
                for inp in n.inputs:
                    if inp.links:
                        P(f'      in {inp.name}: <- {inp.links[0].from_node.name}.{inp.links[0].from_socket.name}')
    # links that enter BSDF or output
    bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'), None)
    if bsdf:
        for inp in bsdf.inputs:
            if inp.links:
                L = inp.links[0]
                P(f'  LINK bsdf.{inp.name} <- {L.from_node.name}.{L.from_socket.name}')
    if out:
        for inp in out.inputs:
            if inp.links:
                L = inp.links[0]
                P(f'  LINK output.{inp.name} <- {L.from_node.name}.{L.from_socket.name}')

# ---------------- images ----------------
P('\n=== IMAGES ===')
for img in sorted(bpy.data.images, key=lambda i: i.name.lower()):
    P(f'IMG {img.name!r} size={tuple(img.size)} ch={img.channels} packed={bool(img.packed_file)} fp={img.filepath!r} fmt={img.file_format} cs={img.colorspace_settings.name}')

# ---------------- Sollumz paint info ----------------
P('\n=== PAINT/MISC ===')
try:
    from bl_ext.user_default.sollumz.ydr.shader_materials import ShaderManager
    P('veh_paints', sorted(getattr(ShaderManager, 'veh_paints', [])))
    P('tint_colour1_shaders', sorted(getattr(ShaderManager, 'tint_colour1_shaders', [])))
except Exception:
    traceback.print_exc()

if report_path:
    os.makedirs(os.path.dirname(report_path), exist_ok=True)
    with open(report_path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out_lines))
    P('REPORT', report_path)
