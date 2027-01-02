extends CanvasLayer
# Title screen, pause menu, rooms, friends and settings. Pages are rebuilt each time they open.
const T = preload("res://ui/theme.gd")
const Settings = preload("res://core/settings.gd")
const Profile = preload("res://core/profile.gd")
const Controls = preload("res://core/controls.gd")
const Loc = preload("res://core/loc.gd")
const D = preload("res://weapons/data.gd")
const Veg = preload("res://characters/veg.gd")
const SKIN_COLORS := Profile.SKIN_COLORS

var main
var is_open := false
var at_title := true          # nothing has been started yet: the camera circles the city
var page := ""
var root := Control.new()
var side: VBoxContainer
var body: VBoxContainer
var scroll: ScrollContainer
var side_panel: PanelContainer
var body_panel: PanelContainer
var tab := "graphics"
var _listening := []          # [action, slot, button] while rebinding
var _room_list: VBoxContainer
var _friend_list: VBoxContainer
var _public: Array = []
var _online := {}             # friend pid -> {name, code}
var _refresh := 0.0
var _join_password := ""
var _draft := {"name": "", "max": 8, "private": false, "password": "", "mode": 0, "district": 0, "lan": false}
var _quick := 0.0             # waiting for the room list to quick-join
var _shop_note := ""
var _spin: Node3D             # the character preview turns
var _back_frame := -1

const LABELS := {
	"texture_quality": ["Tekstura keyfiyyəti", ["Aşağı", "Orta", "Yüksək", "Ultra"]],
	"texture_filter": ["Tekstura filtri", ["Sadə", "Bilinear", "Anizotrop"]],
	"anisotropy": ["Anizotrop səviyyəsi", ["Sönülü", "2x", "4x", "8x", "16x"]],
	"shadow_quality": ["Kölgə keyfiyyəti", ["Sönülü", "Çox aşağı", "Aşağı", "Orta", "Yüksək", "Ultra"]],
	"shadow_resolution": ["Kölgə ölçüsü", [1024, 2048, 4096, 8192]],
	"shadow_distance": ["Kölgə məsafəsi", [30, 45, 70, 110, 140, 180, 240]],
	"soft_shadows": ["Yumşaq kölgələr"],
	"gi": ["Qlobal işıqlanma", ["Sönülü", "Orta", "Yüksək"]],
	"ssao": ["Kontakt kölgəsi (AO)", ["Sönülü", "Aşağı", "Orta", "Yüksək"]],
	"ssr": ["Ekran əksləri (SSR)", ["Sönülü", "Aşağı", "Orta", "Yüksək"]],
	"reflections": ["Əks keyfiyyəti", ["Sönülü", "Aşağı", "Orta", "Yüksək"]],
	"light_quality": ["İşıq keyfiyyəti", ["Aşağı", "Orta", "Yüksək", "Ultra"]],
	"volumetric_fog": ["Həcmli duman"],
	"volumetric_light": ["Həcmli işıq"],
	"clouds": ["Buludlar", ["Sönülü", "Aşağı", "Orta", "Yüksək"]],
	"water": ["Su", ["Sadə", "Orta", "Yüksək", "Ultra"]],
	"vegetation": ["Bitki örtüyü", ["Çox az", "Az", "Orta", "Çox", "Maksimum"]],
	"particles": ["Hissəciklər", ["Sönülü", "Az", "Orta", "Çox", "Maksimum"]],
	"antialiasing": ["Kənar hamarlama", ["Sönülü", "FXAA", "MSAA 2x", "MSAA 4x", "TAA", "MSAA 4x + FXAA"]],
	"render_scale": ["Render miqyası", [0.55, 0.7, 0.85, 1.0, 1.25]],
	"view_distance": ["Görünüş məsafəsi", [220, 320, 450, 650, 850, 1100, 1500]],
	"lod_quality": ["LOD keyfiyyəti", ["Aşağı", "Orta", "Yüksək", "Çox yüksək", "Maksimum"]],
	"geometry_detail": ["Həndəsə detalı", ["Aşağı", "Orta", "Yüksək", "Maksimum"]],
	"post_processing": ["Post-effektlər"],
	"motion_blur": ["Hərəkət bulanıqlığı"],
	"depth_of_field": ["Sahə dərinliyi"],
	"bloom": ["Parıltı (bloom)"],
	"color_grading": ["Rəng tənzimi"],
}
const SECTIONS := {
	"Teksturalar": ["texture_quality", "texture_filter", "anisotropy"],
	"Kölgələr": ["shadow_quality", "shadow_resolution", "shadow_distance", "soft_shadows"],
	"İşıqlandırma": ["gi", "ssao", "ssr", "reflections", "light_quality"],
	"Ətraf mühit": ["volumetric_fog", "volumetric_light", "clouds", "water", "vegetation", "particles"],
	"Görüntü": ["antialiasing", "render_scale", "view_distance", "lod_quality", "geometry_detail",
		"post_processing", "motion_blur", "depth_of_field", "bloom", "color_grading"],
}
const TABS := {"graphics": "Qrafika", "audio": "Səs", "controls": "İdarəetmə", "subtitles": "Subtitrlər",
	"game": "Oyun", "network": "Şəbəkə"}

