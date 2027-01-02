extends CanvasLayer
# The in-game overlay: who and where you are, money, notifications, the interaction prompt,
# multiplayer status, a small map and optional performance readouts.
const T = preload("res://ui/theme.gd")
const L = preload("res://world/layout.gd")
const Surface = preload("res://world/surface.gd")
const Settings = preload("res://core/settings.gd")
const Profile = preload("res://core/profile.gd")
const Loc = preload("res://core/loc.gd")
const Controls = preload("res://core/controls.gd")
const Day = preload("res://world/day.gd")
const MAP_COLORS := ["41632f", "33333a", "a7a29a", "c9a57c", "9c8a6c", "8b8883", "dcc48c", "8f9096", "6f5a41", "55565e"]

var main
var root := Control.new()
var name_label: Label
var money_label: Label
var place_label: Label
var net_chip: PanelContainer
var net_label: Label
var prompt_box: PanelContainer
var prompt_key: Label
var prompt_text: Label
var toasts := VBoxContainer.new()
var weapon_label: Label
var map: Control
var stats: Label
var graph: Control
var frames: PackedFloat32Array = []
var _map_tex: ImageTexture
var _slow := 0.0

func _ready() -> void:
	layer = 5
	root.theme = T.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# who and where
	var card := _panel(Vector2(16, 14))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	name_label = T.label("", 19, T.TEXT, 800)
	row.add_child(name_label)
	money_label = T.label("", 19, T.ACCENT, 800)
	row.add_child(money_label)
	place_label = T.label("", 15, T.MUTED)
	col.add_child(place_label)
	# map, top right
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", T.box(T.PANEL, 14, 5))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	frame.offset_left = -176
	frame.offset_right = -16
	frame.offset_top = 14
	frame.offset_bottom = 170
	map = Control.new()
	map.clip_contents = true
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.draw.connect(_draw_map)
	frame.add_child(map)
	net_chip = PanelContainer.new()
	net_chip.add_theme_stylebox_override("panel", T.box(T.PANEL, 10, 10))
	net_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(net_chip)
	net_chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	net_chip.offset_left = -176
	net_chip.offset_right = -16
	net_chip.offset_top = 176
	net_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	net_label = T.label("", 13, T.MUTED)
	net_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	net_chip.add_child(net_label)
	# notifications, top centre
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)
	toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toasts.offset_top = 16
	toasts.offset_left = -220
	toasts.offset_right = 220
	# interaction prompt, lower centre
	prompt_box = PanelContainer.new()
	prompt_box.add_theme_stylebox_override("panel", T.box(T.PANEL, 12, 12))
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_box)
	prompt_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_box.offset_top = -150
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 10)
	prompt_box.add_child(pr)
	prompt_key = T.label("E", 17, T.INK, 900)
	prompt_key.add_theme_stylebox_override("normal", T.box(T.ACCENT, 6, 9))
	pr.add_child(prompt_key)
	prompt_text = T.label("", 17, T.TEXT, 700)
	pr.add_child(prompt_text)
	prompt_box.visible = false
	# held weapon, lower right
	weapon_label = T.label("", 16, T.TEXT, 700)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.add_theme_constant_override("outline_size", 6)
	weapon_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	root.add_child(weapon_label)
	weapon_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	weapon_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	weapon_label.offset_right = -18
	weapon_label.offset_bottom = -14
	# performance
	stats = T.label("", 13, T.TEXT)
	stats.position = Vector2(18, 90)
	stats.add_theme_constant_override("outline_size", 5)
	stats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	root.add_child(stats)
	graph = Control.new()
	graph.position = Vector2(18, 170)
	graph.size = Vector2(240, 60)
	graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph.draw.connect(_draw_graph)
	root.add_child(graph)
	_map_tex = _make_map()
	main.net.notice.connect(toast)
	main.economy.message.connect(toast)
	main.weapons.changed.connect(func(text): weapon_label.text = text)

func _panel(at: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", T.box(T.PANEL, 14, 14))
	p.position = at
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	return p

func toast(text: String) -> void:
	if text == "": return
	while toasts.get_child_count() >= 4:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", T.box(T.PANEL, 10, 16))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(T.label(text, 16, T.TEXT, 700))
	toasts.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)

# an invitation from a friend, with a button to accept
func invite(who: String, accept: Callable) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", T.box(T.PANEL, 12, 14, T.ACCENT, 2))
	p.theme = T.get_theme()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	row.add_child(T.label(who + " " + Loc.t("sizi otağa dəvət edir"), 16, T.TEXT, 700))
	row.add_child(T.button(Loc.t("Qəbul et"), func():
		p.queue_free()
		accept.call(), true))
	row.add_child(T.button(Loc.t("Yox"), p.queue_free))
	var layer_up := CanvasLayer.new()
	layer_up.layer = 12
	add_child(layer_up)
	layer_up.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 70
	get_tree().create_timer(20.0).timeout.connect(func():
		if is_instance_valid(layer_up): layer_up.queue_free())

