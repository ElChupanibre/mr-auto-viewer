# Convert an imported Sollumz vehicle .blend into a clean, viewer-friendly GLB.
# - removes collision (.col) objects
# - rebuilds Sollumz shader materials into simple Principled BSDF / glTF-friendly PBR
# - paints the body with "Paint_Body" so the web viewer can recolour it
# - case-insensitive texture lookup (fixes Sollumz missing "iT_..." textures)
# Usage:
#   blender.exe -b -P convert_vehicle_glb.py -- <in.blend> <out.glb> [preview.png] [max_tex]
import hashlib
import math
import os
import re
import sys
import traceback

import bpy
from mathutils import Matrix, Quaternion, Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
in_blend = os.path.abspath(argv[0])
out_glb = os.path.abspath(argv[1])
preview_png = os.path.abspath(argv[2]) if len(argv) > 2 and argv[2] not in ('', '-') else None
MAX_TEX = int(argv[3]) if len(argv) > 3 else 2048
# Tanks and other single-body vehicles have no replaceable car wheels/tunable body parts.
SINGLE_BODY = os.environ.get('CONVERT_SINGLE_BODY', '') == '1'
PREVIEW_LIGHT_MULT = float(os.environ.get('CONVERT_PREVIEW_LIGHT', '1'))
EXTRA_KEEP_PARTS = {n.strip() for n in os.environ.get('CONVERT_KEEP_PARTS', '').split(',') if n.strip()}
CONVERT_KEEP_DOORS = os.environ.get('CONVERT_KEEP_DOORS', '') == '1'
CONVERT_SEPARATE_WHEELS = os.environ.get('CONVERT_SEPARATE_WHEELS', '') == '1'
WHEEL_TAGS = ('lf', 'rf', 'lr', 'rr')
# Extra model-specific wheel parts, e.g. "cerchio_ant:lf,bikedisc_f:lf".
CONVERT_WHEEL_PARTS = {}
for _item in os.environ.get('CONVERT_WHEEL_PARTS', '').split(','):
    if ':' in _item:
        _name, _tag = _item.split(':', 1)
        CONVERT_WHEEL_PARTS[_name.strip().lower()] = _tag.strip().lower()


def wheel_tag_for_name(name):
    """Map GTA wheel mesh names (wheel_lf.child, FLwheel_RAGGI, ...) to lf/rf/lr/rr."""
    low = (name or '').lower()
    if low in CONVERT_WHEEL_PARTS:
        return CONVERT_WHEEL_PARTS[low]
    for prefix, tag in (('flwheel_', 'lf'), ('frwheel_', 'rf'), ('rlwheel_', 'lr'), ('rrwheel_', 'rr')):
        if low.startswith(prefix):
            return tag
    if low.startswith('wheel_'):
        rest = low[len('wheel_'):]
        for tag in sorted(WHEEL_TAGS, key=len, reverse=True):
            if rest == tag or rest.startswith(tag + '.') or rest.startswith(tag + '_'):
                return tag
    return None

# Side glass that belongs to a door and must rotate with it.  Rear quarter glass
# (window_lr/rr on the 2-door CLK63, window_lm/rm on Granta) is intentionally not
# mapped here and stays with the body.
DOOR_WINDOW_MAP = {
    'door_dside_f': 'window_lf',
    'door_pside_f': 'window_rf',
    'door_dside_r': 'window_lr',
    'door_pside_r': 'window_rr',
}

DEFAULT_PAINT_HEX = '#6d0f16'


def world_bounds(obj):
    pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def bounds_center(mn, mx):
    return (mn + mx) * 0.5

bpy.ops.wm.open_mainfile(filepath=in_blend)
try:
    bpy.ops.preferences.addon_enable(module='bl_ext.user_default.sollumz')
except Exception:
    pass

print('=== convert:', in_blend, '->', out_glb, flush=True)


