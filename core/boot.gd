extends Node
# First scene. Draws something at once (building the city can block a phone for seconds) and
# records how far each launch got, so a crash can be reported without a cable or logcat.
const T = preload("res://ui/theme.gd")
const Settings = preload("res://core/settings.gd")
const Loc = preload("res://core/loc.gd")
const MAIN := "res://main.tscn"
const SETTLE := 3.0          # seconds of running game before a launch counts as good

static var path := "user://boot.json"

var _game: Node
var _ran := 0.0
var _screen: CanvasLayer
var _box: VBoxContainer

func _ready() -> void:
	var last := read()
	_make_screen()
	if last.get("stage", "ok") != "ok":
		await _report(last)
	_say(Loc.t("Şəhər hazırlanır…"))
	mark("building")
	await _frames(2)  # let the text reach the screen before the long build
	_game = load(MAIN).instantiate()
	get_tree().root.add_child(_game)
	# a launch that failed last time starts with the lightest graphics
	if last.get("stage", "ok") != "ok":
		Settings.set_preset(0)
		_game.apply_settings()
	mark("first frame")
	await _frames(3)
	_screen.queue_free()
	_screen = null
	mark("running")

func _process(dt: float) -> void:
	if _game == null or _screen != null: return
	_ran += dt
	if _ran >= SETTLE:
		mark("ok")
		queue_free()

# closing the window or leaving the app after the game appeared is not a crash
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and _game != null and _screen == null:
		mark("ok")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

static func read() -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}

static func mark(stage: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"stage": stage, "engine": Engine.get_version_info().string,
		"system": "%s %s" % [OS.get_name(), OS.get_model_name()],
		"gpu": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method()}))
	f.close()

func _make_screen() -> void:
	_screen = CanvasLayer.new()
	_screen.layer = 100
	add_child(_screen)
	var back := ColorRect.new()
	back.color = T.INK
	back.theme = T.get_theme()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(centre)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	centre.add_child(_box)

func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()

func _say(text: String) -> void:
	_clear()
	for line in [T.label("BADIMCAN", 42, T.TEXT, 900), T.label(text, 18, T.MUTED)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(line)

# errors written by the launch before this one (Godot keeps older logs next to godot.log)
static func old_errors(limit := 8) -> PackedStringArray:
	var out := PackedStringArray()
	var files := Array(DirAccess.get_files_at("user://logs")).filter(func(n): return n != "godot.log" and n.ends_with(".log"))
	if files.is_empty(): return out
	files.sort()  # the names carry the time, so the last one is the newest
	for line in FileAccess.get_file_as_string("user://logs/" + files[-1]).split("\n"):
		if line.contains("ERROR"): out.append(line.strip_edges().left(110))
	return out.slice(maxi(out.size() - limit, 0))

func _report(last: Dictionary) -> void:
	var lines := PackedStringArray()
	for key in ["stage", "engine", "system", "gpu", "renderer"]:
		lines.append("%s: %s" % [key, last.get(key, "?")])
	lines.append_array(old_errors())
	var text := "\n".join(lines)
	_clear()
	_box.add_child(T.label(Loc.t("Oyun keçən dəfə açıla bilmədi"), 26, T.DANGER, 900))
	_box.add_child(T.label(Loc.t("Bu ekranın şəklini göndərin. İndi ən yüngül qrafika ilə açılacaq."), 16, T.MUTED))
	_box.add_child(T.label(text, 14))
	_box.add_child(T.button(Loc.t("Kopyala"), DisplayServer.clipboard_set.bind(text)))
	var go := T.button(Loc.t("Davam et"), func(): pass, true)
	_box.add_child(go)
	go.grab_focus()
	await go.pressed
