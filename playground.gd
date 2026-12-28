extends Node3D

func vis(p: Node, size: Vector3, pos: Vector3, color: String) -> void:
	var mesh: ArrayMesh = preload("res://highpoly.gd").box(size)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	preload("res://roughness.gd").apply(mat)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	p.add_child(m)

func body(b: PhysicsBody3D, pos: Vector3, size: Vector3) -> PhysicsBody3D:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = pos
	add_child(b)
	return b

func solid(pos: Vector3, size: Vector3, color: String) -> PhysicsBody3D:
	var b := body(StaticBody3D.new(), pos, size)
	vis(b, size, Vector3.ZERO, color)
	return b

func loose(pos: Vector3, size: Vector3, weight: float) -> RigidBody3D:
	var r: RigidBody3D = body(RigidBody3D.new(), pos, size)
	r.mass = weight
	r.add_to_group("grab")
	return r

func _ready() -> void:
	for i in 6:
		vis(loose(Vector3(i - 3, 1 + i * .3, -8), Vector3.ONE, 2.0), Vector3.ONE, Vector3.ZERO, "b07a3c")
	for i in 3:
		var chair := loose(Vector3(i * 2.5 - 4, 1, -4), Vector3(.9, 1.4, .9), 1.5)
		vis(chair, Vector3(.9, .15, .9), Vector3.ZERO, "d35400")
		vis(chair, Vector3(.9, .8, .12), Vector3(0, .45, -.39), "d35400")
		for x in [-.36, .36]:
			for z in [-.36, .36]:
				vis(chair, Vector3(.12, .7, .12), Vector3(x, -.35, z), "5d4037")
	solid(Vector3(10, 3, -10), Vector3(6, 6, 1), "26a69a").add_to_group("climb")
	solid(Vector3(10, 5.8, -12.5), Vector3(6, .4, 4), "80cbc4")
	solid(Vector3(16, 1.5, 0), Vector3(4, .4, 10), "ffca28").rotation.x = .3
	var post := solid(Vector3(-10, 1.5, -10), Vector3(.3, 3, .3), "4e342e")
	solid(Vector3(-7.4, 1.5, -10), Vector3(.3, 3, .3), "4e342e")
	var door: RigidBody3D = body(RigidBody3D.new(), Vector3(-8.7, 1.6, -10), Vector3(2.2, 2.8, .2))
	door.mass = 3.0
	door.angular_damp = 1.5
	vis(door, Vector3(2.2, 2.8, .2), Vector3.ZERO, "8d6e63")
	var hinge := HingeJoint3D.new()
	hinge.position = Vector3(-9.8, 1.6, -10)
	hinge.rotation.x = PI / 2
	add_child(hinge)
	hinge.node_a = hinge.get_path_to(post)
	hinge.node_b = hinge.get_path_to(door)
	var ball := RigidBody3D.new()
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.5
	c.shape = s
	ball.add_child(c)
	var sm := SphereMesh.new()
	sm.radius = 1.5
	sm.height = 3.0
	var m := MeshInstance3D.new()
	m.mesh = sm
	c.add_child(m)
	ball.mass = 6.0
	ball.position = Vector3(6, 2, 2)
	add_child(ball)
