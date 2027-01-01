extends SceneTree
# Opens every screen in Azerbaijani and in English and lists the texts that did not change.
#   godot --headless -s tests/test_english.gd
const Settings = preload("res://core/settings.gd")
const Loc = preload("res://core/loc.gd")

# the same in both languages on purpose: names, units and technical words
const SAME := ["BADIMCAN", "CIVIL DISORDER", "English", "Azərbaycanca", "Dil / Language", "VSync", "FPS", "host", "—",
	"XXXXX", "wss://…", "Dolma", "≡", "Bilinear", "MSAA 2x", "MSAA 4x", "MSAA 4x + FXAA", "192.168.0.10", "LAN  •", "Neon", "Normal", "Ultra", "MSAA", "TAA", "SSAO", "SDFGI", "FXAA"]

var m: Node
var letters := RegEx.create_from_string("[A-Za-zƏəĞğİıÖöŞşÜüÇç]{2,}")

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	run()

func collect(node: Node, out: Dictionary, where: String) -> void:
	var texts := []
	if node is OptionButton:
		for i in node.item_count: texts.append(node.get_item_text(i))
	elif node is Label or node is Button: texts.append(node.text)
	elif node is LineEdit: texts.append(node.placeholder_text)
	for t in texts:
		for line in str(t).split("\n"):
			if letters.search(line): out[where + " | " + line] = true
	for child in node.get_children(): collect(child, out, where)

func screens() -> Dictionary:
	var out := {}
	var menu = m.menu
	m.economy.mine = {"money": 9999, "weapons": ["pistol", "banana", "rifle"], "skins": {"rifle": [1]}, "collectibles": []}
	for page in ["home", "play", "create", "join", "browser", "friends", "shop", "modes", "lobby"]:
		menu.open(page)
		await process_frame
		collect(menu.root, out, page)
	for look in [0, 1, 30, 100, 200]:
		load("res://core/profile.gd").get_data().character = look
		menu.open("character")
		await process_frame
		collect(menu.root, out, "character")
	load("res://core/profile.gd").get_data().character = 0
	for tab in menu.TABS:
		menu.tab = tab
		menu.open("settings")
		await process_frame
		collect(menu.root, out, "settings " + tab)
	menu.close()
	for kind in ["catch", "bowl"]:
		m.games.start(kind)
		await process_frame
		collect(m.games, out, "game " + kind)
		m.games.stop()
	m.rounds.start_match(1)
	for i in 3: await process_frame
	collect(m.rounds, out, "round")
	m.rounds.stop_match()
	m.hud.invite("bot", func(): pass)
	collect(m.hud.root, out, "hud")
	m.touch.edit(true)
	await process_frame
	collect(m.touch, out, "touch")
	m.touch.edit(false)
	for spot in get_nodes_in_group("interactable"):
		if "text" in spot: out["prompt | " + Loc.t(spot.text)] = true
	for key in m.touch.BUTTONS: out["touch button | " + Loc.t(m.touch.BUTTONS[key][0])] = true
	return out

func run() -> void:
	for i in 5: await process_frame
	Settings.set_value("language", "az")
	var az: Dictionary = await screens()
	Settings.set_value("language", "en")
	await create_timer(8.0).timeout    # old pop-up messages fade out first
	var en: Dictionary = await screens()
	var left := []
	for key in en:
		var text: String = key.get_slice(" | ", 1)
		if not az.has(key) or text.begins_with("Neon ") or SAME.any(func(s): return text == s or text.begins_with("LAN  •")): continue
		var me: Dictionary = load("res://core/profile.gd").get_data()
		if text.contains("bot") or text.contains(me.name) or text == me.id: continue
		if text.begins_with("Pad: ") or OS.find_keycode_from_string(text) != KEY_NONE: continue
		left.append(key)
	left.sort()
	for key in left: print("  same in English: ", key)
	print("ENGLISH RESULT: %d screens texts checked, %d not translated" % [en.size(), left.size()])
	Settings.set_value("language", "az")
	quit(0 if left.is_empty() else 1)