# ---------------------------------------------------------------------------
# 0. Duplicate the single physics wheel mesh onto all 4 wheel bones.
#    GTA stores the wheel mesh once and instances it at runtime via bones;
#    Sollumz imports only the physics child ('wheel_lf.child').
# ---------------------------------------------------------------------------
arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE'), None)
src_wheel = bpy.data.objects.get('wheel_lf.child')
if arm is not None and src_wheel is not None and not SINGLE_BODY:
    for tag in ('rf', 'lr', 'rr'):
        copy_name = f'wheel_{tag}.child'
        if bpy.data.objects.get(copy_name) is not None:
            continue
        bone = arm.data.bones.get(f'wheel_{tag}')
        if bone is None:
            continue
        copy = src_wheel.copy()
        copy.name = copy_name
        if copy.data is not None:
            # Separate wheel nodes are joined individually later; give each its own
            # mesh datablock so joining one wheel cannot invalidate its siblings.
            copy.data = src_wheel.data.copy() if CONVERT_SEPARATE_WHEELS else src_wheel.data
        bpy.context.scene.collection.objects.link(copy)
        for c in list(copy.constraints):
            copy.constraints.remove(c)
        try:
            copy.animation_data_clear()
        except Exception:
            pass
        copy.parent = src_wheel.parent
        copy.parent_type = 'OBJECT'
        copy.parent_bone = ''
        target = arm.matrix_world @ bone.head_local
        rot = src_wheel.matrix_world.to_quaternion()
        if tag in ('rf', 'rr'):
            rot = Quaternion((0.0, 0.0, 1.0), math.pi) @ rot
        scale = src_wheel.matrix_world.to_scale()
        copy.matrix_world = (
            Matrix.Translation(target)
            @ rot.to_matrix().to_4x4()
            @ Matrix.Diagonal((scale.x, scale.y, scale.z, 1.0))
        )
        print('duplicated wheel ->', copy_name, tuple(round(v, 3) for v in target), flush=True)
bpy.context.view_layer.update()

# Door meshes stay separate when requested and get their origin moved to the door bone
# (hinge), so the viewers can rotate them around the vertical axis.
door_hinges = {}
if CONVERT_KEEP_DOORS and arm is not None:
    for door in bpy.data.objects:
        if door.type != 'MESH' or not door.name.startswith('door_') or door.name.lower().endswith('.col'):
            continue
        bone = arm.data.bones.get(door.name)
        if bone is not None:
            door_hinges[door.name] = (arm.matrix_world @ bone.head_local).copy()
    # Bonnet and boot are separate nodes with their rotation origin at the hinge
    # as well; the viewer can animate them like doors (rotation around the X axis).
    for part_name in ('bonnet', 'boot'):
        part_obj = bpy.data.objects.get(part_name)
        bone = arm.data.bones.get(part_name)
        if part_obj is not None and part_obj.type == 'MESH' and bone is not None:
            hinge = (arm.matrix_world @ bone.head_local).copy()
            if part_name == 'boot':
                bmin, bmax = world_bounds(part_obj)
                boot_height = bmax.z - bmin.z
                # Wagon tailgate: the GTA boot bone can sit in the middle of the
                # gate (Magnum).  A tailgate hinges at the roof edge, so use the
                # top/front edge of the lid instead of the bone origin.
                if boot_height > 0.001 and hinge.z < bmax.z - boot_height * 0.25:
                    top_pts = [
                        part_obj.matrix_world @ v.co
                        for v in part_obj.data.vertices
                        if (part_obj.matrix_world @ v.co).z >= bmax.z - 0.03
                    ]
                    top_y = max((p.y for p in top_pts), default=bmax.y)
                    hinge = Vector((hinge.x, top_y, bmax.z))
                    print('tailgate hinge override ->', tuple(round(v, 3) for v in hinge), flush=True)
            door_hinges[part_name] = hinge.copy()
    print('door/panel hinges:', {n: tuple(round(v, 3) for v in p) for n, p in door_hinges.items()}, flush=True)

wheel_centers = {}
if CONVERT_SEPARATE_WHEELS and arm is not None:
    for tag in WHEEL_TAGS:
        bone = arm.data.bones.get('wheel_' + tag)
        if bone is not None:
            wheel_centers[tag] = (arm.matrix_world @ bone.head_local).copy()
    print('wheel centers:', {n: tuple(round(v, 3) for v in p) for n, p in wheel_centers.items()}, flush=True)


