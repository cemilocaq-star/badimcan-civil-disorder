extends CharacterBody3D
var pivot: Node3D
var model: Node3D
var brows: Array[Node3D] = []
var mouth: Node3D
var held: RigidBody3D
var rag: RigidBody3D
var rag_time := 0.0
var slide_time := 0.0
var t := 0.0
var was_floor := true
var carrier = null
var friend = null
var dance_time := 0.0
var ride: Node3D = null
var push := Vector3.ZERO
var authoritative := true   # this machine decides what happens to this body
var server_rag := false     # client: the host says we are ragdolled / being carried
var server_carried := false
var pose := 0               # 0 standing, 1 sitting
var seat := Vector3.ZERO
var seat_yaw := 0.0
var seat_exit := Vector3.ZERO
var boost_time := 0.0       # after a snack

func ride_index() -> int:
	return get_tree().get_nodes_in_group("parked").find(ride) if ride else -1

func set_server_state(ragdolled: bool, carried: bool, index: int, new_pose: int) -> void:
	server_rag = ragdolled
	server_carried = carried
	pose = new_pose
	var cars := get_tree().get_nodes_in_group("parked")
	var car: Node3D = cars[index] if index >= 0 and index < cars.size() else null
	if car != ride:
		if ride: ride.visible = true
		ride = car
		if ride: ride.visible = false
		pivot.get_node("Car").visible = ride != null

func sit(at: Vector3, yaw: float, exit := Vector3.INF) -> void:
	if rag or carrier or ride: return
	release()
	if held: grab()
	pose = 1
	seat = at
	seat_yaw = yaw
	seat_exit = exit if exit != Vector3.INF else at + Vector3(sin(yaw), 0, cos(yaw)) * 0.9

func stand() -> void:
	if pose == 0: return
	pose = 0
	position = seat_exit + Vector3(0, 0.1, 0)
	velocity = Vector3.ZERO

func setup() -> void:
	pivot = get_child(1)
	model = pivot.get_child(0)
	add_to_group("player")
	brows = [model.get_node("BrowL"), model.get_node("BrowR")]
	mouth = model.get_node("MouthOpen")

func emotion(e: String) -> void:
	var tilt := 0.0
	if e == "effort": tilt = .45
	if e == "shock": tilt = -.35
	brows[0].rotation.z = -tilt
	brows[1].rotation.z = tilt
	mouth.visible = e == "shock"

func forward() -> Vector3:
	return Vector3(sin(pivot.rotation.y), 0, cos(pivot.rotation.y))

func jump() -> void:
	if pose == 1:
		stand()
	elif carrier:
		carrier.release()
		velocity.y = 9.0
	elif rag == null and is_on_floor():
		velocity.y = 11.0
		model.scale = Vector3(.82, 1.25, .82)

func slide() -> void:
	if rag == null and is_on_floor() and slide_time <= 0.0:
		slide_time = .8

func grab() -> void:
	if rag or carrier or pose == 1: return
	if friend:
		var f = friend
		release()
		f.ragdoll(forward() * 12.0 + Vector3.UP * 7.0)
		return
	if not held:
		for p in get_tree().get_nodes_in_group("player"):
			if p != self and p.carrier == null and p.rag == null and p.pose == 0 and p.position.distance_to(position) < 2.5:
				friend = p
				p.carrier = self
				p.get_child(0).disabled = true
				return
	if held:
		held.freeze = false
		held.get_child(0).disabled = false
		held.apply_central_impulse((forward() * 9.0 + Vector3.UP * 4.0) * held.mass)
		held = null
		return
	var best := 2.8
	for b in get_tree().get_nodes_in_group("grab"):
		var d: float = b.global_position.distance_to(global_position + Vector3.UP)
		if d < best:
			best = d
			held = b
	if held:
		held.freeze = true
		held.get_child(0).disabled = true

func ragdoll(push := Vector3(0, 7, 0)) -> void:
	if rag: return
	stand()
	if ride: use_car()
	if carrier: carrier.release()
	release()
	if held: grab()
	slide_time = 0.0
	rag = RigidBody3D.new()
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = .7
	s.height = 2.2
	c.shape = s
	rag.add_child(c)
	get_parent().add_child(rag)
	rag.global_position = global_position + Vector3.UP * 1.2
	rag.linear_velocity = push
	rag.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-3, 3), randf_range(-7, 7))
	pivot.reparent(rag, false)
	pivot.transform = Transform3D(Basis(), Vector3(0, -1.1, 0))
	get_child(0).disabled = true
	rag_time = 2.2
	emotion("shock")

