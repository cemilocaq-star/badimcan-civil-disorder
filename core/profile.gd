extends RefCounted
# Local player identity and progression, user://profile.json.
# "id" is a random per-install identifier, not a verified account. "secret" never leaves the device:
# servers receive sha256(secret + server id), so one server cannot replay your identity on another.
static var path := "user://profile.json"
static var data := {}
const SKIN_COLORS := ["", "7b2ff7", "d8341f", "2f9e3a", "ee7b16", "1c9ed6", "e63b7a", "f4dc2a"]

# only the colours the character page offers; anything else is the plain one
static func clean_colors(colors) -> Dictionary:
	var skin = colors.get("skin", "") if colors is Dictionary else ""
	return {"skin": skin} if skin is String and skin != "" and skin in SKIN_COLORS else {}

static func _random_hex(bytes: int) -> String:
	return Crypto.new().generate_random_bytes(bytes).hex_encode()

static func defaults() -> Dictionary:
	return {"id": _random_hex(8), "secret": _random_hex(16), "name": "Badımcan%03d" % (randi() % 1000),
		"money": 500, "weapons": ["pistol", "banana"], "skins": {}, "equipped": "", "character": 0,
		"character_colors": {}, "friends": [], "collectibles": [], "server_id": _random_hex(8)}

static func get_data() -> Dictionary:
	if data.is_empty():
		data = defaults()
		if FileAccess.file_exists(path):
			var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
			if saved is Dictionary:
				for key in data:
					if saved.has(key) and (typeof(saved[key]) == typeof(data[key]) or (saved[key] is float and data[key] is int)):
						data[key] = int(saved[key]) if data[key] is int else saved[key]
		# skins won before this update were stored separately
		var old := path.get_base_dir().path_join("inventory.json")
		if data.skins.is_empty() and FileAccess.file_exists(old):
			var inv = JSON.parse_string(FileAccess.get_file_as_string(old))
			if inv is Dictionary: data.skins = inv
		save()
	return data

static func save() -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(tmp, path)

static func token_for(server_id: String) -> String:
	return (get_data().secret + server_id).sha256_text()
