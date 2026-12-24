# Import all tuning part .yft files (plus the base .ytd for texture names) and export one
# texture-less GLB where every part is a separate node named "mod_<part>".
# The web viewer remaps materials to the base car's materials by (stable) name, so the
# parts share the car's textures and react to the paint-colour picker.
#
# Usage:
#   blender.exe -b -P convert_mods_glb.py -- <staging_dir> <out.glb>
import hashlib
import json
import os
import re
import struct
import sys
import traceback
import xml.etree.ElementTree as ET

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:]
mods_dir = os.path.abspath(argv[0])
out_glb = os.path.abspath(argv[1])
PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
base_blend = os.path.abspath(argv[2]) if len(argv) > 2 else os.path.join(PROJECT_ROOT, 'tools', 'chry300-imported.blend')
carcols_meta = os.path.abspath(argv[3]) if len(argv) > 3 else os.path.join(PROJECT_ROOT, 'extracted', 'chry300', 'data', 'carcols.meta')
base_glb = os.path.abspath(argv[4]) if len(argv) > 4 else os.path.join(PROJECT_ROOT, 'models', 'chry300.glb')

# Material names already present in the base car GLB: the viewer will remap such
# mod materials to the base ones (shared textures and recolourable paint).
base_material_names = set()
if os.path.exists(base_glb):
    raw = open(base_glb, 'rb').read()
    if raw[:4] == b'glTF':
        chunk_len = struct.unpack_from('<I', raw, 12)[0]
        gj = json.loads(raw[20:20 + chunk_len].decode('utf-8'))
        base_material_names = {m.get('name') for m in gj.get('materials', []) if m.get('name')}
print('BASE MATERIAL NAMES', len(base_material_names), flush=True)

# ---------------------------------------------------------------------------
# Base-vehicle bone heads (mod parts are authored around their attach bone)
# ---------------------------------------------------------------------------
bone_heads = {}
if os.path.exists(base_blend):
    bpy.ops.wm.open_mainfile(filepath=base_blend)
    arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE' and o.name == 'chry300'), None)
    if arm is None:
        arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE'), None)
    if arm is not None:
        for b in arm.data.bones:
            bone_heads[b.name] = (arm.matrix_world @ b.head_local).copy()
    print('BASE BONES', len(bone_heads), flush=True)

# ---------------------------------------------------------------------------
# Modkit metadata: model -> attach bone / mod type / turnOffBones
# ---------------------------------------------------------------------------
mod_meta = {}
if os.path.exists(carcols_meta):
    root = ET.parse(carcols_meta).getroot()
    for kit in root.findall('.//Kits/Item'):
        for item in kit.findall('visibleMods/Item'):
            mn = (item.findtext('modelName') or '').strip()
            if not mn:
                continue
            mod_meta[mn] = {
                'type': (item.findtext('type') or '').strip(),
                'bone': (item.findtext('bone') or 'chassis').strip(),
                'label': (item.findtext('modShopLabel') or '').strip(),
                'off': [x.text.strip() for x in item.findall('turnOffBones/Item') if x.text],
            }
    print('MOD META', len(mod_meta), flush=True)

DEFAULT_PAINT_HEX = '#6d0f16'
MAT_PREFIX = {'glass': 'Glass', 'metal': 'Chrome', 'tire': 'Tire', 'emissive': 'Light', 'generic': 'Mat'}