def srgb_to_linear(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgb(h):
    h = h.lstrip('#')
    return tuple(srgb_to_linear(int(h[i:i + 2], 16)) for i in (0, 2, 4))


PAINT_RGB = hex_to_rgb(DEFAULT_PAINT_HEX)

# ---------------------------------------------------------------------------
# 1. Remove collision objects (and other non-visual helper meshes)
# ---------------------------------------------------------------------------
removed = 0
for obj in list(bpy.data.objects):
    low = obj.name.lower()
    if low.endswith('.col') or '.col.' in low:
        bpy.data.objects.remove(obj, do_unlink=True)
        removed += 1
print('removed collision/helper objects:', removed, flush=True)

# ---------------------------------------------------------------------------
# 2. Texture resolution helpers
# ---------------------------------------------------------------------------
image_by_lower = {}
for img in bpy.data.images:
    if img.size[0] > 0 and img.size[1] > 0:
        image_by_lower[img.name.lower()] = img
        base = img.name.lower().rsplit('.', 1)[0]
        image_by_lower.setdefault(base, img)


def resolve_image(img):
    if img is None:
        return None
    if img.size[0] > 0 and img.size[1] > 0:
        return img
    key = img.name.lower()
    if key in image_by_lower:
        return image_by_lower[key]
    base = key.rsplit('.', 1)[0]
    return image_by_lower.get(base)


def get_node_image(mat, node_name):
    nt = mat.node_tree
    if nt is None:
        return None
    n = nt.nodes.get(node_name)
    if n is not None and n.type == 'TEX_IMAGE':
        return resolve_image(n.image)
    return None


# ---------------------------------------------------------------------------
# 3. Classify old materials
# ---------------------------------------------------------------------------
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
    if 'default' == name:
        return (0.035, 0.035, 0.04)
    return (0.16, 0.16, 0.18)


# ---------------------------------------------------------------------------
# 4. Build simplified materials
# ---------------------------------------------------------------------------
new_mats = {}      # key -> new material
mat_map = {}       # old material -> new material


def safe_name(text):
    return re.sub(r'[^A-Za-z0-9]+', '_', text).strip('_')


MAT_PREFIX = {'glass': 'Glass', 'metal': 'Chrome', 'tire': 'Tire', 'emissive': 'Light', 'generic': 'Mat'}


def stable_name(kind, key, diff_name, fb):
    """Deterministic material name shared by the base car and the mods GLB."""
    if kind == 'paint':
        return 'Paint_Body'
    suffix = safe_name((diff_name or '').rsplit('.', 1)[0]) if diff_name else 'flat'
    for bad in ('paint', 'body', 'primary', 'exterior', 'кузов'):
        suffix = re.sub(bad, '', suffix, flags=re.I)
    suffix = suffix.strip('_') or 'mat'
    digest = hashlib.sha1(repr(key).encode('utf-8')).hexdigest()[:8]
    return f'{MAT_PREFIX[kind]}_{suffix}_{digest}'


def new_material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    # tidy default graph
    for n in list(nt.nodes):
        if n.type not in ('BSDF_PRINCIPLED', 'OUTPUT_MATERIAL'):
            nt.nodes.remove(n)
    return m, nt, bsdf


def add_image_node(nt, img, color_space, x=-420, y=200):
    n = nt.nodes.new('ShaderNodeTexImage')
    n.image = img
    n.label = img.name
    n.location = (x, y)
    try:
        img.colorspace_settings.name = color_space
    except Exception:
        pass
    return n


def add_normal_chain(nt, bsdf, img):
    if img is None:
        return
    tex = add_image_node(nt, img, 'Non-Color', x=-700, y=-300)
    nm = nt.nodes.new('ShaderNodeNormalMap')
    nm.location = (-380, -300)
    nt.links.new(tex.outputs['Color'], nm.inputs['Color'])
    nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])


