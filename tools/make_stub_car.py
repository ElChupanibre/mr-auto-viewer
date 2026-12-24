# Blender 4.5 headless: generates a stylised low-poly sedan (stub model, 1:1)
# Usage: blender.exe -b -P make_stub_car.py -- <out.glb> [thumb.png]
import bpy
import math
import os
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
out_glb = os.path.abspath(argv[0]) if len(argv) > 0 else os.path.join(os.getcwd(), 'models', 'stub-car.glb')
thumb_png = os.path.abspath(argv[1]) if len(argv) > 1 else None

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
car_objects = []


def make_mat(name, color, metallic=0.0, roughness=0.5, emission=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1.0)
    bsdf.inputs['Metallic'].default_value = metallic
    bsdf.inputs['Roughness'].default_value = roughness
    if emission is not None:
        if 'Emission Color' in bsdf.inputs:
            bsdf.inputs['Emission Color'].default_value = (*emission, 1.0)
            bsdf.inputs['Emission Strength'].default_value = strength
        else:
            bsdf.inputs['Emission'].default_value = (*emission, 1.0)
    return m


MAT_PAINT = make_mat('Paint_Burgundy', (0.30, 0.015, 0.03), metallic=0.75, roughness=0.28)
MAT_GLASS = make_mat('Glass', (0.015, 0.02, 0.03), metallic=0.9, roughness=0.06)
MAT_TIRE = make_mat('Tire', (0.012, 0.012, 0.013), metallic=0.0, roughness=0.9)
MAT_RIM = make_mat('Rim', (0.55, 0.56, 0.58), metallic=1.0, roughness=0.22)
MAT_SPOKE = make_mat('Spoke', (0.25, 0.26, 0.28), metallic=1.0, roughness=0.3)
MAT_CHROME = make_mat('Chrome', (0.75, 0.76, 0.78), metallic=1.0, roughness=0.12)
MAT_DARK = make_mat('DarkTrim', (0.025, 0.025, 0.03), metallic=0.2, roughness=0.5)
MAT_HEADLIGHT = make_mat('Headlight', (0.95, 0.95, 0.88), roughness=0.2, emission=(1.0, 0.95, 0.8), strength=3.0)
MAT_TAILLIGHT = make_mat('Taillight', (0.5, 0.01, 0.01), roughness=0.3, emission=(1.0, 0.03, 0.02), strength=2.5)
MAT_PLATE = make_mat('Plate', (0.85, 0.85, 0.82), roughness=0.4)