func _ready() -> void:
	layer = 10
	root.theme = T.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var shade := TextureRect.new()
	var grad := GradientTexture2D.new()
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color(T.INK, 0.92))
	grad.gradient.set_color(1, Color(T.INK, 0.15))
	grad.width = 256
	grad.height = 4
	shade.texture = grad
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	side_panel = PanelContainer.new()
	side_panel.add_theme_stylebox_override("panel", T.box(Color.TRANSPARENT, 0, 28))
	side_panel.anchor_bottom = 1.0
	side_panel.offset_right = 310
	root.add_child(side_panel)
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side_panel.add_child(side)
	body_panel = PanelContainer.new()
	body_panel.anchor_right = 1.0
	body_panel.anchor_bottom = 1.0
	body_panel.offset_left = 320
	body_panel.offset_top = 28
	body_panel.offset_right = -28
	body_panel.offset_bottom = -28
	root.add_child(body_panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_panel.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	main.net.changed.connect(_net_changed)
	main.net.relay.rooms.connect(_got_rooms)
	main.net.relay.presence.connect(_got_presence)
	main.net.relay.invited.connect(_got_invite)
	main.economy.message.connect(func(text):
		_shop_note = text
		if is_open and page == "shop": show_page("shop"))
	main.economy.wallet_changed.connect(func():
		if is_open and page == "shop": show_page.call_deferred("shop"))

func open(which := "home") -> void:
	is_open = true
	root.visible = true
	main.set_menu(true)
	show_page(which)

func close() -> void:
	is_open = false
	at_title = false
	root.visible = false
	_listening = []
	main.net.lan.search(false)
	main.set_menu(false)
	Settings.save()

# Esc or the Android back button: close whatever is on top. Both can arrive for one press.
func back() -> void:
	if _back_frame == Engine.get_process_frames(): return
	_back_frame = Engine.get_process_frames()
	if main.games.kind != "": main.games.stop()
	elif main.touch.editing: main.touch.edit(false)
	else: toggle()

func toggle() -> void:
	if is_open: close()
	else: open("lobby" if main.net.in_session() else "home")

func show_page(which: String) -> void:
	var keep := scroll.scroll_vertical if which == page else 0
	if which != page: _shop_note = ""
	page = which
	_spin = null
	_listening = []
	_room_list = null
	_friend_list = null
	for c in side.get_children() + body.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	scroll.set_deferred("scroll_vertical", keep)
	main.net.lan.search(which in ["browser", "play"])
	_build_side()
	body_panel.visible = which != "home"
	match which:
		"play": _page_play()
		"create": _page_create()
		"join": _page_join()
		"browser": _page_browser()
		"friends": _page_friends()
		"lobby": _page_lobby()
		"settings": _page_settings()
		"shop": _page_shop()
		"character": _page_character()
		"modes": _page_modes()

# ------------------------------------------------------------------ navigation

func _build_side() -> void:
	var title := T.label("BADIMCAN", 42, T.TEXT, 900)
	side.add_child(title)
	var sub := T.label("CIVIL DISORDER", 16, T.ACCENT, 800)
	side.add_child(sub)
	side.add_child(_gap(18))
	var in_room: bool = main.net.in_session() or main.net.status != ""
	var items := []
	if not at_title: items.append(["Davam et", close, true])
	else: items.append(["Tək oyna", close, true])
	if in_room:
		items.append(["Otaq", show_page.bind("lobby"), false])
	else:
		items.append(["Onlayn oyna", show_page.bind("play"), false])
		items.append(["Otaq yarat", show_page.bind("create"), false])
		items.append(["Otağa qoşul", show_page.bind("join"), false])
		items.append(["Server siyahısı", show_page.bind("browser"), false])
		items.append(["Oyun rejimləri", show_page.bind("modes"), false])
	items.append(["Dostlar", show_page.bind("friends"), false])
	if main.has_method("open_characters"):
		items.append(["Personaj", main.open_characters, false])
	items.append(["Parametrlər", show_page.bind("settings"), false])
	if in_room: items.append(["Otaqdan çıx", _leave, false])
	items.append(["Oyundan çıx", _quit, false])
	for item in items:
		var b := T.button(Loc.t(item[0]), item[1], item[2])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(240, 40)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		side.add_child(b)
	side.add_child(_gap(10))
	var me: Dictionary = Profile.get_data()
	side.add_child(T.label("%s  •  %d ₼" % [me.name, int(main.economy.mine.money)], 14, T.MUTED))

func _leave() -> void:
	main.net.leave()
	show_page("home")

func _quit() -> void:
	Settings.save()
	get_tree().quit()

# ------------------------------------------------------------------ small widgets

func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c

func _head(text: String, note := "") -> void:
	body.add_child(T.label(Loc.t(text), 28, T.TEXT, 900))
	if note != "": _note(note)

func _note(text: String) -> void:
	var l := T.label(Loc.t(text), 14, T.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(l)

func _sub(text: String) -> void:
	body.add_child(_gap(6))
	body.add_child(T.label(Loc.t(text), 18, T.ACCENT, 800))

func _row(label: String, control: Control, parent: Node = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var l := T.label(Loc.t(label), 16)
	l.custom_minimum_size.x = 250
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	control.custom_minimum_size.x = 280
	row.add_child(control)
	(parent if parent else body).add_child(row)
	return row

func _options(items: Array, selected: int, changed: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i in items.size():
		o.add_item(Loc.t(str(items[i])) if items[i] is String else str(items[i]), i)
	o.select(clampi(selected, 0, items.size() - 1))
	o.item_selected.connect(changed)
	return o

func _check(on: bool, changed: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = on
	c.text = Loc.t("Aktiv" if on else "Sönülü")
	c.toggled.connect(func(v):
		c.text = Loc.t("Aktiv" if v else "Sönülü")
		changed.call(v))
	return c

func _slider(value: float, low: float, high: float, step: float, changed: Callable, percent := true) -> HBoxContainer:
	var box := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var show := func(v): return "%d%%" % roundi(v * 100) if percent else str(snappedf(v, step))
	var l := T.label(show.call(value), 14, T.MUTED)
	l.custom_minimum_size.x = 52
	s.value_changed.connect(func(v):
		l.text = show.call(v)
		changed.call(v))
	box.add_child(s)
	box.add_child(l)
	return box

func _edit(text: String, hint: String, changed: Callable, secret := false, limit := 32) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = Loc.t(hint)
	e.secret = secret
	e.max_length = limit
	e.text_changed.connect(changed)
	return e

func _actions(list: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for item in list:
		row.add_child(T.button(Loc.t(item[0]), item[1], item.size() > 2 and item[2]))
	body.add_child(row)
	return row

# ------------------------------------------------------------------ rooms

func _relay_note() -> bool:
	if main.net.relay.configured(): return true
	_note("Onlayn server hələ ayarlanmayıb. Yerli şəbəkə (LAN) otaqları işləyir; onlayn otaqlar üçün Parametrlər → Şəbəkə bölməsində server ünvanı yazın.")
	return false

func _page_play() -> void:
	_head("Onlayn oyna", "Açıq otağa avtomatik qoşulur; boş yer yoxdursa sizin üçün yeni açıq otaq yaradılır.")
	_relay_note()
	_actions([["Tez qoşul", _quick_join, true], ["Server siyahısı", show_page.bind("browser")]])
	if main.net.relay.configured(): main.net.relay.list_rooms()

func _quick_join() -> void:
	main.notify(Loc.t("Otaq axtarılır…"))
	_quick = 2.5
	if main.net.relay.configured(): main.net.relay.list_rooms()

func _finish_quick() -> void:
	_quick = 0.0
	for card in _public:
		if not card.get("locked", false) and int(card.get("count", 0)) < int(card.get("max", 0)):
			main.net.join_code(str(card.code))
			return
	for key in main.net.lan.found:
		var card: Dictionary = main.net.lan.found[key]
		if not card.locked and int(card.count) < int(card.max):
			main.net.join_lan(card.address, "", int(card.port))
			return
	var options := {"name": Profile.get_data().name + " — BADIMCAN", "max": 8}
	if main.net.relay.configured(): main.net.host_online(options)
	else: main.net.host_lan(options)

func _page_create() -> void:
	_head("Otaq yarat")
	var online: bool = _relay_note()
	if not online: _draft.lan = true
	if _draft.name == "": _draft.name = Profile.get_data().name + " — " + Loc.t("otaq")
	_row("Otağın adı", _edit(_draft.name, "Ad", func(t): _draft.name = t))
	var sizes: Array = main.net.SIZES
	_row("Oyunçu sayı", _options(sizes, sizes.find(_draft.max), func(i): _draft.max = sizes[i]))
	_row("Görünüş", _options(["Açıq", "Gizli (yalnız kodla)"], int(_draft.private), func(i): _draft.private = i == 1))
	_row("Şifrə", _edit(_draft.password, "İstəyə görə", func(t): _draft.password = t, true))
	_row("Oyun rejimi", _options(main.net.MODES, _draft.mode, func(i): _draft.mode = i))
	_row("Başlanğıc yeri", _options(main.net.DISTRICTS, _draft.district, func(i): _draft.district = i))
	var link := _options(["İnternet (kod ilə)", "Yerli şəbəkə (LAN)"], int(_draft.lan), func(i): _draft.lan = i == 1)
	link.set_item_disabled(0, not online)
	_row("Bağlantı", link)
	_actions([["Yarat", _create, true]])
	_note("12 və 16 nəfərlik otaqlar zəif telefonda ağır ola bilər.")

func _create() -> void:
	if _draft.lan:
		if main.net.host_lan(_draft): show_page("lobby")
	else:
		main.net.host_online(_draft)
		show_page("lobby")

func _page_join() -> void:
	_head("Otağa qoşul", "Dostunuzun verdiyi 5 simvollu otaq kodunu yazın.")
	var code := {"v": ""}
	var online: bool = _relay_note()
	if online:
		_row("Otaq kodu", _edit("", "XXXXX", func(t): code.v = t, false, 8))
		_row("Şifrə", _edit("", "İstəyə görə", func(t): _join_password = t, true))
		_actions([["Qoşul", func():
			if code.v.strip_edges() != "":
				main.net.join_code(code.v, _join_password)
				show_page("lobby"), true]])
	else:
		_note("LAN otaqları Server siyahısında görünür.")
		_actions([["Server siyahısı", show_page.bind("browser"), true]])
	if Settings.get_value("advanced_network"):
		_sub("Birbaşa ünvan (tərtibatçılar üçün)")
		var at := {"v": ""}
		_row("IP ünvanı", _edit("", "192.168.0.10", func(t): at.v = t, false, 64))
		_actions([["Ünvana qoşul", func():
			if main.net.join_lan(at.v.strip_edges(), _join_password): show_page("lobby")]])

func _page_browser() -> void:
	_head("Server siyahısı")
	_relay_note()
	_row("Şifrəli otaq üçün", _edit(_join_password, "Şifrə", func(t): _join_password = t, true))
	_actions([["Yenilə", func():
		if main.net.relay.configured(): main.net.relay.list_rooms()
		_fill_rooms()]])
	_room_list = VBoxContainer.new()
	_room_list.add_theme_constant_override("separation", 6)
	body.add_child(_room_list)
	if main.net.relay.configured(): main.net.relay.list_rooms()
	_fill_rooms()

func _room_row(title: String, detail: String, full: bool, join: Callable) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", T.box(T.RAISED, 10, 12))
	var row := HBoxContainer.new()
	p.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(T.label(title, 17, T.TEXT, 800))
	col.add_child(T.label(detail, 13, T.MUTED))
	row.add_child(col)
	var b := T.button(Loc.t("Dolu" if full else "Qoşul"), join, not full)
	b.disabled = full
	row.add_child(b)
	_room_list.add_child(p)

func _fill_rooms() -> void:
	if _room_list == null: return
	for c in _room_list.get_children():
		_room_list.remove_child(c)
		c.queue_free()
	var modes: Array = main.net.MODES
	for card in _public:
		var count := int(card.get("count", 0))
		var size := int(card.get("max", 8))
		var detail := "%s  •  %d/%d  •  %s %s  •  %d ms%s" % [card.get("code", ""), count, size, Loc.t("region:"), card.get("region", "?"),
			main.net.relay.ping_ms, "  •  " + Loc.t("şifrəli") if card.get("locked", false) else ""]
		_room_row(str(card.get("name", "?")), detail + "  •  " + Loc.t(modes[int(card.get("mode", 0)) % modes.size()]), count >= size, func():
			main.net.join_code(str(card.code), _join_password)
			show_page("lobby"))
	for key in main.net.lan.found:
		var card: Dictionary = main.net.lan.found[key]
		var detail := "LAN  •  %d/%d  •  %s%s" % [int(card.count), int(card.max), Loc.t(modes[int(card.mode) % modes.size()]),
			"  •  " + Loc.t("şifrəli") if card.locked else ""]
		_room_row(str(card.name), detail, int(card.count) >= int(card.max), func():
			if main.net.join_lan(card.address, _join_password, int(card.port)): show_page("lobby"))
	if _room_list.get_child_count() == 0:
		_room_list.add_child(T.label(Loc.t("Hələ açıq otaq tapılmadı."), 15, T.MUTED))

func _page_lobby() -> void:
	var net = main.net
	if not net.in_session() or net.status != "connected":
		_head("Otaq", "Qoşulur…" if net.status != "" else "Hazırda otaqda deyilsiniz.")
		if net.status != "": _actions([["Ləğv et", _leave]])
		return
	var me: int = net.my_id()
	var admin: bool = net.owner_peer == me
	_head(str(net.room.get("name", "Otaq")))
	var code: String = net.room.get("code", "")
	if code != "":
		var row := _actions([["Kodu kopyala", func():
			DisplayServer.clipboard_set(code)
			main.notify(Loc.t("Kod kopyalandı"))]])
		row.add_child(T.label(code, 30, T.ACCENT, 900))
	else:
		_note("LAN otağı: eyni şəbəkədəki oyunçular onu Server siyahısında görür.")
	_sub("%s  %d/%d" % [Loc.t("Oyunçular"), net.players.size(), net.room.get("max", 8)])
	for id in net.players:
		var p: Dictionary = net.players[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var tags := ("★ " if false else "") + (Loc.t("sahib") if id == net.owner_peer else "") + ("  host" if id == 1 else "")
		var l := T.label("%s%s" % [p.name, " (%s)" % Loc.t("siz") if id == me else ""], 17, T.TEXT, 700)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(T.label(tags.strip_edges(), 13, T.ACCENT, 800))
		row.add_child(T.label("%d ms" % int(p.get("ping", 0)) if id != 1 else "—", 13, T.MUTED))
		if id != me:
			row.add_child(T.button(Loc.t("Dost et"), _add_friend.bind(str(p.pid), str(p.name))))
			if admin:
				row.add_child(T.button(Loc.t("Sahibliyi ver"), net.give_ownership.bind(id)))
				if id != 1: row.add_child(T.button(Loc.t("Çıxar"), net.kick.bind(id)))
		body.add_child(row)
	_sub("Oyun")
	var mode := _options(net.MODES, int(net.room.get("mode", 0)), func(i): net.set_mode(i))
	mode.disabled = not admin
	_row("Oyun rejimi", mode)
	if admin:
		_actions([["Oyunu başlat", func():
			net.start_match()
			close(), true], ["Dost dəvət et", show_page.bind("friends")]])
	else:
		_actions([["Dost dəvət et", show_page.bind("friends")]])
		_note("Oyunu otaq sahibi başladır.")

# ------------------------------------------------------------------ friends

func _page_friends() -> void:
	_head("Dostlar", "Dost siyahısı bu cihazda saxlanır. Onlayn vəziyyət və dəvət üçün onlayn server lazımdır.")
	var me: Dictionary = Profile.get_data()
	var row := _actions([["ID-mi kopyala", func():
		DisplayServer.clipboard_set(me.id)
		main.notify(Loc.t("ID kopyalandı"))]])
	row.add_child(T.label(me.id, 16, T.ACCENT, 800))
	var add := {"id": "", "name": ""}
	_row("Dostun ID-si", _edit("", "16 simvol", func(t): add.id = t))
	_row("Adı", _edit("", "Ad", func(t): add.name = t, false, 20))
	_actions([["Əlavə et", func():
		_add_friend(add.id.strip_edges().to_lower(), add.name)
		show_page("friends"), true]])
	_sub("Siyahı")
	_friend_list = VBoxContainer.new()
	body.add_child(_friend_list)
	_fill_friends()
	_ask_presence()

func _add_friend(pid: String, who: String) -> void:
	var me: Dictionary = Profile.get_data()
	if pid.length() < 8 or pid == me.id:
		main.notify(Loc.t("ID düzgün deyil"))
		return
	if me.friends.any(func(f): return f.get("id") == pid):
		main.notify(Loc.t("Artıq dostlardadır"))
		return
	if me.friends.size() >= 100: return
	me.friends.append({"id": pid, "name": who if who.strip_edges() != "" else pid.substr(0, 6)})
	Profile.save()
	main.notify(Loc.t("Dost əlavə edildi"))

func _ask_presence() -> void:
	var ids: Array = Profile.get_data().friends.map(func(f): return f.id)
	if not ids.is_empty(): main.net.relay.ask_presence(ids)

func _fill_friends() -> void:
	if _friend_list == null: return
	for c in _friend_list.get_children():
		_friend_list.remove_child(c)
		c.queue_free()
	for f in Profile.get_data().friends:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var on: Dictionary = _online.get(f.id, {})
		var l := T.label(str(on.get("name", f.name)), 17, T.TEXT, 700)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(T.label(Loc.t("onlayn" if not on.is_empty() else "—"), 13, T.ACCENT if not on.is_empty() else T.MUTED, 800))
		if str(on.get("code", "")) != "" and not main.net.in_session():
			row.add_child(T.button(Loc.t("Qoşul"), func():
				main.net.join_code(str(on.code), _join_password)
				show_page("lobby")))
		if not on.is_empty() and main.net.in_session() and main.net.online:
			row.add_child(T.button(Loc.t("Dəvət et"), func():
				main.net.relay.invite(f.id)
				main.notify(Loc.t("Dəvət göndərildi"))))
		row.add_child(T.button(Loc.t("Sil"), func():
			Profile.get_data().friends.erase(f)
			Profile.save()
			_fill_friends()))
		_friend_list.add_child(row)
	if _friend_list.get_child_count() == 0:
		_friend_list.add_child(T.label(Loc.t("Siyahı boşdur."), 15, T.MUTED))

func _got_rooms(list: Array) -> void:
	_public = list.filter(func(c): return c is Dictionary and c.has("code"))
	_fill_rooms()
	if _quick > 0.0: _finish_quick()

func _got_presence(found: Dictionary) -> void:
	_online = found
	_fill_friends()

func _got_invite(from_name: String, code: String) -> void:
	main.hud.invite(from_name, func():
		if main.net.in_session(): main.net.leave(true)
		main.net.join_code(code)
		open("lobby"))

func _net_changed() -> void:
	if is_open and page == "lobby": show_page("lobby")
	elif is_open and page in ["create", "join", "browser", "play"] and main.net.status == "connected": show_page("lobby")

# ------------------------------------------------------------------ weapon shop

func _page_shop() -> void:
	var wallet: Dictionary = main.economy.mine
	_head("Silah dükanı", "Silah və görünüşləri burada alın. Pulu oyunlardan, hədəfləri vurmaqdan və gizli dolmalardan qazanın.")
	body.add_child(T.label("%d ₼" % int(wallet.money), 30, T.ACCENT, 900))
	if _shop_note != "": _note(_shop_note)
	for i in D.WEAPONS.size():
		var w: Dictionary = D.WEAPONS[i]
		var owned: bool = w.id in wallet.weapons
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var label := T.label(Loc.t(w.name), 18, T.TEXT, 800)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if owned:
			row.add_child(T.button(Loc.t("Götür"), _take.bind(i, 0), true))
		else:
			row.add_child(T.button("%s %d ₼" % [Loc.t("Al"), main.economy.PRICES[w.id]], _buy.bind(w.id, 0)))
		body.add_child(row)
		if not owned: continue
		var skins := HFlowContainer.new()
		skins.add_theme_constant_override("h_separation", 6)
		var have: Array = wallet.skins.get(w.id, [])
		for s in range(1, D.SKINS.size()):
			if have.any(func(x): return int(x) == s):
				skins.add_child(T.button("✓ " + Loc.t(D.SKINS[s][0]), _take.bind(i, s)))
			else:
				skins.add_child(T.button("%s %d ₼" % [Loc.t(D.SKINS[s][0]), main.economy.SKIN_PRICES[s]], _buy.bind(w.id, s)))
		body.add_child(skins)

func _buy(id: String, skin: int) -> void:
	main.net.request("Economy", "buy", [id, skin])

func _take(weapon: int, skin: int) -> void:
	main.weapons.equip(weapon, skin)
	close()

# ------------------------------------------------------------------ character select

func _page_character() -> void:
	var me: Dictionary = Profile.get_data()
	var index := clampi(int(me.character), 0, Veg.count())
	_head("Personaj", "Seçiminiz saxlanır və otaqdakı hər kəs sizi belə görür.")
	body.add_child(_preview(index, me.character_colors))
	var title: String = Loc.t("Klassik badımcan") if index == 0 else "%s  •  %s" % [Loc.t(Veg.pick(index - 1)[0]), Loc.t(Veg.pick(index - 1)[1])]
	body.add_child(T.label(title, 24, T.ACCENT, 900))
	if index == 0:
		var colors := HFlowContainer.new()
		colors.add_theme_constant_override("h_separation", 6)
		for hex in SKIN_COLORS:
			var b := T.button("●" if hex != "" else Loc.t("Standart"), _wear.bind(0, hex))
			if hex != "": b.add_theme_color_override("font_color", Color(hex).lightened(0.2))
			colors.add_child(b)
		body.add_child(colors)
		_actions([["Tərəvəzlərdən seç", _wear.bind(1, ""), true]])
	else:
		var p := Veg.pick(index - 1)
		var species: int = Veg.SPECIES.keys().find(p[0])
		var job: int = Veg.JOBS.keys().find(p[1])
		_sub("Tərəvəz")
		_actions([["<", func(): _wear(Veg.index_of(species - 1, job) + 1, "")], [">", func(): _wear(Veg.index_of(species + 1, job) + 1, "")]])
		_sub("Peşə")
		_actions([["<", func(): _wear(Veg.index_of(species, job - 1) + 1, "")], [">", func(): _wear(Veg.index_of(species, job + 1) + 1, "")]])
		_actions([["Klassik badımcan", _wear.bind(0, "")]])

func _wear(index: int, skin: String) -> void:
	var me: Dictionary = Profile.get_data()
	me.character = index
	me.character_colors = {"skin": skin} if skin != "" else {}
	Profile.save()
	main.net.change_look()
	show_page("character")

# a small window with the chosen character turning round
func _preview(index: int, colors: Dictionary) -> Control:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(0, 260)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	box.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 36.0
	camera.position = Vector3(0, 1.25, 4.6)
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.3
	view.add_child(sun)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.66, 0.8)
	var holder := WorldEnvironment.new()
	holder.environment = env
	view.add_child(holder)
	_spin = Node3D.new()
	view.add_child(_spin)
	var model: Node3D = main.character_model(index, colors)
	if model.has_node("MouthOpen"): model.get_node("MouthOpen").visible = false
	_spin.add_child(model)
	return box

# ------------------------------------------------------------------ game modes

func _page_modes() -> void:
	_head("Oyun rejimləri", "Tək oynayarkən də başlaya bilərsiniz. Otaqda rejimi otaq sahibi seçir.")
	var about := ["Şəhəri sərbəst gəzin.", "3 dəqiqə ərzində ən çox dolmanı toplayın.", "3 dəqiqə ərzində hədəfləri yıxıb xal qazanın: oyunçu 3, sakin 1."]
	for i in main.net.MODES.size():
		_sub(main.net.MODES[i])
		_note(about[i])
		_actions([["Oyunu başlat", func():
			main.net.set_mode(i)
			main.net.start_match()
			close(), i > 0]])

# ------------------------------------------------------------------ settings

func _page_settings() -> void:
	_head("Parametrlər")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for key in TABS:
		var b := T.button(Loc.t(TABS[key]), func():
			tab = key
			show_page("settings"), key == tab)
		b.custom_minimum_size.y = 36
		tabs.add_child(b)
	body.add_child(tabs)
	call("_tab_" + tab)

func _set_graphics(key: String, value) -> void:
	Settings.set_value(key, value)
	main.apply_settings()
	Settings.save()

func _tab_graphics() -> void:
	var names: Array = Settings.PRESETS
	_row("Hazır paket", _options(names, int(Settings.get_value("preset")), func(i):
		if i != Settings.CUSTOM:
			Settings.set_preset(i)
			main.apply_settings()
			Settings.save()
			show_page("settings")))
	if Settings.method() != "forward_plus":
		_note("Bu cihaz mobil renderer işlədir: bəzi effektlər əlçatan deyil və söndürülüb.")
	for section in SECTIONS:
		_sub(section)
		for key in SECTIONS[section]:
			var info: Array = LABELS[key]
			var control: Control
			var why: String = Settings.unsupported(key)
			var value = Settings.get_value(key)
			if info.size() == 1:
				control = _check(bool(value), func(v): _set_graphics(key, v))
				control.disabled = why != ""
			elif info[1][0] is String:
				control = _options(info[1], int(value), func(i): _set_graphics(key, i))
				control.disabled = why != ""
			else:
				var steps: Array = info[1]
				var best := 0
				for i in steps.size():
					if absf(steps[i] - value) < absf(steps[best] - value): best = i
				control = _options(steps, best, func(i): _set_graphics(key, steps[i]))
				control.disabled = why != ""
			_row(info[0], control)
			if why != "": _note(why)
	_sub("Performans")
	var limits := [0, 30, 45, 60, 90, 120, 144]
	_row("FPS limiti", _options(["Limitsiz", "30", "45", "60", "90", "120", "144"], maxi(limits.find(int(Settings.get_value("fps_limit"))), 0),
		func(i): _set_graphics("fps_limit", limits[i])))
	_row("VSync", _check(Settings.get_value("vsync"), func(v): _set_graphics("vsync", v)))
	_row("Dinamik ölçü", _check(Settings.get_value("dynamic_resolution"), func(v): _set_graphics("dynamic_resolution", v)))
	var goals := [30, 45, 60, 90, 120]
	_row("Hədəf FPS", _options(goals, maxi(goals.find(int(Settings.get_value("target_fps"))), 0), func(i): _set_graphics("target_fps", goals[i])))
	_row("Statistika göstər", _check(Settings.get_value("show_stats"), func(v): _set_graphics("show_stats", v)))
	_row("Kadr qrafiki", _check(Settings.get_value("show_frame_graph"), func(v): _set_graphics("show_frame_graph", v)))

func _tab_audio() -> void:
	for item in [["volume_master", "Ümumi səs"], ["volume_music", "Musiqi"], ["volume_effects", "Effektlər"],
			["volume_ambience", "Ətraf səsləri"], ["volume_voice", "Danışıq səsi"], ["volume_ui", "İnterfeys"]]:
		var key: String = item[0]
		_row(item[1], _slider(Settings.get_value(key), 0.0, 1.0, 0.05, func(v):
			Settings.set_value(key, v)
			Settings.apply_audio()))
	_row("Söhbətlərin sıxlığı", _slider(Settings.get_value("dialogue_density"), 0.0, 2.0, 0.25, func(v): Settings.set_value("dialogue_density", v)))

func _tab_subtitles() -> void:
	_note("Personajlar uydurma BADIMCAN dilində danışır; subtitrlər tərcümə edilmir. Söndürüldükdə səs davam edir, ekranda mətn görünmür.")
	_row("Subtitrlər", _check(Settings.get_value("subtitles"), func(v):
		Settings.set_value("subtitles", v)
		Settings.save()))
	_row("Ölçü", _options(["Kiçik", "Orta", "Böyük"], Settings.get_value("subtitle_size"), func(i): Settings.set_value("subtitle_size", i)))
	_row("Fon tündlüyü", _slider(Settings.get_value("subtitle_opacity"), 0.0, 1.0, 0.05, func(v): Settings.set_value("subtitle_opacity", v)))
	_row("Yeri", _options(["Aşağıda", "Bir az yuxarıda", "Yuxarıda"], Settings.get_value("subtitle_position"), func(i): Settings.set_value("subtitle_position", i)))

func _tab_game() -> void:
	var me: Dictionary = Profile.get_data()
	_row("Adınız", _edit(me.name, "Ad", func(t):
		var clean: String = main.net.clean_name(t)
		if clean != "":
			me.name = clean
			Profile.save(), false, 20))
	_row("Dil / Language", _options(["Azərbaycanca", "English"], 1 if Settings.get_value("language") == "en" else 0, func(i):
		Settings.set_value("language", "en" if i == 1 else "az")
		Settings.save()
		show_page("settings")))
	_row("Birinci şəxs kamerası", _check(Settings.get_value("first_person"), func(v):
		Settings.set_value("first_person", v)
		main.apply_settings()))

func _tab_controls() -> void:
	_row("Siçan həssaslığı", _slider(Settings.get_value("mouse_sensitivity"), 0.2, 3.0, 0.1, func(v): Settings.set_value("mouse_sensitivity", v)))
	_row("Toxunuş həssaslığı", _slider(Settings.get_value("touch_sensitivity"), 0.2, 3.0, 0.1, func(v): Settings.set_value("touch_sensitivity", v)))
	_row("Gamepad həssaslığı", _slider(Settings.get_value("gamepad_sensitivity"), 0.2, 3.0, 0.1, func(v): Settings.set_value("gamepad_sensitivity", v)))
	_row("Y oxunu çevir", _check(Settings.get_value("invert_y"), func(v): Settings.set_value("invert_y", v)))
	_sub("Toxunma düymələri")
	_row("Həmişə göstər", _check(Settings.get_value("touch_always"), func(v): Settings.set_value("touch_always", v)))
	_row("Düymə ölçüsü", _slider(Settings.get_value("button_scale"), 0.6, 1.6, 0.05, func(v):
		Settings.set_value("button_scale", v)
		main.apply_settings()))
	_row("Şəffaflıq", _slider(Settings.get_value("button_opacity"), 0.15, 1.0, 0.05, func(v):
		Settings.set_value("button_opacity", v)
		main.apply_settings()))
	_actions([["Düymələrin yerini dəyiş", func():
		close()
		main.touch.edit(true)], ["Standart yerləşmə", func():
		Settings.set_value("touch_layout", {})
		Settings.save()
		main.apply_settings()]])
	_sub("Klaviatura, siçan və gamepad")
	_note("Dəyişmək üçün xanaya toxunun, sonra yeni düyməni basın. Esc ləğv edir.")
	for action in Controls.ACTIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var l := T.label(Loc.t(Controls.ACTIONS[action][0]), 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b: Array = Controls.binding(action)
		var key := Button.new()
		key.text = Controls.key_name(action)
		key.custom_minimum_size = Vector2(150, 34)
		key.pressed.connect(_listen.bind(action, 0, key))
		row.add_child(key)
		var pad := Button.new()
		pad.text = "Pad: " + Controls.pad_name(b[2])
		pad.custom_minimum_size = Vector2(130, 34)
		pad.pressed.connect(_listen.bind(action, 2, pad))
		row.add_child(pad)
		body.add_child(row)
	_actions([["Standart düymələr", func():
		Controls.reset()
		show_page("settings")]])

func _tab_network() -> void:
	_note("Onlayn otaqlar kiçik bir relay serveri tələb edir (server/README.md). Server ünvanı wss:// ilə başlayır.")
	_row("Relay server ünvanı", _edit(Settings.get_value("relay_url"), "wss://…", func(t):
		Settings.set_value("relay_url", t.strip_edges())
		Settings.save(), false, 200))
	var relay = main.net.relay
	_row("Vəziyyət", T.label(Loc.t("Qoşulub") + " • %s • %d ms" % [relay.region, relay.ping_ms] if relay.connected else Loc.t("Qoşulmayıb"), 15, T.MUTED))
	_row("Tərtibatçı seçimləri", _check(Settings.get_value("advanced_network"), func(v):
		Settings.set_value("advanced_network", v)
		Settings.save()))

func _listen(action: String, slot: int, button: Button) -> void:
	_listening = [action, slot, button]
	button.text = Loc.t("Basın…")
	button.release_focus()

func _input(e: InputEvent) -> void:
	if _listening.is_empty():
		if e.is_action_pressed("menu") or (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_BACK):
			get_viewport().set_input_as_handled()
			back()
		return
	var action: String = _listening[0]
	var slot: int = _listening[1]
	var done := false
	if e is InputEventKey and e.pressed:
		done = true
		if e.physical_keycode != KEY_ESCAPE and slot == 0: Controls.rebind(action, 0, e.physical_keycode)
	elif e is InputEventMouseButton and e.pressed and slot == 0 and e.button_index > 1:
		done = true
		Controls.rebind(action, 1, e.button_index)
	elif e is InputEventJoypadButton and e.pressed and slot == 2:
		done = true
		Controls.rebind(action, 2, e.button_index)
	if done:
		get_viewport().set_input_as_handled()
		show_page("settings")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# on the first screen there is nothing to go back to: leave the game
		if main.games.kind == "" and not main.touch.editing and is_open and at_title and page == "home": _quit()
		else: back()

func _process(dt: float) -> void:
	if is_instance_valid(_spin): _spin.rotation.y += dt * 0.8
	if _quick > 0.0:
		_quick -= dt
		if _quick <= 0.0: _finish_quick()
	if not is_open: return
	var narrow: bool = root.size.x < 900
	side_panel.visible = not narrow or page == "home"
	body_panel.offset_left = 16 if narrow else 320
	_refresh -= dt
	if _refresh > 0.0: return
	_refresh = 3.0
	if page == "browser":
		if main.net.relay.configured(): main.net.relay.list_rooms()
		_fill_rooms()
	elif page == "friends": _ask_presence()
	elif page == "lobby" and main.net.in_session() and get_viewport().gui_get_focus_owner() == null:
		show_page("lobby")