def make_material_for(old):
    kind = classify(old)
    diff = get_node_image(old, 'DiffuseSampler')
    bump = get_node_image(old, 'BumpSampler')
    bucket = bucket_of(old)
    diff_name = diff.name if diff is not None else None
    bump_name = bump.name if bump is not None else None
    fb = fallback_color(old)

    if kind == 'paint':
        key = ('paint',)
    elif kind == 'glass':
        key = ('glass', diff_name)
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

    if kind == 'paint':
        name = 'Paint_Body'
        m, nt, bsdf = new_material(name)
        bsdf.inputs['Base Color'].default_value = (*PAINT_RGB, 1.0)
        bsdf.inputs['Metallic'].default_value = 0.8
        bsdf.inputs['Roughness'].default_value = 0.26
        m.use_backface_culling = True
        new_mats[key] = m
        return m

    if kind == 'glass':
        name = stable_name(kind, key, diff_name, fb)
        m, nt, bsdf = new_material(name)
        if diff is not None:
            tex = add_image_node(nt, diff, 'sRGB', x=-420, y=150)
            nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
        else:
            bsdf.inputs['Base Color'].default_value = (*hex_to_rgb('#0b1016'), 1.0)
        bsdf.inputs['Metallic'].default_value = 0.0
        bsdf.inputs['Roughness'].default_value = 0.06
        bsdf.inputs['Alpha'].default_value = 0.38
        m.use_backface_culling = False
        new_mats[key] = m
        return m

    if kind == 'metal':
        name = stable_name(kind, key, diff_name, fb)
        m, nt, bsdf = new_material(name)
        if diff is not None:
            tex = add_image_node(nt, diff, 'sRGB', x=-420, y=200)
            nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
        else:
            bsdf.inputs['Base Color'].default_value = (0.55, 0.56, 0.58, 1.0)
        bsdf.inputs['Metallic'].default_value = 1.0
        bsdf.inputs['Roughness'].default_value = 0.16
        add_normal_chain(nt, bsdf, bump)
        m.use_backface_culling = True
        new_mats[key] = m
        return m

    if kind == 'tire':
        name = stable_name(kind, key, diff_name, fb)
        m, nt, bsdf = new_material(name)
        if diff is not None:
            tex = add_image_node(nt, diff, 'sRGB', x=-420, y=200)
            nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
        else:
            bsdf.inputs['Base Color'].default_value = (0.012, 0.012, 0.013, 1)
        bsdf.inputs['Metallic'].default_value = 0.15
        bsdf.inputs['Roughness'].default_value = 0.72
        add_normal_chain(nt, bsdf, bump)
        m.use_backface_culling = True
        new_mats[key] = m
        return m

    if kind == 'emissive':
        name = stable_name(kind, key, diff_name, fb)
        m, nt, bsdf = new_material(name)
        if diff is not None:
            tex = add_image_node(nt, diff, 'sRGB', x=-420, y=200)
            nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
            if 'Emission Color' in bsdf.inputs:
                nt.links.new(tex.outputs['Color'], bsdf.inputs['Emission Color'])
                bsdf.inputs['Emission Strength'].default_value = 1.0
            elif 'Emission' in bsdf.inputs:
                nt.links.new(tex.outputs['Color'], bsdf.inputs['Emission'])
            if bucket == 'ALPHA':
                nt.links.new(tex.outputs['Alpha'], bsdf.inputs['Alpha'])
        else:
            bsdf.inputs['Base Color'].default_value = (*fb, 1.0)
            if 'Emission Color' in bsdf.inputs:
                bsdf.inputs['Emission Color'].default_value = (*fb, 1.0)
                bsdf.inputs['Emission Strength'].default_value = 1.0
        bsdf.inputs['Metallic'].default_value = 0.0
        bsdf.inputs['Roughness'].default_value = 0.25
        m.use_backface_culling = False
        new_mats[key] = m
        return m

    # generic surface
    name = stable_name(kind, key, diff_name, fb)
    m, nt, bsdf = new_material(name)
    if diff is not None:
        tex = add_image_node(nt, diff, 'sRGB', x=-420, y=200)
        nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
        if bucket == 'ALPHA':
            nt.links.new(tex.outputs['Alpha'], bsdf.inputs['Alpha'])
    else:
        bsdf.inputs['Base Color'].default_value = (*fb, 1.0)
    lname = (old.name or '').lower()
    if 'carbon' in lname:
        bsdf.inputs['Metallic'].default_value = 0.35
        bsdf.inputs['Roughness'].default_value = 0.32
    elif any(x in lname for x in ('leather', 'interior', 'plastic')):
        bsdf.inputs['Metallic'].default_value = 0.0
        bsdf.inputs['Roughness'].default_value = 0.72
    else:
        bsdf.inputs['Metallic'].default_value = 0.0
        bsdf.inputs['Roughness'].default_value = 0.5
    add_normal_chain(nt, bsdf, bump)
    m.use_backface_culling = bucket != 'ALPHA'
    new_mats[key] = m
    return m


