extends Node3D
# The game modes. The host runs the clock, decides who picked up what and who scored;
# everyone else is told the state.
#   1 "Dolma ovu"      collect the most dolmas in the district before time runs out
#   2 "Yıxma döyüşü"   knock others down: a player is 3 points, a townsperson 1
const L = preload("res://world/layout.gd")
const Loc = preload("res://core/loc.gd")
const T = preload("res://ui/theme.gd")

const FREE := 0
const HUNT := 1
const BRAWL := 2
const SECONDS := 180.0
const DOLMAS := 24
const REACH := 1.6
const WIN_MONEY := 100

var main
var mode := FREE
var left := 0.0
var scores := {}             # peer id -> points
var items: Array = []        # positions of the dolmas of this hunt
var taken: Array = []        # indices already picked up
var _nodes: Array = []
var _send := 0.0
var _hit_at := {}            # victim -> time, so one knock-down counts once
var _clock := 0.0
var _panel: PanelContainer
var _text: Label

func _ready() -> void:
	name = "Rounds"
	add_to_group("replicated")
	add_to_group("match")
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.theme = T.get_theme()
	_panel.add_theme_stylebox_override("panel", T.box(T.PANEL, 12, 12))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.position = Vector2(16, 96)
	_panel.visible = false
	layer.add_child(_panel)
	_text = T.label("", 15, T.TEXT, 700)
	_panel.add_child(_text)

# ------------------------------------------------------------------ host

func start_match(which: int) -> void:
	if main.net.client: return
	_clear()
	if which == FREE:
		_tell()
		return
	mode = which
	left = SECONDS
	scores = {1: 0}
	for id in main.net.avatars: scores[id] = 0
	if mode == HUNT: _place(_spots(int(main.net.room.get("district", 0))))
	_tell()
	main.net.event("Rounds", "begin", [mode])

func stop_match() -> void:
	if main.net.client or mode == FREE: return
	_clear()
	_tell()

# we left the room: forget its round, nobody is paid
func abandon() -> void:
	_clear()
	_panel.visible = false

func _clear() -> void:
	mode = FREE
	left = 0.0
	scores = {}
	taken = []
	_hit_at = {}
	_place([])

# open, level ground around the district's starting place
func _spots(district: int) -> Array:
	var out := []
	var centre: Vector3 = L.SPAWNS[clampi(district, 0, L.SPAWNS.size() - 1)]
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.8
	for attempt in 600:
		if out.size() >= DOLMAS: break
		var at := centre + Vector3(randf_range(-55, 55), 0, randf_range(-55, 55))
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 3.0, 1)
		var ground := space.intersect_ray(ray)
		if not ground or absf(ground.position.y) > 0.35: continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(Basis(), ground.position + Vector3.UP * 1.0)
		query.collision_mask = 1
		if not space.intersect_shape(query, 1).is_empty(): continue
		if out.any(func(p): return p.distance_to(ground.position) < 5.0): continue
		out.append(ground.position)
	return out

# called by the weapons system when something a shooter fired knocked somebody over
func knocked(shooter: int, victim: Node) -> void:
	if main.net.client or mode != BRAWL or not scores.has(shooter): return
	var key := victim.get_instance_id()
	if _clock - _hit_at.get(key, -10.0) < 2.5: return
	_hit_at[key] = _clock
	scores[shooter] += 3 if victim.is_in_group("player") else 1
	_tell()

func _finish() -> void:
	var best := 0
	var winners := []
	for id in scores:
		if scores[id] > best:
			best = scores[id]
			winners = [id]
		elif scores[id] == best and best > 0: winners.append(id)
	var names := ", ".join(winners.map(func(id): return str(main.net.players.get(id, {}).get("name", "?"))))
	for id in winners:
		# alone there is nobody to beat, so the pay follows the score
		main.economy.reward(id, WIN_MONEY if scores.size() > 1 else mini(best * 2, WIN_MONEY / 2))
	main.net.event("Rounds", "over", [names, best])
	_clear()
	_tell()

func _tell() -> void:
	_send = 1.0
	main.net.event("Rounds", "state", [_state()])

func _state() -> Array:
	return [mode, left, scores, items, taken]

# ------------------------------------------------------------------ everyone

func _place(list: Array) -> void:
	items = list
	for node in _nodes: node.queue_free()
	_nodes = []
	if list.is_empty(): return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.75, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.9, 0.2)
	mat.emission_energy_multiplier = 0.8
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.8
	mesh.material = mat
	for at in list:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = at + Vector3.UP * 0.9
		node.rotation.z = 1.2
		add_child(node)
		_nodes.append(node)

func _apply(state: Array) -> void:
	mode = int(state[0])
	left = float(state[1])
	scores = state[2]
	if state[3].size() != items.size() or state[3] != items: _place(state[3])
	taken = state[4]

func net_event(method: String, args: Array) -> void:
	match method:
		"state":
			if main.net.client: _apply(args[0])
		"begin":
			main.notify(Loc.t(main.net.MODES[int(args[0])]) + ": " + Loc.t("Başladı!"))
		"over":
			if str(args[0]) == "": main.notify(Loc.t("Vaxt bitdi. Heç kim xal qazanmadı."))
			else: main.notify("%s %s: %d" % [Loc.t("Qalib:"), args[0], int(args[1])])

func net_full() -> Variant:
	return _state()

func net_apply_full(d) -> void:
	_apply(d)

func net_player_joined(peer: int) -> void:
	if mode != FREE and not scores.has(peer):
		scores[peer] = 0
		_tell()

func net_player_left(peer: int) -> void:
	if scores.erase(peer): _tell()

func _process(dt: float) -> void:
	_clock += dt
	_panel.visible = mode != FREE and not (main.menu and main.menu.is_open)
	if mode == FREE: return
	for i in _nodes.size():
		var node: Node3D = _nodes[i]
		node.visible = not i in taken
		node.rotation.y += dt * 2.0
		node.position.y = items[i].y + 0.9 + sin(_clock * 2.5 + i) * 0.12
	left = maxf(left - dt, 0.0)
	_show()
	if main.net.client: return
	if mode == HUNT: _pick_up()
	_send -= dt
	if left <= 0.0 or (mode == HUNT and not items.is_empty() and taken.size() >= items.size()):
		_finish()
	elif _send <= 0.0: _tell()

func _pick_up() -> void:
	var changed := false
	for id in scores:
		var body = main.net.player_node(id)
		if body == null or body.rag: continue
		for i in items.size():
			if i in taken or body.position.distance_to(items[i]) > REACH: continue
			taken.append(i)
			scores[id] += 1
			changed = true
	if changed: _tell()

func _show() -> void:
	if not _panel.visible: return
	var lines := ["%s   %d:%02d" % [Loc.t(main.net.MODES[mode]), int(left) / 60, int(left) % 60]]
	if mode == HUNT: lines.append("%s: %d" % [Loc.t("Qalan dolma"), items.size() - taken.size()])
	var order: Array = scores.keys()
	order.sort_custom(func(a, b): return scores[a] > scores[b])
	for id in order.slice(0, 6):
		lines.append("%s  %d" % [main.net.players.get(id, {}).get("name", "?"), scores[id]])
	_text.text = "\n".join(lines)
