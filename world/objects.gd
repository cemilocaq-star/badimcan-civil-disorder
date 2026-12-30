extends Node
# Replicates loose physics objects (crates, chairs, ball, door) and parked cars.
# The host simulates them; clients keep them frozen and follow the host's transforms.
const NEAR := 120.0

var main
var bodies: Array = []
var cars: Array = []
var _sent := {}  # [peer, index] -> transform last sent
var _goal := {}  # client: index -> target transform

func _ready() -> void:
	name = "Objects"
	add_to_group("replicated")
	bodies = get_tree().get_nodes_in_group("loose")
	cars = get_tree().get_nodes_in_group("parked")

func _list() -> Array:
	return bodies + cars

func set_client(on: bool) -> void:
	for b: RigidBody3D in bodies:
		b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		b.freeze = on
	_goal.clear()

func net_full() -> Variant:
	var out := {}
	var list := _list()
	for i in list.size():
		out[i] = [list[i].global_transform, list[i].visible]
	return out

func net_apply_full(d) -> void:
	var list := _list()
	for i in d:
		if i >= 0 and i < list.size():
			list[i].global_transform = d[i][0]
			list[i].visible = d[i][1]

func net_delta(peer: int, centre: Vector3) -> Variant:
	var out := {}
	var list := _list()
	for i in list.size():
		var t: Transform3D = list[i].global_transform
		if t.origin.distance_to(centre) > NEAR: continue
		var key := [peer, i]
		if _sent.has(key) and _sent[key].is_equal_approx(t): continue
		out[i] = t
		# resend now and then in case the packet was lost
		_sent[key] = t if randf() > 0.05 else Transform3D()
	return out if not out.is_empty() else null

func net_apply_delta(d) -> void:
	for i in d:
		_goal[i] = d[i]

func net_player_left(peer: int) -> void:
	for key in _sent.keys():
		if key[0] == peer: _sent.erase(key)

func _physics_process(dt: float) -> void:
	if not main.net.client: return
	var list := _list()
	for i in _goal.keys():
		var node: Node3D = list[i]
		node.global_transform = node.global_transform.interpolate_with(_goal[i], minf(1.0, dt * 14.0))
		if node.global_transform.origin.distance_to(_goal[i].origin) < 0.01:
			node.global_transform = _goal[i]
			_goal.erase(i)