for old in list(bpy.data.materials):
    try:
        mat_map[old] = make_material_for(old)
    except Exception:
        traceback.print_exc()
        mat_map[old] = old

# ---------------------------------------------------------------------------
# 5. Re-assign material slots
# ---------------------------------------------------------------------------
assigned = set()
for obj in bpy.data.objects:
    if obj.type != 'MESH':
        continue
    for slot in obj.material_slots:
        if slot.material is None:
            continue
        new = mat_map.get(slot.material, slot.material)
        slot.material = new
        assigned.add(new)

print('old materials:', len(mat_map), 'new materials:', len(new_mats), 'used:', len(assigned), flush=True)

# ---------------------------------------------------------------------------
# 5b. Bake skinning, merge meshes to drastically reduce draw calls.
#     Keep the engine geometry: it stays under the bonnet and becomes visible
#     when the hood is opened. Tunable parts (bumpers, bonnet) stay separate.
# ---------------------------------------------------------------------------
mesh_objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
dg = bpy.context.evaluated_depsgraph_get()
baked = []
for o in mesh_objs:
    if wheel_tag_for_name(o.name) is not None and not SINGLE_BODY and not CONVERT_SEPARATE_WHEELS:
        continue  # simple static wheel meshes, no armature modifier
    eo = o.evaluated_get(dg)
    try:
        me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=dg)
    except Exception:
        traceback.print_exc()
        me = o.data.copy()
    baked.append((o, me, eo.matrix_world.copy()))

for o, me, mw in baked:
    o.modifiers.clear()
    for c in list(o.constraints):
        o.constraints.remove(c)
    try:
        o.animation_data_clear()
        o.vertex_groups.clear()
    except Exception:
        pass
    o.data = me
    o.parent = None
    o.matrix_world = mw

# keep wheels / hubs together in one mesh
for o in mesh_objs:
    if o.parent is not None:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw

# drop armature/empties: everything is baked to static geometry now
for o in list(bpy.data.objects):
    if o.type != 'MESH':
        bpy.data.objects.remove(o, do_unlink=True)


def join_group(objs, name):
    objs = [o for o in objs if o is not None and o.name in bpy.data.objects]
    if not objs:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def dedupe_slots(obj):
    me = obj.data
    mats = list(me.materials)
    if not mats:
        return
    remap = {}
    new_mats = []
    new_indices = []
    for poly in me.polygons:
        old = poly.material_index
        mat = mats[old] if 0 <= old < len(mats) else None
        key = mat.name if mat is not None else None
        if key not in remap:
            remap[key] = len(new_mats)
            new_mats.append(mat)
        new_indices.append(remap[key])
    # clearing the slots can reset polygon material indices, so write them back afterwards
    me.materials.clear()
    for m in new_mats:
        me.materials.append(m)
    for poly, idx in zip(me.polygons, new_indices):
        poly.material_index = idx


def split_boot_body_shell():
    """Move a separate boot-lid skin out of Body.

    Some GTA models keep the painted trunk-lid outer skin (with the badges /
    lettering) as a loose island inside Body instead of the Boot object.  The
    island is large enough to recognise safely; when it is split out it is
    picked up by the normal boot-extra containment pass below.
    """
    shell = bpy.data.objects.get('bodyshell')
    boot = bpy.data.objects.get('boot')
    if shell is None or shell.type != 'MESH' or boot is None:
        return
    bmin, bmax = world_bounds(boot)
    bpy.ops.object.select_all(action='DESELECT')
    shell.select_set(True)
    bpy.context.view_layer.objects.active = shell
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.separate(type='LOOSE')
    bpy.ops.object.mode_set(mode='OBJECT')
    pieces = [
        o for o in bpy.context.scene.objects
        if o.type == 'MESH' and (o.name == 'bodyshell' or o.name.startswith('bodyshell.'))
    ]
    targets = []
    keep = []
    for o in pieces:
        mn, mx = world_bounds(o)
        size = mx - mn
        inside = all(
            mn[i] >= bmin[i] - 0.02 and mx[i] <= bmax[i] + 0.02
            for i in range(3)
        )
        if inside and len(o.data.vertices) >= 150 and max(size.x, size.y, size.z) > 0.8:
            targets.append(o)
        else:
            keep.append(o)
    if targets:
        print('boot outer-shell pieces:', [o.name for o in targets], flush=True)
        if keep:
            join_group(keep, 'bodyshell')
        else:
            for o in pieces:
                o.name = 'boot_shell_' + o.name
    elif len(pieces) > 1:
        join_group(pieces, 'bodyshell')


