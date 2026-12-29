extends RefCounted
const A = preload("res://assets.gd")

# Detailed GLB per weapon; surfaces named "wpaint_*" take the chosen skin.
static func build(w: Dictionary, skin: Array) -> Node3D:
	var root: Node3D = A.model(load("res://models/weapon_%s.glb" % w.id))
	if skin[1] == "": return root
	var m := A.std(Color(skin[1]), .3, skin[2])
	A.coat(m)
	if skin[0] == "Neon": A.glow(m, Color(skin[1]), 1.8)
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name.begins_with("wpaint"):
				part.set_surface_override_material(i, m)
	return root

# glowing projectile: "s" ellipsoid, "b" box
static func part(shape: String, size: Vector3, color: Color, seg := 48) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	if shape == "b":
		var box := BoxMesh.new()
		box.size = size
		m.mesh = box
	else:
		var ball := SphereMesh.new()
		ball.radius = .5
		ball.height = 1.0
		ball.radial_segments = seg
		ball.rings = seg / 2
		m.mesh = ball
		m.scale = size
	m.material_override = A.glow(A.std(color, .3), color, 3.0)
	return m
