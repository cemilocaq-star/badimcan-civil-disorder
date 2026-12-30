# Light car for traffic and distant parking, decimated from models/car.glb (CC BY 4.0, see CREDITS.md).
# Run: python tools/blender/car_lod.py
import bpy, os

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

# keep the wheel positions, then merge everything into one mesh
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
bpy.ops.mesh.remove_doubles(threshold=0.004)
bpy.ops.object.mode_set(mode="OBJECT")
car.data.calc_loop_triangles()
before = len(car.data.loop_triangles)
mod = car.modifiers.new("d", "DECIMATE")
mod.ratio = 9000.0 / before
bpy.ops.object.modifier_apply(modifier="d")
for o in list(bpy.data.objects):
    if o != car:
        bpy.data.objects.remove(o)
car.name = "CarLod"
car.data.calc_loop_triangles()
print("triangles", before, "->", len(car.data.loop_triangles))
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "models", "car_lod.glb"), export_format="GLB",
                          export_apply=True, export_yup=True, export_tangents=False, export_image_format="NONE")