if not SINGLE_BODY and CONVERT_KEEP_DOORS:
    split_boot_body_shell()

mesh_objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
wheel_objs = []
keep_names = set()
if not SINGLE_BODY:
    keep_names = {'bumper_f', 'bumper_r', 'bonnet', 'misc_a', 'misc_b', 'misc_c'}
if CONVERT_SEPARATE_WHEELS:
    # Only the tyre/rim assemblies spin.  The hub objects are brake calipers and
    # similar off-centre hardware: they stay in Body so they never rotate with the
    # wheel (which previously made the wheel appear to wobble).
    wheel_objs = [o for o in mesh_objs if wheel_tag_for_name(o.name) is not None]
elif not SINGLE_BODY:
    wheel_objs = [
        o for o in mesh_objs
        if wheel_tag_for_name(o.name) is not None or o.name.lower().startswith('hub_')
    ]
keep_names.update(EXTRA_KEEP_PARTS)
keep_names.update(door_hinges.keys())
kept_parts = {o.name: o for o in mesh_objs if o.name in keep_names}
# Attach door glass to its door shell so it opens with the door (the owner of the
# window must rotate together with the door, not stay in Body).
door_extra_parts = {}
if CONVERT_KEEP_DOORS:
    by_name = {o.name: o for o in mesh_objs}
    for door_name, window_name in DOOR_WINDOW_MAP.items():
        if door_name not in door_hinges:
            continue
        window_obj = by_name.get(window_name)
        if window_obj is not None and door_name in kept_parts:
            door_extra_parts.setdefault(door_name, []).append(window_obj)
    print('door windows:', sorted(
        o.name for parts in door_extra_parts.values() for o in parts
    ), flush=True)
window_object_ids = {
    o.name for parts in door_extra_parts.values() for o in parts
}
# Anything whose bounding box is fully contained in an openable door or boot
# belongs to that part: door mirrors and moldings, trunk spoilers, emblems /
# letters, license plates, third brake lights and tailgate glass.  We only
# attach whole objects (not individual triangles), so a body-mounted taillight
# that merely pokes into the boot volume is left alone.
boot_extra_parts = []
boot_obj = kept_parts.get('boot')


def bbox_inside(outer, inner, eps=0.01):
    omin, omax = outer
    imin, imax = inner
    return all(
        imin[i] >= omin[i] - eps and imax[i] <= omax[i] + eps
        for i in range(3)
    )


def bbox_volume(bounds):
    mn, mx = bounds
    return (mx.x - mn.x) * (mx.y - mn.y) * (mx.z - mn.z)


part_bounds = {}
for part_name in ('door_dside_f', 'door_pside_f', 'door_dside_r', 'door_pside_r', 'boot'):
    if part_name in kept_parts and part_name in door_hinges:
        part_bounds[part_name] = world_bounds(kept_parts[part_name])


def is_fixed_boot_light(name):
    low = name.lower()
    return (
        low.startswith((
            'indicator_', 'taillight', 'reversinglight', 'headlight',
            'extralight', 'brakelight_l', 'brakelight_r',
        ))
        or low == 'brakelight_l'
        or low == 'brakelight_r'
    )


for obj in mesh_objs:
    low = obj.name.lower()
    if obj in wheel_objs or obj.name in door_hinges or obj.name in window_object_ids:
        continue
    if low.startswith(('door_', 'engine', 'engin', 'window_')):
        continue
    if low.startswith('windscreen') and obj.name != 'windscreen_r':
        continue
    if low.startswith(('bonnet', 'boot')):
        continue
    obj_bounds = world_bounds(obj)
    targets = []
    for part_name, p_bounds in part_bounds.items():
        # A tailgate spoiler can sit a little above the boot lid's bounding
        # box, so use a slightly larger tolerance for the boot.  Door trim must
        # stay tight or an oversized door AABB would claim neighbouring parts.
        eps = 0.03 if part_name == 'boot' else 0.012
        if not bbox_inside(p_bounds, obj_bounds, eps):
            continue
        if part_name == 'boot' and is_fixed_boot_light(obj.name):
            continue
        if part_name == 'boot' and obj.name == 'brakelight_m':
            # The Granta's third brake light is mounted on the rear window,
            # well above the boot lid; keep it on the body there.
            lmin, lmax = obj_bounds
            lc = bounds_center(lmin, lmax)
            if not bbox_inside(p_bounds, (lc, lc), 0.0):
                continue
        targets.append(part_name)
    if not targets:
        continue
    # If overlapping door bounds both claim an object, prefer the tightest fit.
    target = min(targets, key=lambda n: bbox_volume(part_bounds[n]))
    if target == 'boot':
        boot_extra_parts.append(obj)
    else:
        door_extra_parts.setdefault(target, []).append(obj)
    print('attach extra ->', target, obj.name, flush=True)

