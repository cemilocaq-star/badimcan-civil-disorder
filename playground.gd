extends Node3D
const A = preload("res://assets.gd")

func dress(p: Node, name: String, pos := Vector3.ZERO) -> Node3D:
	var n := A.model(load("res://models/%s.glb" % name))
	n.position = pos
	p.add_child(n)
	return n

func body(b: PhysicsBody3D, pos: Vector3, size: Vector3) -> PhysicsBody3D:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = pos
	add_child(b)
	return b

func solid(pos: Vector3, size: Vector3, name := "") -> PhysicsBody3D:
	var b := body(StaticBody3D.new(), pos, size)
	if name != "": dress(b, name)
	return b

func loose(pos: Vector3, size: Vector3, weight: float, name: String) -> RigidBody3D:
	var r: RigidBody3D = body(RigidBody3D.new(), pos, size)
	r.mass = weight
	r.add_to_group("grab")
	r.add_to_group("loose")
	dress(r, name)
	return r

func _ready() -> void:
	for i in 6:
		loose(Vector3(i - 3, 1 + i * .3, -8), Vector3.ONE, 2.0, "crate")
	for i in 3:
		loose(Vector3(i * 2.5 - 4, 1, -4), Vector3(.9, 1.4, .9), 1.5, "chair")
	solid(Vector3(10, 3, -10), Vector3(6, 6, 1), "climbwall").add_to_group("climb")
	solid(Vector3(10, 5.8, -12.5), Vector3(6, .4, 4), "deck")
	solid(Vector3(16, 1.5, 0), Vector3(4, .4, 10), "ramp").rotation.x = .3
	var post := solid(Vector3(-10, 1.5, -10), Vector3(.3, 3, .3), "post")
	solid(Vector3(-7.4, 1.5, -10), Vector3(.3, 3, .3), "post")
	var door: RigidBody3D = body(RigidBody3D.new(), Vector3(-8.7, 1.6, -10), Vector3(2.2, 2.8, .2))
	door.mass = 3.0
	door.angular_damp = 1.5
	door.add_to_group("loose")
	dress(door, "door")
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
	dress(ball, "ball")
	ball.mass = 6.0
	ball.position = Vector3(6, 2, 2)
	ball.add_to_group("loose")
	add_child(ball)
