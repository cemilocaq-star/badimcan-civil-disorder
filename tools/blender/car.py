# Game-ready car from the Khronos "CarConcept" sample (CC BY 4.0, see CREDITS.md).
#   python3 tools/blender/car.py path/to/CarConcept.glb
# Merges parts, keeps the four wheels separate, replaces trademark logos and scales it for the game.
import sys, os, tempfile
import bpy, mathutils
from PIL import Image, ImageDraw, ImageFont

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "car.glb")
SCALE, LIFT = 1.22, .035

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

def font(px):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "C:/Windows/Fonts/arialbd.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, px)
    return ImageFont.load_default(px)

def replace(old_name, pil, color_space):
    old = bpy.data.images.get(old_name)
    if old is None:
        return
    path = os.path.join(tempfile.mkdtemp(), old_name + ".png")
    pil.save(path)
    new = bpy.data.images.load(path)
    new.colorspace_settings.name = color_space
    new.pack()
    for m in bpy.data.materials:
        for n in (m.node_tree.nodes if m.node_tree else []):
            if n.type == "TEX_IMAGE" and n.image == old:
                n.image = new

mark = Image.new("RGB", (512, 128), (0, 0, 0))
d = ImageDraw.Draw(mark); d.text((256, 64), "BADIMCAN", font=font(70), fill=(225, 225, 228), anchor="mm")
replace("Image_3", mark, "sRGB")
side = Image.new("RGB", (1024, 1024), (23, 23, 23))
word = Image.new("RGBA", (420, 80), (0, 0, 0, 0))
ImageDraw.Draw(word).text((210, 40), "BADIMCAN", font=font(52), fill=(190, 190, 190, 255), anchor="mm")
side.paste(word.rotate(90, expand=True), (8, 300), word.rotate(90, expand=True))
replace("Image_10", side, "sRGB")
replace("Image_11", Image.new("RGB", (64, 64), (128, 128, 255)), "Non-Color")

meshes = [o for o in bpy.data.objects if o.type == "MESH"]
groups = {}
for o in meshes:
    p, key = o, "Body"
    while p:
        for w in ("WheelFrontL", "WheelFrontR", "WheelRearL", "WheelRearR"):
            if p.name == w:
                key = w
        p = p.parent
    groups.setdefault(key, []).append(o)

view = bpy.context.view_layer
for o in meshes:
    if "Wipers" in o.name and len(o.data.polygons) > 6000:
        mod = o.modifiers.new("d", "DECIMATE"); mod.ratio = .25
        view.objects.active = o
        bpy.ops.object.modifier_apply(modifier=mod.name)
world = {o.name: o.matrix_world.copy() for o in meshes}
fix = mathutils.Matrix.Scale(SCALE, 4) @ mathutils.Matrix.Translation((0, 0, LIFT))
for o in meshes:
    o.parent = None
    if o.data.users > 1:
        o.data = o.data.copy()
    o.data.transform(fix @ world[o.name])
    if world[o.name].determinant() < 0:
        o.data.flip_normals()
    o.matrix_world = mathutils.Matrix.Identity(4)
    for i, uv in enumerate(o.data.uv_layers):
        uv.name = "UVMap" if i == 0 else "UVMap%d" % i

for key, parts in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    view.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = key
    parts[0].data.name = key
    if key != "Body":
        pts = [v.co for v in parts[0].data.vertices]
        c = mathutils.Vector([(min(p[i] for p in pts) + max(p[i] for p in pts)) / 2 for i in range(3)])
        parts[0].data.transform(mathutils.Matrix.Translation(-c))
        parts[0].location = c
    print(key, len(parts[0].data.polygons))
for o in list(bpy.data.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True, export_tangents=False)
print("car.glb", os.path.getsize(OUT) // 1024, "KB")