boot_extra_ids = {o.name for o in boot_extra_parts}
extra_ids = set(window_object_ids) | set(boot_extra_ids)
for parts in door_extra_parts.values():
    extra_ids.update(o.name for o in parts)
print('door extras:', {
    k: sorted(o.name for o in v) for k, v in door_extra_parts.items()
}, flush=True)
print('boot extras:', sorted(boot_extra_ids), flush=True)
body_objs = [
    o for o in mesh_objs
    if o not in wheel_objs and o.name not in keep_names
    and o.name not in extra_ids
]

final_objs = []
body = join_group(body_objs, 'Body')
if body:
    final_objs.append(body)
wheel_pivots = {}
if CONVERT_SEPARATE_WHEELS:
    # Joining objects can invalidate cached Blender references; re-read the
    # remaining wheel/hub objects from the scene for each corner.
    for tag in WHEEL_TAGS:
        parts = [
            o for o in bpy.context.scene.objects
            if o.type == 'MESH' and wheel_tag_for_name(o.name) == tag
        ]
        if not parts:
            continue
        wheel_obj = join_group(parts, 'wheel_' + tag)
        if wheel_obj is not None:
            final_objs.append(wheel_obj)
            if tag in wheel_centers:
                wheel_pivots[wheel_obj.name] = wheel_centers[tag]
else:
    wheels = join_group(wheel_objs, 'Wheels')
    if wheels:
        final_objs.append(wheels)
combined_doors = set()
if door_extra_parts:
    for door_name in sorted(door_extra_parts.keys()):
        # Re-read from the scene because earlier joins can invalidate cached refs.
        scene_now = {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}
        door_obj = scene_now.get(door_name)
        door_parts = [door_obj]
        door_parts.extend(scene_now.get(o.name) for o in door_extra_parts[door_name])
        door_parts = [o for o in door_parts if o is not None]
        if len(door_parts) < 2:
            continue
        door_group = join_group(door_parts, door_name)
        if door_group is not None:
            final_objs.append(door_group)
            combined_doors.add(door_name)

combined_boots = set()
if boot_obj is not None and boot_extra_parts:
    scene_now = {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}
    boot_parts = [scene_now.get('boot')]
    boot_parts.extend(scene_now.get(o.name) for o in boot_extra_parts)
    boot_parts = [o for o in boot_parts if o is not None]
    if len(boot_parts) > 1:
        boot_group = join_group(boot_parts, 'boot')
        if boot_group is not None:
            final_objs.append(boot_group)
            combined_boots.add('boot')

scene_now = {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}
for nm in sorted(keep_names):
    if nm in combined_doors or nm in combined_boots:
        continue
    o = scene_now.get(nm)
    if o is not None:
        final_objs.append(o)

for o in final_objs:
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if CONVERT_KEEP_DOORS and o.name in door_hinges:
        bpy.context.scene.cursor.location = door_hinges[o.name]
        bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    if o.name in wheel_pivots:
        bpy.context.scene.cursor.location = wheel_pivots[o.name]
        bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    dedupe_slots(o)
    print('final object', o.name, 'verts', len(o.data.vertices), 'polys', len(o.data.polygons),
          'mats', [m.name if m else None for m in o.data.materials], flush=True)

# remove unused old materials / data
try:
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
except Exception:
    traceback.print_exc()

# collect used images
used_images = set()
for m in bpy.data.materials:
    if m.node_tree is None:
        continue
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image is not None:
            used_images.add(n.image)
print('used images:', len(used_images), flush=True)