func drive(dir: Vector3, dt: float, driving: bool) -> void:
	t += dt
	if carrier:
		global_position = carrier.global_position + Vector3.UP * (1.2 if carrier.ride else 2.3)
		if carrier.ride: global_position -= carrier.forward() * 1.4
		velocity = Vector3.ZERO
		pivot.rotation.x = 0.0 if carrier.ride else -1.5
		emotion("shock")
		return
	if pose == 1:
		if dir.length() > 0.5: stand()
		else:
			position = seat
			velocity = Vector3.ZERO
			pivot.rotation = Vector3(0, seat_yaw, 0)
			model.position = Vector3(0, -0.25, 0)
			model.scale = model.scale.lerp(Vector3.ONE, 10.0 * dt)
			model.rotation = Vector3.ZERO
			return
	if rag:
		rag_time -= dt
		global_position = rag.global_position - Vector3.UP * 1.1
		if rag_time <= 0.0:
			pivot.reparent(self, false)
			pivot.transform = Transform3D.IDENTITY
			global_position = rag.global_position
			rag.queue_free()
			rag = null
			get_child(0).disabled = false
			velocity = Vector3.ZERO
			emotion("happy")
		return
	var speed := 45.0 if ride else (9.0 if dir.length() > .9 else 5.0)
	boost_time = maxf(boost_time - dt, 0.0)
	if boost_time > 0.0 and not ride: speed *= 1.35
	pivot.get_node("Car").visible = ride != null
	var move := dir * speed
	slide_time -= dt
	if slide_time > 0.0: move = forward() * 15.0
	velocity = Vector3(move.x + push.x, velocity.y - 26.0 * dt, move.z + push.z)
	move_and_slide()
	push = Vector3.ZERO
	var climbing := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var other = c.get_collider()
		var wall := absf(c.get_normal().y) < .4
		if other.is_in_group("bounce") and c.get_normal().y > .7: velocity.y = 24.0
		if other.is_in_group("chute"): push = Vector3(c.get_normal().x, 0, c.get_normal().z) * 30.0
		if other is RigidBody3D:
			if other.linear_velocity.length() > 7.0:
				ragdoll(other.linear_velocity + Vector3.UP * 5.0)
				return
			other.apply_central_impulse(-c.get_normal() * (6.0 if slide_time > 0.0 else 1.2))
		elif wall and other.is_in_group("climb") and dir.length() > .3:
			velocity.y = 6.0
			climbing = true
		elif wall and slide_time > 0.0:
			ragdoll(c.get_normal() * 8.0 + Vector3.UP * 7.0)
			return
	if slide_time <= 0.0 and dir.length() > .1:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(dir.x, dir.z), 12.0 * dt)
	pivot.rotation.x = -1.1 if slide_time > 0.0 else 0.0
	if is_on_floor() and not was_floor: model.scale = Vector3(1.25, .75, 1.25)
	was_floor = is_on_floor()
	# behind the wheel the eggplant shrinks into the driver's seat
	model.scale = model.scale.lerp(Vector3.ONE * (.45 if ride else 1.0), 10.0 * dt)
	model.rotation.z = sin(t * 13.0) * .13 * dir.length() if is_on_floor() else 0.0
	if held:
		held.global_position = global_position + Vector3.UP * 3.2
	dance_time -= dt
	model.rotation.y = t * 9.0 if dance_time > 0.0 else 0.0
	model.position = Vector3(.38, .22, -.15) if ride else Vector3(0, absf(sin(t * 8.0)) * .5 if dance_time > 0.0 else 0.0, 0)
	emotion("effort" if held or climbing else "happy")

func release() -> void:
	if friend:
		friend.carrier = null
		friend.get_child(0).disabled = false
		friend = null

func leave() -> void:
	if ride: use_car()
	if carrier: carrier.release()
	release()
	if held: grab()
	if rag: rag.queue_free()

func dance() -> void:
	if rag == null and carrier == null:
		dance_time = 3.0

func use_car() -> void:
	if rag or pose == 1: return
	if ride:
		ride.global_position = global_position + forward().cross(Vector3.UP) * 3.0
		ride.rotation.y = pivot.rotation.y
		ride.visible = true
		ride = null
		pivot.get_node("Car").visible = false
		model.position = Vector3.ZERO
		model.scale = Vector3.ONE
		return
	if carrier:
		carrier.release()
		return
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if p != self and p.ride and not p.friend and p.position.distance_to(position) < 5.0:
			p.friend = self
			carrier = p
			get_child(0).disabled = true
			return
	for v: Node3D in get_tree().get_nodes_in_group("parked"):
		if v.visible and v.global_position.distance_to(global_position) < 5.0:
			ride = v
			v.visible = false
			return