def srgb_to_linear(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgb(h):
    h = h.lstrip('#')
    return tuple(srgb_to_linear(int(h[i:i + 2], 16)) for i in (0, 2, 4))


PAINT_RGB = hex_to_rgb(DEFAULT_PAINT_HEX)


def safe_name(text):
    return re.sub(r'[^A-Za-z0-9]+', '_', text).strip('_')


def stable_name(kind, key, diff_name, fb):
    if kind == 'paint':
        return 'Paint_Body'
    suffix = safe_name((diff_name or '').rsplit('.', 1)[0]) if diff_name else 'flat'
    for bad in ('paint', 'body', 'primary', 'exterior', 'кузов'):
        suffix = re.sub(bad, '', suffix, flags=re.I)
    suffix = suffix.strip('_') or 'mat'
    digest = hashlib.sha1(repr(key).encode('utf-8')).hexdigest()[:8]
    return f'{MAT_PREFIX[kind]}_{suffix}_{digest}'


bpy.ops.wm.read_factory_settings(use_empty=True)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    traceback.print_exc()

yft_files = sorted(f for f in os.listdir(mods_dir) if f.lower().endswith('.yft'))
ytd_files = sorted(f for f in os.listdir(mods_dir) if f.lower().endswith('.ytd'))
files = [{'name': n} for n in ytd_files + yft_files]
print('IMPORT', mods_dir, 'ytd:', ytd_files, 'yft:', yft_files, flush=True)
res = bpy.ops.sollumz.import_assets(directory=mods_dir, files=files)
print('IMPORT RESULT', res, flush=True)

# ---------------------------------------------------------------------------
# Remove collision helpers
# ---------------------------------------------------------------------------
for obj in list(bpy.data.objects):
    low = obj.name.lower()
    if low.endswith('.col') or '.col.' in low:
        bpy.data.objects.remove(obj, do_unlink=True)

# ---------------------------------------------------------------------------
# Image resolution / material classification (must match convert_vehicle_glb.py)
# ---------------------------------------------------------------------------
image_by_lower = {}
for img in bpy.data.images:
    if img.size[0] > 0 and img.size[1] > 0:
        image_by_lower[img.name.lower()] = img
        image_by_lower.setdefault(img.name.lower().rsplit('.', 1)[0], img)


def resolve_image(img):
    if img is None:
        return None
    if img.size[0] > 0 and img.size[1] > 0:
        return img
    key = img.name.lower()
    if key in image_by_lower:
        return image_by_lower[key]
    return image_by_lower.get(key.rsplit('.', 1)[0])


def get_node_image(mat, node_name):
    nt = mat.node_tree
    if nt is None:
        return None
    n = nt.nodes.get(node_name)
    if n is not None and n.type == 'TEX_IMAGE':
        return resolve_image(n.image)
    return None


def shader_of(mat):
    sp = getattr(mat, 'shader_properties', None)
    return (getattr(sp, 'filename', '') or '').lower()


def bucket_of(mat):
    sp = getattr(mat, 'shader_properties', None)
    return (getattr(sp, 'renderbucket', '') or '').upper()


def classify(mat):
    shader = shader_of(mat)
    name = (mat.name or '').lower()
    if shader.startswith('vehicle_paint'):
        return 'paint'
    if 'vehglass' in shader:
        return 'glass'
    if 'lightsemissive' in shader or 'dash_emissive' in shader:
        return 'emissive'
    if 'vehicle_tire' in shader:
        return 'tire'
    if 'vehicle_mesh' in shader and re.search(r'chrom|chrome|alloy|steel|iron|metal', name):
        return 'metal'
    return 'generic'


def fallback_color(mat):
    name = (mat.name or '').lower()
    if 'black' in name or 'dinghy' in name:
        return (0.012, 0.012, 0.014)
    if 'smallspecmap' in name:
        return (0.04, 0.04, 0.045)
    if 'detail2' in name:
        return (0.10, 0.10, 0.11)
    if 'licenseplate' in name:
        return (0.72, 0.72, 0.70)
    if name == 'default':
        return (0.035, 0.035, 0.04)
    return (0.16, 0.16, 0.18)


# ---------------------------------------------------------------------------
# Create flat, texture-less materials with names identical to the base GLB
# ---------------------------------------------------------------------------
new_mats = {}
mat_map = {}


def make_flat_material(old):
    kind = classify(old)
    diff = get_node_image(old, 'DiffuseSampler')
    if diff is None and 'carbon' in (old.name or '').lower():
        # Generic GTA carbon texture is missing from the YTD; reuse the car's carbon map
        # so the material gets the same stable name as in the base car.
        diff = image_by_lower.get('6carbon.dds') or image_by_lower.get('6carbon3.dds')
    bump = get_node_image(old, 'BumpSampler')
    bucket = bucket_of(old)
    diff_name = diff.name if diff is not None else None
    bump_name = bump.name if bump is not None else None
    fb = fallback_color(old)

    if kind in ('paint', 'glass'):
        key = (kind,) if kind == 'paint' else ('glass', diff_name)
    elif kind == 'metal':
        key = ('metal', diff_name, bump_name)
    elif kind == 'tire':
        key = ('tire', diff_name)
    elif kind == 'emissive':
        key = ('emissive', diff_name, bucket)
    else:
        key = ('generic', diff_name, bump_name, bucket, None if diff else fb)

    if key in new_mats:
        return new_mats[key]

    name = stable_name(kind, key, diff_name, fb)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    for n in list(nt.nodes):
        if n.type not in ('BSDF_PRINCIPLED', 'OUTPUT_MATERIAL'):
            nt.nodes.remove(n)

    # Mod-only materials keep their diffuse/normal textures; materials shared with
    # the base car stay texture-less (the viewer remaps them by name).
    with_textures = name not in base_material_names
    if with_textures and diff is not None and kind != 'paint':
        texn = nt.nodes.new('ShaderNodeTexImage')
        texn.image = diff
        texn.label = diff.name
        texn.location = (-420, 200)
        try:
            diff.colorspace_settings.name = 'sRGB'
        except Exception:
            pass
        nt.links.new(texn.outputs['Color'], bsdf.inputs['Base Color'])
        if kind == 'emissive' and 'Emission Color' in bsdf.inputs:
            nt.links.new(texn.outputs['Color'], bsdf.inputs['Emission Color'])
        if bucket == 'ALPHA' and kind in ('generic', 'emissive'):
            nt.links.new(texn.outputs['Alpha'], bsdf.inputs['Alpha'])
    if with_textures and bump is not None and kind != 'paint':
        texb = nt.nodes.new('ShaderNodeTexImage')
        texb.image = bump
        texb.label = bump.name
        texb.location = (-700, -300)
        try:
            bump.colorspace_settings.name = 'Non-Color'
        except Exception:
            pass
        nm = nt.nodes.new('ShaderNodeNormalMap')
        nm.location = (-380, -300)
        nt.links.new(texb.outputs['Color'], nm.inputs['Color'])
        nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])

    if kind == 'paint':
        bsdf.inputs['Base Color'].default_value = (*PAINT_RGB, 1.0)
        bsdf.inputs['Metallic'].default_value = 0.8
        bsdf.inputs['Roughness'].default_value = 0.26
        m.use_backface_culling = True
    elif kind == 'glass':
        bsdf.inputs['Base Color'].default_value = (*hex_to_rgb('#0b1016'), 1.0)
        bsdf.inputs['Roughness'].default_value = 0.06
        bsdf.inputs['Alpha'].default_value = 0.38
        m.use_backface_culling = False
    elif kind == 'metal':
        bsdf.inputs['Base Color'].default_value = (0.55, 0.56, 0.58, 1.0)
        bsdf.inputs['Metallic'].default_value = 1.0
        bsdf.inputs['Roughness'].default_value = 0.16
    elif kind == 'tire':
        bsdf.inputs['Base Color'].default_value = (0.012, 0.012, 0.013, 1.0)
        bsdf.inputs['Metallic'].default_value = 0.15
        bsdf.inputs['Roughness'].default_value = 0.72
    elif kind == 'emissive':
        bsdf.inputs['Base Color'].default_value = (*fb, 1.0)
        if 'Emission Color' in bsdf.inputs:
            bsdf.inputs['Emission Color'].default_value = (*fb, 1.0)
            bsdf.inputs['Emission Strength'].default_value = 1.0
        bsdf.inputs['Roughness'].default_value = 0.25
        m.use_backface_culling = False
    else:
        bsdf.inputs['Base Color'].default_value = (*fb, 1.0)
        lname = (old.name or '').lower()
        if 'carbon' in lname:
            bsdf.inputs['Metallic'].default_value = 0.35
            bsdf.inputs['Roughness'].default_value = 0.32
        elif any(x in lname for x in ('leather', 'interior', 'plastic')):
            bsdf.inputs['Roughness'].default_value = 0.72
        else:
            bsdf.inputs['Roughness'].default_value = 0.5
        m.use_backface_culling = bucket != 'ALPHA'

    new_mats[key] = m
    return m