# the surface map painted as a street map, buildings stamped on top
func _make_map() -> ImageTexture:
	var src := Surface.build()
	var img := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGB8)
	var colors := []
	for c in MAP_COLORS: colors.append(Color(c))
	for y in src.get_height():
		for x in src.get_width():
			img.set_pixel(x, y, colors[src.get_pixel(x, y).r8])
	var specs := L.buildings()
	specs.append_array(L.ENTERABLE)
	for s in specs:
		var r := Rect2i(Vector2i(Vector2(s.x - s.w / 2.0, s.z - s.d / 2.0) - L.BOUNDS.position), Vector2i(s.w, s.d))
		img.fill_rect(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())), Color("d8ff6a") if s.has("id") else Color("5a4a70"))
	img.fill_rect(Rect2i(Vector2i(Vector2(L.CANAL.position.x, -470) - L.BOUNDS.position), Vector2i(L.CANAL.size.x, 600)), Color("2f7fa8"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _draw_map() -> void:
	var size := map.size
	var me := Vector2(main.player.position.x, main.player.position.z)
	var zoom := 1.15
	var half := size / 2.0
	map.draw_rect(Rect2(Vector2.ZERO, size), Color("26506b") if me.y > 60.0 else Color("35502a"))
	map.draw_set_transform(half, main.yaw, Vector2(zoom, zoom))
	map.draw_texture(_map_tex, L.BOUNDS.position - me)
	# other players
	for id in main.net.avatars:
		var p: Node3D = main.net.avatars[id]
		var at := (Vector2(p.position.x, p.position.z) - me).limit_length(half.x / zoom - 6.0)
		map.draw_circle(at, 4.5, Color.WHITE)
		map.draw_circle(at, 3.0, T.PURPLE)
	map.draw_set_transform(half, main.yaw - main.player.pivot.global_rotation.y + PI, Vector2.ONE)
	map.draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(6, 6), Vector2(0, 3), Vector2(-6, 6)]), T.ACCENT)
	map.draw_set_transform(Vector2.ZERO)

func _draw_graph() -> void:
	if not Settings.get_value("show_frame_graph"): return
	graph.draw_rect(Rect2(Vector2.ZERO, graph.size), Color(0, 0, 0, 0.45))
	for i in frames.size():
		var ms := frames[i]
		var h := minf(ms / 50.0, 1.0) * graph.size.y
		graph.draw_line(Vector2(i * 2.0, graph.size.y), Vector2(i * 2.0, graph.size.y - h), T.ACCENT if ms < 18.0 else (Color("ffcc33") if ms < 34.0 else T.DANGER), 1.5)
	graph.draw_line(Vector2(0, graph.size.y * (1.0 - 16.7 / 50.0)), Vector2(graph.size.x, graph.size.y * (1.0 - 16.7 / 50.0)), Color(1, 1, 1, 0.35))

func set_prompt(text: String) -> void:
	prompt_box.visible = text != ""
	prompt_key.visible = not main.touch_controls()
	if prompt_box.visible:
		prompt_text.text = text
		prompt_key.text = Controls.key_name("interact")
		prompt_box.reset_size()

func _process(dt: float) -> void:
	frames.append(dt * 1000.0)
	if frames.size() > 120: frames = frames.slice(1)
	map.queue_redraw()
	graph.visible = Settings.get_value("show_frame_graph")
	if graph.visible: graph.queue_redraw()
	_slow -= dt
	if _slow > 0.0: return
	_slow = 0.2
	var net = main.net
	name_label.text = Profile.get_data().name
	money_label.text = "%d ₼" % int(main.economy.mine.money)
	var clock: float = main.world.clock
	place_label.text = "%s  •  %02d:%02d  •  %s" % [Loc.t(L.district_at(main.player.position)), int(clock), int(fmod(clock, 1.0) * 6) * 10, Loc.t(Day.NAMES[main.world.weather])]
	if net.status == "connected" and net.in_session():
		var code: String = net.room.get("code", "")
		net_label.text = "%s%d/%d%s" % [(code + "  •  ") if code != "" else "", net.players.size(), net.room.get("max", 8), "  •  %d ms" % net.ping_ms if net.client else "  •  host"]
		net_chip.visible = true
	elif net.status != "":
		net_label.text = Loc.t("Qoşulur…" if net.status == "connecting" else "Yenidən qoşulur…")
		net_chip.visible = true
	else:
		net_chip.visible = false
	stats.visible = Settings.get_value("show_stats")
	if stats.visible:
		var avg := 0.0
		for f in frames: avg += f
		avg /= maxi(frames.size(), 1)
		stats.text = "%d FPS  •  %.1f ms\n%d draw calls  •  %.2f M tris\n%d MB video" % [Engine.get_frames_per_second(), avg,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]