# resize huge textures
for img in sorted(used_images, key=lambda i: -(i.size[0] * i.size[1])):
    w, h = img.size
    if max(w, h) > MAX_TEX:
        k = MAX_TEX / float(max(w, h))
        nw, nh = max(1, int(round(w * k))), max(1, int(round(h * k)))
        try:
            img.scale(nw, nh)
            print('resized', img.name, f'{w}x{h} -> {nw}x{nh}', flush=True)
        except Exception as e:
            print('resize failed', img.name, e, flush=True)

# list final used material names
print('final mats:', sorted({m.name for m in bpy.data.materials if m.users > 0}), flush=True)

# save processed blend for future iterations (next to the source blend, without .blend1 backups)
processed_blend = os.path.join(
    os.path.dirname(in_blend),
    os.path.splitext(os.path.basename(out_glb))[0] + '-processed.blend',
)
try:
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=processed_blend)
    print('SAVED', processed_blend, flush=True)
except Exception:
    traceback.print_exc()

# ---------------------------------------------------------------------------
# 6. Export GLB
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# 7. Optional preview render (Cycles CPU)
# ---------------------------------------------------------------------------
if preview_png:
    try:
        scene = bpy.context.scene
        meshes = [o for o in scene.objects if o.type == 'MESH']
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        for o in meshes:
            for c in o.bound_box:
                p = o.matrix_world @ Vector(c)
                lo.x = min(lo.x, p.x); lo.y = min(lo.y, p.y); lo.z = min(lo.z, p.z)
                hi.x = max(hi.x, p.x); hi.y = max(hi.y, p.y); hi.z = max(hi.z, p.z)
        center = (lo + hi) / 2
        size = hi - lo
        reach = max(size.x, size.y, size.z, 0.5)

        world = bpy.data.worlds.new('World')
        world.use_nodes = True
        bg = world.node_tree.nodes.get('Background')
        bg.inputs['Color'].default_value = (0.045, 0.05, 0.06, 1)
        bg.inputs['Strength'].default_value = 1.0
        scene.world = world

        bpy.ops.mesh.primitive_plane_add(size=reach * 30, location=(center.x, center.y, lo.z))
        ground = bpy.context.active_object
        gm = bpy.data.materials.new('Ground')
        gm.use_nodes = True
        gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.12, 0.13, 0.15, 1)
        gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.55
        ground.data.materials.append(gm)

        cam_data = bpy.data.cameras.new('Cam')
        cam = bpy.data.objects.new('Cam', cam_data)
        scene.collection.objects.link(cam)
        scene.camera = cam
        cam.location = (center.x + reach * 1.25, center.y - reach * 1.55, center.z + reach * 0.55)
        cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
        cam_data.lens = 58

        def area(name, loc, energy, sz, color):
            ld = bpy.data.lights.new(name, 'AREA'); ld.energy = energy; ld.size = sz; ld.color = color
            lo_ = bpy.data.objects.new(name, ld); scene.collection.objects.link(lo_); lo_.location = loc
            lo_.rotation_euler = (center - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()

        area('Key', center + Vector((reach, -reach, reach * 1.6)), 1400 * PREVIEW_LIGHT_MULT, reach * 1.3, (1, 0.96, 0.9))
        area('Fill', center + Vector((-reach * 1.6, -reach * 0.6, reach)), 600 * PREVIEW_LIGHT_MULT, reach * 1.8, (0.85, 0.9, 1))
        area('Rim', center + Vector((-reach * 0.2, reach * 1.5, reach * 1.2)), 900 * PREVIEW_LIGHT_MULT, reach * 1.4, (1, 0.92, 0.85))

        scene.render.engine = 'CYCLES'
        scene.cycles.device = 'CPU'
        scene.cycles.samples = 64
        scene.cycles.use_denoising = True
        scene.render.resolution_x = 960
        scene.render.resolution_y = 720
        scene.render.image_settings.file_format = 'PNG'
        scene.render.filepath = preview_png
        os.makedirs(os.path.dirname(preview_png), exist_ok=True)
        try:
            scene.view_settings.look = 'AgX - Medium High Contrast'
        except Exception:
            pass
        bpy.ops.render.render(write_still=True)
        print('RENDERED', preview_png, flush=True)
    except Exception:
        traceback.print_exc()