material_aliases = {}
base_carbon = next((n for n in sorted(base_material_names) if n.startswith('Mat_6carbon_')), None)
for old in list(bpy.data.materials):
    try:
        newm = make_flat_material(old)
        mat_map[old] = newm
        # Flat carbon-like fallbacks (missing generic GTA carbon texture) reuse the base carbon map.
        if base_carbon and newm.name not in base_material_names and newm.name.startswith('Mat_flat_'):
            bsdf = newm.node_tree.nodes.get('Principled BSDF') if newm.node_tree else None
            metal = bsdf.inputs['Metallic'].default_value if bsdf and 'Metallic' in bsdf.inputs else 0.0
            if metal >= 0.3:
                material_aliases[newm.name] = base_carbon
    except Exception:
        traceback.print_exc()
        mat_map[old] = old

for obj in bpy.data.objects:
    if obj.type != 'MESH':
        continue
    for slot in obj.material_slots:
        if slot.material is not None:
            slot.material = mat_map.get(slot.material, slot.material)

# ---------------------------------------------------------------------------
# Identify visual meshes by their part armature
# ---------------------------------------------------------------------------
visible_parts = {}
mesh_objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']


def part_name_for(obj):
    # Sollumz puts each fragment's visuals under <armature>.mesh and adds an Armature modifier
    for mod in obj.modifiers:
        if mod.type == 'ARMATURE' and mod.object is not None:
            return mod.object.name
    parent = obj.parent
    while parent is not None:
        if parent.type == 'ARMATURE':
            return parent.name
        parent = parent.parent
    return obj.name


