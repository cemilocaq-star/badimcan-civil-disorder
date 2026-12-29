# işə sal: godot --headless -s tests/test_weapons.gd
extends SceneTree
func _init() -> void:
	var data = load("res://weapons/data.gd")
	var model = load("res://weapons/model.gd")
	var bad := 0
	for w in data.WEAPONS:
		for s in data.SKINS:
			var n = model.build(w, s)
			if n.find_children("*", "MeshInstance3D", true, false).is_empty(): bad += 1
			n.free()
		if not ResourceLoader.exists("res://weapons/sfx/%s.wav" % w.id): bad += 1
	for path in ["res://main.gd", "res://net.gd", "res://player.gd", "res://weapons/system.gd"]:
		var script = load(path)
		if script == null or not script.can_instantiate(): bad += 1
	print("FAIL " if bad else "PASS ", bad)
	quit(bad)