def add_mesh(name, verts, faces, mat, bevel=0.0, smooth_angle=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    if bevel > 0:
        mod = ob.modifiers.new('Bevel', 'BEVEL')
        mod.width = bevel
        mod.segments = 3
        mod.limit_method = 'ANGLE'
        mod.angle_limit = math.radians(45)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if smooth_angle is not None:
        for p in mesh.polygons:
            p.use_smooth = True
        try:
            mesh.set_sharp_from_angle(angle=math.radians(smooth_angle))
        except Exception as exc:  # pragma: no cover - version fallback
            print('set_sharp_from_angle unavailable:', exc)
    ob.select_set(False)
    car_objects.append(ob)
    return ob


def box(name, center, size, mat, bevel=0.0, rot=None, smooth_angle=None):
    sx, sy, sz = size
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    # vertices are local; the object origin is the box centre so rotation works
    verts = [
        (-hx, -hy, -hz), (hx, -hy, -hz),
        (hx, hy, -hz), (-hx, hy, -hz),
        (-hx, -hy, hz), (hx, -hy, hz),
        (hx, hy, hz), (-hx, hy, hz),
    ]
    faces = [
        (0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
        (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
    ]
    ob = add_mesh(name, verts, faces, mat, bevel=bevel, smooth_angle=smooth_angle)
    ob.location = center
    if rot is not None:
        ob.rotation_euler = rot
    return ob


def cylinder(name, radius, depth, center, mat, vertices=40, rot=None, bevel=0.0, smooth_angle=40):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=center)
    ob = bpy.context.active_object
    ob.name = name
    ob.data.materials.append(mat)
    if rot is not None:
        ob.rotation_euler = rot
    if bevel > 0:
        mod = ob.modifiers.new('Bevel', 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = 'ANGLE'
        mod.angle_limit = math.radians(45)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if smooth_angle is not None:
        for p in ob.data.polygons:
            p.use_smooth = True
        try:
            ob.data.set_sharp_from_angle(angle=math.radians(smooth_angle))
        except Exception as exc:  # pragma: no cover
            print('set_sharp_from_angle unavailable:', exc)
    ob.select_set(False)
    car_objects.append(ob)
    return ob


def boolean_diff(target, cutter):
    mod = target.modifiers.new('Cut', 'BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.object = cutter
    try:
        mod.solver = 'EXACT'
    except Exception:
        pass
    bpy.context.view_layer.objects.active = target
    target.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    target.select_set(False)
    if cutter in car_objects:
        car_objects.remove(cutter)
    bpy.data.objects.remove(cutter, do_unlink=True)


# ---------------------------------------------------------------------------
# Body
# ---------------------------------------------------------------------------
BODY_LEN = 4.55
BODY_W = 1.84
WHEEL_R = 0.36
WHEEL_W = 0.26
AXLE_X = 1.45
WHEEL_Y = 0.83

body = box('Body', (0.0, 0.0, 0.74), (BODY_LEN, BODY_W, 0.42), MAT_PAINT, bevel=0.11)

# wheel arches (boolean cut-outs)
for ax in (AXLE_X, -AXLE_X):
    for side in (1, -1):
        cutter = cylinder('ArchCut', WHEEL_R + 0.10, BODY_W + 0.4, (ax, 0.0, WHEEL_R), MAT_DARK, vertices=48)
        cutter.rotation_euler = (math.radians(90), 0.0, 0.0)
        car_objects.remove(cutter)
        boolean_diff(body, cutter)
# re-bevel cut edges a little
mod = body.modifiers.new('Bevel2', 'BEVEL')
mod.width = 0.02
mod.segments = 2
mod.limit_method = 'ANGLE'
mod.angle_limit = math.radians(40)
bpy.context.view_layer.objects.active = body
bpy.ops.object.modifier_apply(modifier=mod.name)
for p in body.data.polygons:
    p.use_smooth = True
try:
    body.data.set_sharp_from_angle(angle=math.radians(40))
except Exception:
    pass

# lower chassis / sills between the wheels
box('Sill', (0.0, 0.0, 0.48), (2.10, 1.50, 0.36), MAT_DARK, bevel=0.08)

# front & rear lower bumpers (below the main body)
box('BumperFront', (2.10, 0.0, 0.47), (0.36, 1.80, 0.34), MAT_PAINT, bevel=0.09)
box('BumperRear', (-2.10, 0.0, 0.47), (0.36, 1.80, 0.34), MAT_PAINT, bevel=0.09)
box('SplitterFront', (2.26, 0.0, 0.31), (0.10, 1.55, 0.07), MAT_DARK, bevel=0.02)
box('DiffuserRear', (-2.25, 0.0, 0.31), (0.10, 1.50, 0.09), MAT_DARK, bevel=0.02)

# ---------------------------------------------------------------------------
# Cabin (tapered prism) with glass overlays
# ---------------------------------------------------------------------------
CAB_BOT_Z = 0.89
CAB_TOP_Z = 1.47
CAB_B_X0, CAB_B_X1 = -1.62, 0.92          # bottom rear/front
CAB_T_X0, CAB_T_X1 = -1.25, 0.38          # top rear/front
CAB_B_Y, CAB_T_Y = 0.86, 0.70

verts = [
    (CAB_B_X0, -CAB_B_Y, CAB_BOT_Z), (CAB_B_X1, -CAB_B_Y, CAB_BOT_Z),
    (CAB_B_X1, CAB_B_Y, CAB_BOT_Z), (CAB_B_X0, CAB_B_Y, CAB_BOT_Z),
    (CAB_T_X0, -CAB_T_Y, CAB_TOP_Z), (CAB_T_X1, -CAB_T_Y, CAB_TOP_Z),
    (CAB_T_X1, CAB_T_Y, CAB_TOP_Z), (CAB_T_X0, CAB_T_Y, CAB_TOP_Z),
]
faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
cabin = add_mesh('Cabin', verts, faces, MAT_PAINT, bevel=0.07, smooth_angle=40)


def side_pt(side, u, t, offset=0.0):
    """u: 0 rear -> 1 front, t: 0 bottom -> 1 top, on the cabin side plane."""
    xb = CAB_B_X0 + u * (CAB_B_X1 - CAB_B_X0)
    xt = CAB_T_X0 + u * (CAB_T_X1 - CAB_T_X0)
    yb = CAB_B_Y
    yt = CAB_T_Y
    x = xb + t * (xt - xb)
    y = yb + t * (yt - yb)
    z = CAB_BOT_Z + t * (CAB_TOP_Z - CAB_BOT_Z)
    return (x, side * (y + offset), z)


def face_pt(end, s, t, offset=0.0):
    """end: 'front' or 'back'. s: -1..1 across width. t: 0 bottom -> 1 top."""
    if end == 'front':
        xb, xt = CAB_B_X1, CAB_T_X1
        sign = 1.0
    else:
        xb, xt = CAB_B_X0, CAB_T_X0
        sign = -1.0
    x = xb + t * (xt - xb) + sign * offset
    yb = s * CAB_B_Y
    yt = s * CAB_T_Y
    y = yb + t * (yt - yb)
    z = CAB_BOT_Z + t * (CAB_TOP_Z - CAB_BOT_Z)
    return (x, y, z)


def quad(name, pts, mat):
    return add_mesh(name, pts, [(0, 1, 2, 3)], mat)


GLASS_OFF = 0.012
for side in (1, -1):
    u0, u1, t0, t1 = 0.07, 0.80, 0.12, 0.88
    pts = [
        side_pt(side, u0, t0, GLASS_OFF), side_pt(side, u1, t0, GLASS_OFF),
        side_pt(side, u1, t1, GLASS_OFF), side_pt(side, u0, t1, GLASS_OFF),
    ]
    quad('SideWindow_L' if side < 0 else 'SideWindow_R', pts, MAT_GLASS)
    # B pillar
    ub = 0.47
    pts = [
        side_pt(side, ub - 0.025, 0.10, GLASS_OFF + 0.003), side_pt(side, ub + 0.025, 0.10, GLASS_OFF + 0.003),
        side_pt(side, ub + 0.025, 0.90, GLASS_OFF + 0.003), side_pt(side, ub - 0.025, 0.90, GLASS_OFF + 0.003),
    ]
    quad('BPillar', pts, MAT_DARK)

# windscreens
for end, off in (('front', 1.0), ('back', -1.0)):
    s0, s1, t0, t1 = -0.82, 0.82, 0.12, 0.90
    pts = [
        face_pt(end, s0, t0, GLASS_OFF * off), face_pt(end, s1, t0, GLASS_OFF * off),
        face_pt(end, s1, t1, GLASS_OFF * off), face_pt(end, s0, t1, GLASS_OFF * off),
    ]
    quad('Windshield' if end == 'front' else 'RearWindow', pts, MAT_GLASS)

# roof (slightly raised cap, gives a crisp roof line)
box('Roof', (-0.44, 0.0, CAB_TOP_Z + 0.01), (1.30, 1.30, 0.045), MAT_PAINT, bevel=0.02)

# mirrors
for side in (1, -1):
    box('Mirror', (0.88, side * 0.95, 1.02), (0.15, 0.22, 0.09), MAT_PAINT, bevel=0.03)

# ---------------------------------------------------------------------------
# Wheels
# ---------------------------------------------------------------------------
for xi, ax in enumerate((AXLE_X, -AXLE_X)):
    for side in (1, -1):
        tag = ('F' if xi == 0 else 'R') + ('L' if side < 0 else 'R')
        cy = side * WHEEL_Y
        cylinder(f'Tire_{tag}', WHEEL_R, WHEEL_W, (ax, cy, WHEEL_R), MAT_TIRE,
                 vertices=40, rot=(math.radians(90), 0.0, 0.0), bevel=0.045, smooth_angle=40)
        outer_y = side * (WHEEL_Y + WHEEL_W / 2)
        cylinder(f'Rim_{tag}', 0.235, 0.02, (ax, outer_y, WHEEL_R), MAT_RIM,
                 vertices=36, rot=(math.radians(90), 0.0, 0.0))
        cylinder(f'Hub_{tag}', 0.065, 0.035, (ax, outer_y + side * 0.012, WHEEL_R), MAT_CHROME,
                 vertices=24, rot=(math.radians(90), 0.0, 0.0))
        for k in range(5):
            a = k * (2 * math.pi / 5)
            r = 0.115
            box(f'Spoke_{tag}_{k}',
                (ax + r * math.cos(a), outer_y + side * 0.013, WHEEL_R + r * math.sin(a)),
                (0.25, 0.016, 0.052), MAT_SPOKE,
                rot=(0.0, -a, 0.0))

# ---------------------------------------------------------------------------
# Front & rear details
# ---------------------------------------------------------------------------
box('Grille', (2.272, 0.0, 0.75), (0.06, 0.92, 0.30), MAT_DARK, bevel=0.015)
for i in range(-2, 3):
    box(f'GrilleBar_{i}', (2.305, i * 0.17, 0.75), (0.025, 0.022, 0.26), MAT_CHROME)
box('GrilleBadge', (2.315, 0.0, 0.86), (0.03, 0.16, 0.10), MAT_CHROME, bevel=0.01)

for side in (1, -1):
    box('Headlight', (2.268, side * 0.68, 0.85), (0.055, 0.36, 0.115), MAT_HEADLIGHT, bevel=0.02)
    box('FogLight', (2.285, side * 0.72, 0.47), (0.04, 0.16, 0.06), MAT_HEADLIGHT, bevel=0.015)
    box('Taillight', (-2.268, side * 0.66, 0.85), (0.055, 0.40, 0.115), MAT_TAILLIGHT, bevel=0.02)
    cylinder('Exhaust', 0.048, 0.20, (-2.30, side * 0.56, 0.335), MAT_CHROME,
             vertices=24, rot=(0.0, math.radians(90), 0.0))
    box('MirrorArm', (0.88, side * 0.88, 1.0), (0.06, 0.14, 0.045), MAT_DARK, bevel=0.01)

box('PlateFront', (2.30, 0.0, 0.56), (0.018, 0.52, 0.11), MAT_PLATE, bevel=0.01)
box('PlateRear', (-2.30, 0.0, 0.56), (0.018, 0.52, 0.11), MAT_PLATE, bevel=0.01)
box('TrunkSpoiler', (-1.95, 0.0, 0.975), (0.24, 1.40, 0.035), MAT_PAINT, bevel=0.015)

# ---------------------------------------------------------------------------
# Export GLB
# ---------------------------------------------------------------------------
os.makedirs(os.path.dirname(out_glb), exist_ok=True)
for o in bpy.context.selected_objects:
    o.select_set(False)
for o in car_objects:
    o.select_set(True)
bpy.context.view_layer.objects.active = car_objects[0]
bpy.ops.export_scene.gltf(
    filepath=out_glb,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_yup=True,
    export_materials='EXPORT',
    export_cameras=False,
    export_lights=False,
)
print('EXPORTED', out_glb, os.path.getsize(out_glb))

# ---------------------------------------------------------------------------
# Optional thumbnail render (Cycles CPU, simple studio)
# ---------------------------------------------------------------------------
if thumb_png:
    os.makedirs(os.path.dirname(thumb_png), exist_ok=True)
    world = bpy.data.worlds.new('World')
    world.use_nodes = True
    bg = world.node_tree.nodes.get('Background')
    bg.inputs['Color'].default_value = (0.035, 0.04, 0.048, 1.0)
    bg.inputs['Strength'].default_value = 1.0
    scene.world = world

    # ground
    bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0))
    ground = bpy.context.active_object
    gm = make_mat('Ground', (0.16, 0.165, 0.175), roughness=0.65)
    ground.data.materials.append(gm)

    # camera
    cam_data = bpy.data.cameras.new('Camera')
    cam = bpy.data.objects.new('Camera', cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (6.6, -7.4, 3.1)
    look_at = Vector((0.0, 0.0, 0.68))
    cam.rotation_euler = (look_at - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cam_data.lens = 62

    def area(name, loc, energy, size, color):
        ld = bpy.data.lights.new(name, 'AREA')
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (look_at - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        return lo

    area('Key', (5.0, -5.5, 7.0), 1400, 5.0, (1.0, 0.96, 0.9))
    area('Fill', (-6.0, -4.0, 4.0), 700, 6.0, (0.85, 0.9, 1.0))
    area('Rim', (-3.0, 6.0, 5.0), 1100, 4.0, (1.0, 0.9, 0.8))

    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 960
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.film_transparent = False
    scene.render.filepath = thumb_png
    try:
        scene.view_settings.look = 'AgX - Medium High Contrast'
    except Exception:
        pass
    bpy.ops.render.render(write_still=True)
    print('RENDERED', thumb_png)