for obj in mesh_objs:
    part = part_name_for(obj)
    visible_parts.setdefault(part, []).append(obj)

print('PARTS', sorted(visible_parts.keys()), flush=True)

# ---------------------------------------------------------------------------
# Bake armature deformation and join each part into one static mesh
# ---------------------------------------------------------------------------
dg = bpy.context.evaluated_depsgraph_get()
baked = []
for obj in mesh_objs:
    eo = obj.evaluated_get(dg)
    try:
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=dg)
    except Exception:
        traceback.print_exc()
        me = obj.data.copy()
    baked.append((obj, me, eo.matrix_world.copy()))

for obj, me, mw in baked:
    obj.modifiers.clear()
    for c in list(obj.constraints):
        obj.constraints.remove(c)
    try:
        obj.animation_data_clear()
        obj.vertex_groups.clear()
    except Exception:
        pass
    obj.data = me
    obj.parent = None
    obj.matrix_world = mw

for obj in list(bpy.data.objects):
    if obj.type != 'MESH':
        bpy.data.objects.remove(obj, do_unlink=True)


def dedupe_slots(obj):
    me = obj.data
    mats = list(me.materials)
    if not mats:
        return
    remap = {}
    new_mats_list = []
    new_indices = []
    for poly in me.polygons:
        old = poly.material_index
        mat = mats[old] if 0 <= old < len(mats) else None
        key = mat.name if mat is not None else None
        if key not in remap:
            remap[key] = len(new_mats_list)
            new_mats_list.append(mat)
        new_indices.append(remap[key])
    me.materials.clear()
    for m in new_mats_list:
        me.materials.append(m)
    for poly, idx in zip(me.polygons, new_indices):
        poly.material_index = idx


final_parts = []
for part, objs in sorted(visible_parts.items()):
    objs = [o for o in objs if o.name in bpy.data.objects]
    if not objs:
        continue
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = 'mod_' + safe_name(part)
    obj.data.name = obj.name
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    dedupe_slots(obj)
    # Position at the base vehicle's attach bone (game attaches mod parts to these bones).
    meta = mod_meta.get(part, {})
    bone = meta.get('bone', 'chassis')
    offset = bone_heads.get(bone)
    if offset is not None and offset.length > 1e-6:
        for v in obj.data.vertices:
            v.co.x += offset.x
            v.co.y += offset.y
            v.co.z += offset.z
        obj.data.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for v in obj.data.vertices:
        p = obj.matrix_world @ v.co
        lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
        hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print('PART', obj.name, 'bone', bone, 'offset', tuple(round(x, 2) for x in (offset if offset is not None else (0, 0, 0))),
          'tris', tris, 'bbox', tuple(round(v, 2) for v in lo), tuple(round(v, 2) for v in hi),
          'mats', [m.name if m else None for m in obj.data.materials], flush=True)
    final_parts.append(obj)

try:
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
except Exception:
    traceback.print_exc()

