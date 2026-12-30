# Light car for traffic and distant parking, decimated from models/car.glb (CC BY 4.0, see CREDITS.md).
# Run: python tools/blender/car_lod.py
import bpy, math, os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "models", "car.glb"))


def flat(name, color, rough, metal):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


paint = flat("paint", (0.8, 0.8, 0.8), 0.25, 0.5)
glass = flat("carglass", (0.02, 0.035, 0.05), 0.05, 0.7)
dark = flat("cardark", (0.012, 0.012, 0.014), 0.8, 0.0)
chrome = flat("carchrome", (0.55, 0.56, 0.6), 0.25, 1.0)
tail = flat("cartail", (0.5, 0.01, 0.01), 0.2, 0.2)
head = flat("carhead", (0.85, 0.87, 0.82), 0.1, 0.4)


def pick(name):
    if name.startswith("Paint"): return paint
    if name in ("Glass", "Mirror"): return glass
    if name in ("Rim1", "Rim2", "Disc"): return chrome
    if name in ("Brakelight", "Signallight"): return tail
    if name == "Headlight": return head
    return dark


meshes = [o for o in bpy.data.objects if o.type == "MESH"]
# the cabin interior is invisible through the dark glass
inside = ("Interior", "Floormat", "Dashboard", "Panel Sides")
for o in meshes:
    bm_materials = [m.name for m in o.data.materials]
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(o.data)
    doomed = [f for f in bm.faces if bm_materials[f.material_index].startswith(inside)]
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bm.to_mesh(o.data)
    bm.free()
    for i, slot in enumerate(o.data.materials):
        o.data.materials[i] = pick(slot.name)

# The four detailed wheels are replaced with simple ones: decimated spokes turn to mush.
from mathutils import Vector
hubs = []
for o in [o for o in meshes if o.name.startswith("Wheel")]:
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    hubs.append(((lo + hi) / 2, hi - lo))
    meshes.remove(o)
    bpy.data.objects.remove(o)


# Bake the wheel positions, then split by material so that each surface is simplified
# on its own: decimating the whole car at once tears holes where surfaces meet.
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join()
car = bpy.context.view_layer.objects.active
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.002)
bpy.ops.mesh.separate(type="MATERIAL")
bpy.ops.object.mode_set(mode="OBJECT")

BUDGET = {"paint": 6000, "carglass": 1000, "cardark": 900, "carchrome": 200, "cartail": 200, "carhead": 240}
parts = [o for o in bpy.data.objects if o.type == "MESH" and len(o.data.polygons)]
before = after = 0
for o in parts:
    o.data.calc_loop_triangles()
    n = len(o.data.loop_triangles)
    name = o.data.materials[o.data.polygons[0].material_index].name
    before += n
    bpy.context.view_layer.objects.active = o
    if n > BUDGET[name] and name != "carchrome":
        mod = o.modifiers.new("d", "DECIMATE")
        mod.ratio = BUDGET[name] / n
        bpy.ops.object.modifier_apply(modifier="d")
    o.data.calc_loop_triangles()
    after += len(o.data.loop_triangles)
def part(mat, pos, scale=(1, 1, 1), ry=0.0):
    o = bpy.context.view_layer.objects.active
    o.location = pos
    o.scale = scale
    o.rotation_euler.y = ry
    o.data.materials.clear()
    o.data.materials.append(mat)
    for f in o.data.polygons:
        f.material_index = 0
    parts.append(o)


for centre, size in hubs:
    radius, width = size.z / 2, size.x
    side = 1.0 if centre.x > 0 else -1.0
    face = centre + Vector((side * width * 0.36, 0, 0))
    bpy.ops.mesh.primitive_torus_add(major_radius=radius * 0.77, minor_radius=radius * 0.23,
                                     major_segments=24, minor_segments=8, rotation=(0, math.pi / 2, 0))
    bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
    part(dark, centre, (width / (radius * 0.46), 1, 1))
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=radius * 0.62, depth=width * 0.5, rotation=(0, math.pi / 2, 0))
    bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
    part(dark, centre)
    bpy.ops.mesh.primitive_torus_add(major_radius=radius * 0.57, minor_radius=radius * 0.045,
                                     major_segments=24, minor_segments=6, rotation=(0, math.pi / 2, 0))
    bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
    part(chrome, face)
    for k in range(5):
        a = k * math.tau / 5
        bpy.ops.mesh.primitive_cube_add(size=1)
        bpy.ops.object.transform_apply()
        o = bpy.context.view_layer.objects.active
        for v in o.data.vertices:
            v.co.x *= width * 0.06
            v.co.y *= radius * 0.13
            v.co.z = v.co.z * radius * 0.56 + radius * 0.28
        o.rotation_euler.x = a
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        part(chrome, face)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=radius * 0.13, depth=width * 0.12, rotation=(0, math.pi / 2, 0))
    bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
    part(chrome, face)

bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
car = bpy.context.view_layer.objects.active
for o in list(bpy.data.objects):
    if o != car:
        bpy.data.objects.remove(o)
car.name = "CarLod"
print("triangles", before, "->", after)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "models", "car_lod.glb"), export_format="GLB",
                          export_apply=True, export_yup=True, export_tangents=False, export_image_format="NONE")