print('FINAL MATERIALS', sorted({m.name for m in bpy.data.materials if m.users > 0}), flush=True)
used_images = {n.image for m in bpy.data.materials if m.node_tree for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image}
print('USED IMAGES', len(used_images), flush=True)
for img in sorted(used_images, key=lambda i: -(i.size[0] * i.size[1])):
    w, h = img.size
    if max(w, h) > 2048:
        k = 2048.0 / float(max(w, h))
        nw, nh = max(1, int(round(w * k))), max(1, int(round(h * k)))
        try:
            img.scale(nw, nh)
            print('resized', img.name, f'{w}x{h} -> {nw}x{nh}', flush=True)
        except Exception as e:
            print('resize failed', img.name, e, flush=True)

# ---------------------------------------------------------------------------
# Write the mods manifest consumed by the web viewer
# ---------------------------------------------------------------------------
TYPE_TITLES = {
    'VMT_BUMPER_F': 'Передний бампер',
    'VMT_BUMPER_R': 'Задний бампер',
    'VMT_GRILL': 'Решётка',
    'VMT_BONNET': 'Капот',
    'VMT_SKIRT': 'Пороги',
    'VMT_SPOILER': 'Спойлер',
    'VMT_ROOF': 'Крыша',
    'VMT_CHASSIS': 'Каркас',
    'VMT_EXHAUST': 'Выхлоп',
}
TYPE_ORDER = ['VMT_BUMPER_F', 'VMT_BUMPER_R', 'VMT_GRILL', 'VMT_BONNET', 'VMT_SKIRT',
              'VMT_SPOILER', 'VMT_ROOF', 'VMT_CHASSIS', 'VMT_EXHAUST']
LABELS = {
    'chry300_roof': 'Крыша',
    'chry300_strip': 'Полоса',
    'chry300_cage': 'Каркас',
    'chry300_exh1': 'Выхлоп',
}
BASE_HIDE_BY_TYPE = {
    'VMT_BUMPER_F': ['bumper_f'],
    'VMT_BUMPER_R': ['bumper_r'],
    'VMT_BONNET': ['bonnet'],
}


def part_label(part):
    if part in LABELS:
        return LABELS[part]
    m = re.search(r'(\d+)$', part)
    return 'Вариант ' + m.group(1) if m else part


groups = {}
for obj in final_parts:
    part = obj.name[4:] if obj.name.startswith('mod_') else obj.name
    meta_part = part
    meta = mod_meta.get(meta_part)
    if not meta:
        # Blender may append .001/.002 and safe_name turns it into _001/_002.
        candidate = re.sub(r'_\d{3}$', '', part)
        if candidate != part:
            meta = mod_meta.get(candidate)
            if meta:
                meta_part = candidate
    if not meta:
        continue
    typ = meta.get('type') or 'VMT_OTHER'
    hide = set(meta.get('off') or [])
    hide.update(BASE_HIDE_BY_TYPE.get(typ, []))
    group = groups.setdefault(typ, {
        'id': typ,
        'title': TYPE_TITLES.get(typ, typ),
        'parts': [],
    })
    group['parts'].append({
        'node': obj.name,
        'label': part_label(meta_part),
        'hide': sorted(hide),
    })


def _natural_key(p):
    return [int(t) if t.isdigit() else t.lower() for t in re.split(r'(\d+)', p['label'])]


manifest_groups = []
for typ in TYPE_ORDER + [t for t in groups if t not in TYPE_ORDER]:
    if typ in groups:
        g = groups[typ]
        g['parts'].sort(key=_natural_key)
        manifest_groups.append(g)

site_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
manifest = {
    'file': os.path.relpath(out_glb, site_root).replace('\\', '/'),
    'groups': manifest_groups,
    'aliases': material_aliases,
}
manifest_path = os.path.splitext(out_glb)[0] + '.json'
with open(manifest_path, 'w', encoding='utf-8') as f:
    json.dump(manifest, f, ensure_ascii=False, indent=2)
print('MANIFEST', manifest_path, 'groups', len(manifest_groups), flush=True)
for g in manifest_groups:
    print('  GROUP', g['id'], g['title'], [(p['label'], p['hide']) for p in g['parts']], flush=True)

processed = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mods-processed.blend')
try:
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=processed)
    print('SAVED', processed, flush=True)
except Exception:
    traceback.print_exc()

os.makedirs(os.path.dirname(out_glb), exist_ok=True)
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
    export_image_format='AUTO',
    export_vertex_color='NONE',
    export_tangents=False,
)
print('EXPORTED', out_glb, os.path.getsize(out_glb), flush=True)
