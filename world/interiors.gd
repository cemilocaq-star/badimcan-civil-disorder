extends Node3D
# The buildings you can walk into (Layout.ENTERABLE): walls with a real doorway, a furnished
# ground floor, floors above, and the things inside that can be used.
# layout() is the single source of truth for where furniture stands, so the builder and the
# townsfolk who visit always agree. Local space: +Z is the front door side.
const L = preload("res://world/layout.gd")
const P = preload("res://world/palette.gd")
const A = preload("res://assets.gd")
const B = preload("res://world/buildings.gd")
const Spot = preload("res://world/spot.gd")
const D = preload("res://weapons/data.gd")
const M = preload("res://weapons/model.gd")
const Loc = preload("res://core/loc.gd")

const H := 4.4               # ground floor ceiling
const DOOR := 3.2            # doorway width
const DOOR_H := 3.1
const COLLECT_REACH := 1.6

# food and drink: price, and the name shown at the counter
const SNACKS := {"market": [5, "Sərin içki al"], "seafood": [25, "Balıq ye"], "teahouse": [10, "Çay iç"]}

# outside walls: facade style, colour, window spacing
const LOOK := {
	"weapon_shop": [B.BRICK, Color(0.55, 0.3, 0.25), 2.8], "supermarket": [B.PLASTER, Color(0.85, 0.86, 0.8), 3.0],
	"clothing": [B.PLASTER, Color(0.86, 0.68, 0.72), 2.6], "restaurant": [B.PLASTER, Color(0.55, 0.72, 0.78), 2.8],
	"teahouse": [B.STONE, Color(0.84, 0.72, 0.52), 2.6], "arcade": [B.NEON, Color(0.24, 0.18, 0.38), 3.0],
	"bowling": [B.NEON, Color(0.2, 0.24, 0.42), 3.2], "mall": [B.OFFICE, Color(0.72, 0.74, 0.78), 3.0],
	"police": [B.STONE, Color(0.55, 0.62, 0.74), 2.8], "garage": [B.INDUSTRIAL, Color(0.6, 0.56, 0.5), 3.2],
	"office": [B.GLASS, Color(0.4, 0.55, 0.68), 2.4], "hotel": [B.APARTMENT, Color(0.88, 0.8, 0.66), 3.0],
	"house": [B.PLASTER, Color(0.82, 0.62, 0.46), 2.8], "apartment": [B.APARTMENT, Color(0.72, 0.68, 0.62), 3.0],
	"ruin": [B.BRICK, Color(0.45, 0.36, 0.3), 2.8],
}
const FLOORS := {
	"weapon_shop": ["wood", Color(0.5, 0.36, 0.24)], "supermarket": ["tiles", Color(0.82, 0.83, 0.82)],
	"clothing": ["wood", Color(0.75, 0.56, 0.38)], "restaurant": ["wood", Color(0.62, 0.42, 0.26)],
	"teahouse": ["tiles", Color(0.72, 0.42, 0.3)], "arcade": ["cloth", Color(0.2, 0.14, 0.34)],
	"bowling": ["wood", Color(0.55, 0.4, 0.28)], "mall": ["tiles", Color(0.86, 0.82, 0.74)],
	"police": ["tiles", Color(0.5, 0.55, 0.62)], "garage": ["trim", Color(0.36, 0.36, 0.36)],
	"office": ["cloth", Color(0.3, 0.36, 0.44)], "hotel": ["cloth", Color(0.55, 0.16, 0.18)],
	"house": ["wood", Color(0.68, 0.5, 0.33)], "apartment": ["tiles", Color(0.6, 0.55, 0.48)],
	"ruin": ["trim", Color(0.4, 0.34, 0.28)],
}
const WALL_IN := {
	"arcade": Color(0.28, 0.2, 0.42), "bowling": Color(0.24, 0.28, 0.46), "restaurant": Color(0.78, 0.86, 0.88),
	"teahouse": Color(0.9, 0.78, 0.58), "clothing": Color(0.95, 0.86, 0.88), "police": Color(0.72, 0.78, 0.86),
	"garage": Color(0.6, 0.6, 0.58), "ruin": Color(0.5, 0.44, 0.38),
}

var city
var main
var _cell
var _builder := B.new()
var _e: Dictionary
var _xf := Transform3D()
var _yaw := 0.0
var _doors: Array = []       # [left, right, centre, side, open]
var _lights: Array = []
var _tvs: Array = []         # [material, on]
var _loot := {}              # id -> node
var _wait := 0.0
var _asked := {}             # collectible id -> time asked

# ------------------------------------------------------------------ the plan of each room

static func entry(id: String) -> Dictionary:
	for e in L.ENTERABLE:
		if e.id == id: return e
	return {}

static func transform_of(e: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, e.face * PI / 2.0), Vector3(e.x, 0, e.z))

# chairs on the far and near side of a table, both facing it; you get up backwards
static func _table_set(out: Dictionary, x: float, z: float) -> void:
	out.tables.append(Vector3(x, 0, z))
	for side in [-1.0, 1.0]:
		var at := Vector3(x, 0, z + side * 1.05)
		out.seats.append({"pos": at, "yaw": 0.0 if side < 0 else PI, "exit": at + Vector3(0, 0, side * 0.8)})

static func _sofa_set(out: Dictionary, x: float, z: float, yaw: float, places := 2) -> void:
	out.sofas.append([Vector3(x, 0, z), yaw, places])
	var right := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var fwd := Basis(Vector3.UP, yaw) * Vector3.BACK
	for i in places:
		var at := Vector3(x, 0, z) + right * ((i - (places - 1) * 0.5) * 1.05)
		out.seats.append({"pos": at, "yaw": yaw, "exit": at + fwd * 0.95})

# everything in local coordinates
static func layout(e: Dictionary) -> Dictionary:
	var w: float = e.w
	var d: float = e.d
	var hd := d / 2.0
	var hw := w / 2.0
	var out := {"seats": [], "tables": [], "sofas": [], "browse": [], "staff": [], "spots": []}
	var browse := func(x: float, z: float, yaw: float) -> void:
		out.browse.append({"pos": Vector3(x, 0, z), "yaw": yaw})
	var staff := func(x: float, z: float, yaw: float) -> void:
		out.staff.append({"pos": Vector3(x, 0, z), "yaw": yaw})
	var spot := func(kind: String, x: float, z: float) -> void:
		out.spots.append([kind, Vector3(x, 0, z)])
	match e.kind:
		"weapon_shop":
			staff.call(0.0, -3.7, 0.0)
			spot.call("shop", 0.0, -1.4)
			browse.call(-4.6, 0.6, -PI / 2)
			browse.call(4.6, 0.6, PI / 2)
			browse.call(2.4, -1.3, PI)
		"supermarket":
			staff.call(-5.0, 2.5, 0.0)
			spot.call("snack", -5.0, 4.7)
			for x in [-3.6, 3.6]:
				browse.call(x, -2.1, PI)
				browse.call(x * 1.6, 0.9, PI)
		"clothing":
			staff.call(4.6, 2.6, -PI / 2)
			spot.call("wardrobe", 0.0, -3.4)
			browse.call(-2.7, -0.4, -PI / 2)
			browse.call(2.7, -0.4, PI / 2)
		"restaurant":
			staff.call(0.0, -5.1, 0.0)
			spot.call("snack", 0.0, -3.1)
			for x in [-4.6, 4.6]:
				_table_set(out, x, -1.3)
				_table_set(out, x, 2.8)
		"teahouse":
			staff.call(0.0, -4.8, 0.0)
			spot.call("snack", 0.0, -2.9)
			for x in [-4.0, 4.0]:
				_table_set(out, x, -1.4)
				_table_set(out, x, 2.2)
		"arcade":
			staff.call(8.2, 4.4, -PI / 2)
			for i in 3:
				spot.call("catch", -5.0 + i * 5.0, -hd + 1.9)
			browse.call(-7.5, -hd + 1.9, PI)
			browse.call(7.5, -hd + 1.9, PI)
			_sofa_set(out, -hw + 0.9, 1.0, PI / 2, 3)
		"bowling":
			staff.call(9.0, 8.6, -PI / 2)
			spot.call("bowl", -8.0, 3.4)
			spot.call("bowl", -4.6, 3.4)
			browse.call(3.6, 2.6, PI / 2)
			browse.call(3.6, -6.0, PI / 2)
			_sofa_set(out, -6.5, 6.8, PI, 4)
		"mall":
			for x in [-22.0, 22.0]:
				staff.call(x, -6.4, 0.0)
				browse.call(x, -3.4, PI)
				staff.call(x * 0.6, 5.6, PI)
				browse.call(x * 0.6, 2.6, 0.0)
			for x in [-6.0, 6.0]:
				_sofa_set(out, x, -1.0, -signf(x) * PI / 2, 2)
				_sofa_set(out, x, -8.0, -signf(x) * PI / 2, 2)
			browse.call(0.0, -11.5, PI)
		"police":
			staff.call(0.0, -2.2, 0.0)
			browse.call(0.0, 0.6, PI)
			_sofa_set(out, -hw + 0.9, 1.6, PI / 2, 3)
		"garage":
			staff.call(4.5, -3.4, -PI / 2)
			browse.call(1.0, -2.2, -PI / 2)
		"office":
			for x in [-4.6, 4.6]:
				for z in [-3.2, 0.2]:
					var at := Vector3(x, 0, z + 1.0)
					out.tables.append(Vector3(x, 0, z))
					out.seats.append({"pos": at, "yaw": PI, "exit": at + Vector3(0, 0, 0.8)})
			staff.call(0.0, -4.4, 0.0)
		"hotel":
			staff.call(-5.6, -3.9, 0.0)
			browse.call(-5.6, -1.6, PI)
			_sofa_set(out, 5.6, -3.6, 0.0, 3)
			_sofa_set(out, hw - 0.9, 0.6, -PI / 2, 2)
		"house":
			_sofa_set(out, -2.8, 1.2, PI, 2)
			spot.call("tv", -2.8, -hd + 1.6)
		"apartment":
			_sofa_set(out, -3.6, 1.2, PI, 2)
			spot.call("tv", -3.6, -hd + 1.6)
		"ruin":
			browse.call(2.0, -1.0, PI)
	return out

# the same plan in world space, for the townsfolk
static func plan(id: String) -> Dictionary:
	var e := entry(id)
	var xf := transform_of(e)
	var yaw: float = e.face * PI / 2.0
	var out := layout(e)
	out.yaw = yaw
	out.door_out = xf * Vector3(0, 0, e.d / 2.0 + 1.4)
	out.door_in = xf * Vector3(0, 0, e.d / 2.0 - 1.3)
	for seat in out.seats:
		# the aisle down the middle of the room, level with this seat
		seat.row = xf * Vector3(0, 0, seat.exit.z)
		seat.pos = xf * seat.pos
		seat.exit = xf * seat.exit
		seat.yaw = seat.yaw + yaw
	for list in [out.browse, out.staff]:
		for item in list:
			item.row = xf * Vector3(0, 0, item.pos.z)
			item.pos = xf * item.pos
			item.yaw = item.yaw + yaw
	return out

# golden dolmas hidden around the rooms: id -> world position
static func collectibles() -> Dictionary:
	var at := {"market": Vector3(7.6, 0, -5.0), "bowling": Vector3(9.8, 0, -11.0), "mall": Vector3(-27.0, 0, -12.5),
		"police": Vector3(2.2, 0, -5.0), "garage": Vector3(-7.4, 0, -5.0), "office": Vector3(6.8, 0, -4.8),
		"hotel": Vector3(8.6, 0, -5.0), "house": Vector3(4.4, 0, -3.6), "flat": Vector3(5.4, 0, -4.0),
		"ruin": Vector3(-4.6, 0, -2.8), "teahouse": Vector3(-5.8, 0, -4.4), "arcade": Vector3(9.6, 0, -6.6)}
	var out := {}
	for id in at:
		out["d_" + id] = transform_of(entry(id)) * at[id]
	return out

# ------------------------------------------------------------------ building

func _ready() -> void:
	name = "Interiors"
	add_to_group("replicated")
	_builder.rng.seed = L.SEED + 9
	for e in L.ENTERABLE:
		_build(e)
	_make_loot()

func _build(e: Dictionary) -> void:
	_e = e
	_xf = transform_of(e)
	_yaw = e.face * PI / 2.0
	_cell = city.cell_at(e.x, e.z)
	_builder.cell = _cell
	_shell(e)
	var plan_ := layout(e)
	call("_" + e.kind, e, plan_)
	_furnish(plan_)
	_spots(e, plan_)
	_light(e)

func _at(local: Vector3) -> Vector3:
	return _xf * local

# a box in room coordinates; detail boxes stop drawing at a distance
func _box(mat: String, center: Vector3, size: Vector3, color: Color, solid := false, detail := true) -> void:
	var mesher = _cell.near if detail else _cell.main
	mesher.box(P.get_mat(mat), _at(center), size, color, _yaw, true)
	if solid: _builder.solid(_at(center), size, _yaw)

func _solid(center: Vector3, size: Vector3) -> void:
	_builder.solid(_at(center), size, _yaw)

func _cyl(mat: String, base: Vector3, r: float, height: float, color: Color, top := -1.0, seg := 10) -> void:
	_cell.near.cylinder(P.get_mat(mat), _at(base), r, height, color, seg, top)

func _label(text: String, at: Vector3, yaw: float, size: float, color: Color, board := true) -> void:
	_builder.sign_board(text, _at(at), _yaw + yaw, size, color, board)

func _shell(e: Dictionary) -> void:
	var w: float = e.w
	var d: float = e.d
	var hw := w / 2.0
	var hd := d / 2.0
	var kind: String = e.kind
	var look: Array = LOOK[kind]
	var inner: Color = WALL_IN.get(kind, Color(0.86, 0.83, 0.76))
	var floor_: Array = FLOORS[kind]
	_box(floor_[0], Vector3(0, -0.02, 0), Vector3(w - 0.1, 0.1, d - 0.1), floor_[1], false, false)
	_box("trim", Vector3(0, 0.0, hd + 0.5), Vector3(DOOR + 0.8, 0.08, 1.0), Color(0.6, 0.58, 0.55))
	var broken: bool = kind == "ruin"
	# side and back walls
	for wall in [[Vector3(-hw + 0.23, 0, 0), Vector3(0.34, H, d - 0.12)], [Vector3(hw - 0.23, 0, 0), Vector3(0.34, H, d - 0.12)], [Vector3(0, 0, -hd + 0.23), Vector3(w - 0.12, H, 0.34)]]:
		var size: Vector3 = wall[1]
		_box("trim", wall[0] + Vector3(0, size.y / 2, 0), size, inner, true, false)
	var poly := B.rect(e.x, e.z, w, d)
	var front_edge: int = 0 if e.face == 0 else 2
	_builder.walls(poly, 0.0, H + 0.2, look[0], look[1], look[2], B.FLOOR, 0.0, front_edge)
	# the front: glass between posts, a doorway in the middle
	var seg := hw - DOOR / 2.0
	var frame: Color = (look[1] as Color).darkened(0.4)
	for side in [-1.0, 1.0]:
		var cx: float = side * (DOOR / 2.0 + seg / 2.0)
		if broken:
			_box("trim", Vector3(cx, 0.9, hd - 0.2), Vector3(seg, 1.8, 0.34), inner.darkened(0.15), true, false)
			_box("trim", Vector3(side * (hw - 0.8), 2.6, hd - 0.2), Vector3(1.6, 1.6, 0.34), inner.darkened(0.2), true, false)
			continue
		_box("trim", Vector3(cx, 0.35, hd - 0.2), Vector3(seg, 0.7, 0.34), frame, false, false)
		_box("glass", Vector3(cx, 1.95, hd - 0.2), Vector3(seg, 2.5, 0.04), Color.WHITE, false, false)
		_solid(Vector3(cx, H / 2, hd - 0.2), Vector3(seg, H, 0.3))
		var posts := maxi(1, int(seg / 2.4))
		for i in posts + 1:
			var x: float = side * (DOOR / 2.0 + i * seg / posts)
			_box("metal", Vector3(x - side * 0.06, 1.6, hd - 0.14), Vector3(0.12, 3.2, 0.16), frame, false, false)
		_box("trim", Vector3(cx, (3.2 + H + 0.2) / 2, hd - 0.2), Vector3(seg, H + 0.2 - 3.2, 0.34), look[1], false, false)
	if not broken:
		_box("trim", Vector3(0, (DOOR_H + H + 0.2) / 2, hd - 0.2), Vector3(DOOR + 0.02, H + 0.2 - DOOR_H, 0.34), look[1], true, false)
		for side in [-1.0, 1.0]:
			_box("metal", Vector3(side * (DOOR / 2.0), DOOR_H / 2, hd - 0.1), Vector3(0.14, DOOR_H, 0.2), frame, false, false)
		_door(e, frame)
	# ceiling and whatever stands on top of it
	if broken:
		for i in 4:
			_box("wood", Vector3(-hw + 2.0 + i * 3.4, H, 0), Vector3(0.3, 0.25, d), Color(0.35, 0.25, 0.18), false, false)
		for i in 6:
			_box("trim", Vector3(_builder.rng.randf_range(-hw, hw), H + 0.6, -hd + 0.25), Vector3(1.4, 1.2 + (i % 3) * 0.5, 0.34), inner.darkened(0.2), false, false)
	else:
		_box("trim", Vector3(0, H + 0.1, 0), Vector3(w - 0.14, 0.2, d - 0.14), Color(0.92, 0.91, 0.88), true, false)
		var top: float = H + 0.2
		var floors: int = int(e.floors) - 1
		if floors > 0:
			top += floors * B.FLOOR
			_builder.walls(poly, H + 0.2, top, look[0], look[1], look[2], B.FLOOR, H + 0.2)
			_solid(Vector3(0, (H + 0.2 + top) / 2, 0), Vector3(w, top - H - 0.2, d))
		_builder.cap(poly, top + 0.01, P.get_mat("roof"), Color(0.42, 0.42, 0.44))
		_builder.parapet(poly, top, 0.6, (look[1] as Color).darkened(0.2))
		_builder.roof_clutter(e.x, e.z, w, d, top, 3)
	var front := _at(Vector3(0, 0, hd))
	_builder.sign_board(e.name, front + _xf.basis * Vector3(0, H + 0.55, 0.3), _yaw, 0.6, Color(1.0, 0.86, 0.45))
	if not broken and kind in ["supermarket", "clothing", "restaurant", "teahouse", "weapon_shop"]:
		_builder.awning(front + _xf.basis * Vector3(0, H - 0.6 if int(e.floors) <= 1 else H - 0.3, 0.05), _yaw, w * 0.86,
			{"supermarket": Color(0.1, 0.35, 0.3), "clothing": Color(0.6, 0.2, 0.45), "restaurant": Color(0.14, 0.3, 0.55),
			"teahouse": Color(0.62, 0.12, 0.14), "weapon_shop": Color(0.2, 0.2, 0.2)}[kind])

# two sliding panes that open when somebody comes near
func _door(e: Dictionary, frame: Color) -> void:
	var panes := []
	for side in [-1.0, 1.0]:
		var pane := Node3D.new()
		var glass := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(DOOR / 2.0, DOOR_H - 0.1, 0.04)
		mesh.material = P.get_mat("glass")
		glass.mesh = mesh
		pane.add_child(glass)
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, 0.8, 0.08)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = frame.lightened(0.5)
		mat.metallic = 0.7
		mat.roughness = 0.35
		box.material = mat
		bar.mesh = box
		bar.position.x = -side * (DOOR / 4.0 - 0.12)
		pane.add_child(bar)
		pane.position = _at(Vector3(side * DOOR / 4.0, DOOR_H / 2 - 0.05, e.d / 2.0 - 0.28))
		pane.rotation.y = _yaw
		glass.visibility_range_end = 150.0
		bar.visibility_range_end = 70.0
		add_child(pane)
		panes.append(pane)
	_doors.append([panes[0], panes[1], _at(Vector3(0, 1.0, e.d / 2.0)), _xf.basis.x, 0.0])

func _light(e: Dictionary) -> void:
	var at: Array = [Vector3.ZERO]
	if e.kind == "mall": at = [Vector3(-18, 0, 0), Vector3(-6, 0, 0), Vector3(6, 0, 0), Vector3(18, 0, 0)]
	elif e.kind == "bowling": at = [Vector3(0, 0, -6), Vector3(0, 0, 6)]
	var tint: Color = {"arcade": Color(0.75, 0.55, 1.0), "bowling": Color(0.65, 0.75, 1.0), "ruin": Color(0.6, 0.7, 0.9)}.get(e.kind, Color(1.0, 0.9, 0.74))
	for local in at:
		var light := OmniLight3D.new()
		light.light_color = tint
		light.light_energy = 0.35 if e.kind == "ruin" else 1.1
		light.omni_range = minf(maxf(e.w, e.d) * 0.75, 15.0)
		light.omni_attenuation = 0.9
		light.position = _at(local + Vector3(0, H - 0.6, 0))
		light.visible = false
		add_child(light)
		_lights.append(light)
		if e.kind != "ruin":
			_box("glow", local + Vector3(0, H - 0.03, 0), Vector3(2.4, 0.05, 0.7), tint.lightened(0.4))

# ------------------------------------------------------------------ shared furniture

func _chair(at: Vector3, yaw: float, color: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	_cell.near.box(P.get_mat("wood"), _at(at + Vector3(0, 0.5, 0)), Vector3(0.6, 0.08, 0.6), color, _yaw + yaw, true)
	_cell.near.box(P.get_mat("wood"), _at(at + Vector3(0, 0.98, 0) + b * Vector3(0, 0, -0.27)), Vector3(0.6, 0.9, 0.07), color.darkened(0.1), _yaw + yaw, true)
	for x in [-0.25, 0.25]:
		for z in [-0.25, 0.25]:
			_box("metal", at + b * Vector3(x, 0.24, z), Vector3(0.06, 0.48, 0.06), Color(0.2, 0.18, 0.16))

func _table(at: Vector3, size: Vector2, color: Color) -> void:
	_box("wood", at + Vector3(0, 0.92, 0), Vector3(size.x, 0.08, size.y), color)
	_cyl("metal", at, 0.09, 0.92, Color(0.22, 0.2, 0.18))
	_solid(at + Vector3(0, 0.48, 0), Vector3(size.x * 0.8, 0.96, size.y * 0.7))

func _counter(at: Vector3, width: float, color: Color) -> void:
	_box("wood", at + Vector3(0, 0.55, 0), Vector3(width, 1.1, 0.85), color)
	_box("gloss", at + Vector3(0, 1.14, 0), Vector3(width + 0.2, 0.08, 1.05), Color(0.14, 0.13, 0.15))
	_solid(at + Vector3(0, 0.6, 0), Vector3(width, 1.2, 0.9))

# open shelving full of goods; runs along X
func _shelf(at: Vector3, width: float, palette: Array) -> void:
	for x in [-width / 2, width / 2]:
		_box("metal", at + Vector3(x, 1.0, 0), Vector3(0.08, 2.0, 0.7), Color(0.35, 0.36, 0.4))
	for level in 3:
		var y := 0.25 + level * 0.65
		_box("metal", at + Vector3(0, y, 0), Vector3(width, 0.06, 0.7), Color(0.55, 0.56, 0.6))
		var x := -width / 2 + 0.3
		while x < width / 2 - 0.2:
			var h: float = _builder.rng.randf_range(0.22, 0.48)
			_box("gloss", at + Vector3(x, y + h / 2 + 0.03, _builder.rng.randf_range(-0.12, 0.12)), Vector3(0.26, h, 0.3), _builder.pick(palette))
			x += 0.38
	_solid(at + Vector3(0, 1.0, 0), Vector3(width, 2.0, 0.75))

func _plant(at: Vector3) -> void:
	_cyl("trim", at, 0.28, 0.45, Color(0.65, 0.35, 0.22), 0.34)
	_cell.near.dome(P.get_mat("cloth"), _at(at + Vector3(0, 0.5, 0)), 0.45, 0.75, Color(0.2, 0.46, 0.18), 10, 4, -0.4)

func _furnish(plan_: Dictionary) -> void:
	var seat_color: Color = {"restaurant": Color(0.2, 0.35, 0.55), "teahouse": Color(0.55, 0.2, 0.14), "office": Color(0.18, 0.18, 0.2)}.get(_e.kind, Color(0.5, 0.35, 0.22))
	for table in plan_.tables:
		if _e.kind == "office":
			_box("wood", table + Vector3(0, 0.92, 0), Vector3(2.2, 0.08, 1.0), Color(0.75, 0.6, 0.42))
			_box("metal", table + Vector3(-1.0, 0.46, 0), Vector3(0.1, 0.92, 0.9), Color(0.3, 0.3, 0.33))
			_box("metal", table + Vector3(1.0, 0.46, 0), Vector3(0.1, 0.92, 0.9), Color(0.3, 0.3, 0.33))
			_box("gloss", table + Vector3(0, 1.38, -0.2), Vector3(0.95, 0.6, 0.06), Color(0.05, 0.05, 0.07))
			_box("glow", table + Vector3(0, 1.38, -0.16), Vector3(0.85, 0.5, 0.01), Color(0.25, 0.55, 0.75))
			_box("gloss", table + Vector3(0, 0.98, 0.15), Vector3(0.7, 0.04, 0.24), Color(0.12, 0.12, 0.14))
			_solid(table + Vector3(0, 0.48, 0), Vector3(2.2, 0.96, 1.0))
		else:
			_table(table, Vector2(1.7, 1.2), Color(0.72, 0.52, 0.32))
			_cyl("gloss", table + Vector3(0.3, 0.96, 0.1), 0.1, 0.22, Color(0.9, 0.9, 0.86))
			_cyl("gloss", table + Vector3(-0.3, 0.96, -0.1), 0.2, 0.05, Color(0.95, 0.95, 0.92))
	if _e.kind in ["restaurant", "teahouse", "office"]:
		for seat in plan_.seats:
			_chair(seat.pos, seat.yaw, seat_color)
	for sofa in plan_.sofas:
		var at: Vector3 = sofa[0]
		var yaw: float = sofa[1]
		var width: float = sofa[2] * 1.05 + 0.2
		var b := Basis(Vector3.UP, yaw)
		var color: Color = {"police": Color(0.3, 0.22, 0.15), "hotel": Color(0.6, 0.42, 0.16), "arcade": Color(0.55, 0.15, 0.5)}.get(_e.kind, Color(0.22, 0.34, 0.5))
		_cell.near.box(P.get_mat("cloth"), _at(at + Vector3(0, 0.3, 0)), Vector3(width, 0.5, 0.85), color, _yaw + yaw, true)
		_cell.near.box(P.get_mat("cloth"), _at(at + Vector3(0, 0.95, 0) + b * Vector3(0, 0, -0.45)), Vector3(width, 0.95, 0.25), color.darkened(0.12), _yaw + yaw, true)
		for x in [-width / 2, width / 2]:
			_cell.near.box(P.get_mat("cloth"), _at(at + Vector3(0, 0.55, 0) + b * Vector3(x, 0, -0.05)), Vector3(0.22, 0.55, 0.95), color.darkened(0.2), _yaw + yaw, true)

# ------------------------------------------------------------------ one function per kind

func _weapon_shop(e: Dictionary, _p: Dictionary) -> void:
	var hd: float = e.d / 2.0
	_counter(Vector3(0, 0, -2.6), 8.0, Color(0.34, 0.2, 0.12))
	# every weapon on the back wall, the ones for sale
	for i in D.WEAPONS.size():
		var at := Vector3(-4.5 + (i % 5) * 2.25, 2.0 + (i / 5) * 0.95, -hd + 0.55)
		_box("wood", at + Vector3(0, -0.05, -0.12), Vector3(1.8, 0.7, 0.05), Color(0.22, 0.14, 0.09))
		var model: Node3D = M.build(D.WEAPONS[i], D.SKINS[0])
		model.position = _at(at)
		model.rotation.y = _yaw + PI / 2
		add_child(model)
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			part.visibility_range_end = 40.0
	for side in [-1.0, 1.0]:
		for k in 3:
			_shelf_side(Vector3(side * (e.w / 2.0 - 0.75), 0, -2.0 + k * 2.2), side)
	_label("SİLAH DÜKANI", Vector3(0, 4.0, -hd + 0.45), 0.0, 0.42, Color(1.0, 0.45, 0.3))

# crates and boxes of ammunition along a side wall
func _shelf_side(at: Vector3, side: float) -> void:
	for level in 3:
		var y := 0.4 + level * 0.7
		_box("metal", at + Vector3(0, y, 0), Vector3(0.6, 0.06, 1.9), Color(0.3, 0.3, 0.32))
		for k in 3:
			_box("wood", at + Vector3(0, y + 0.22, -0.6 + k * 0.6), Vector3(0.45, 0.36, 0.45), _builder.pick([Color(0.45, 0.36, 0.2), Color(0.25, 0.34, 0.2), Color(0.5, 0.16, 0.12)]))
	_box("metal", at + Vector3(side * 0.28, 1.1, 0), Vector3(0.06, 2.2, 1.9), Color(0.2, 0.2, 0.22))
	_solid(at + Vector3(0, 1.1, 0), Vector3(0.65, 2.2, 1.9))

func _supermarket(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	var goods := [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.15), Color(0.2, 0.55, 0.3), Color(0.2, 0.35, 0.75), Color(0.9, 0.9, 0.85), Color(0.6, 0.25, 0.6)]
	var run := hw - 2.6
	for side in [-1.0, 1.0]:
		for z in [-3.4, -0.4]:
			_shelf(Vector3(side * (1.9 + run / 2), 0, z), run, goods)
		# drinks fridges along the back
		for i in 3:
			var at := Vector3(side * (1.6 + i * 2.1), 0, -hd + 0.75)
			_box("metal", at + Vector3(0, 1.3, -0.1), Vector3(1.9, 2.6, 0.6), Color(0.85, 0.87, 0.9))
			_box("glow", at + Vector3(0, 1.45, 0.22), Vector3(1.6, 1.9, 0.02), Color(0.55, 0.75, 0.85))
			for k in 4:
				for level in 3:
					_cyl("gloss", at + Vector3(-0.6 + k * 0.4, 0.62 + level * 0.62, 0.32), 0.1, 0.34, _builder.pick(goods))
			_solid(at + Vector3(0, 1.3, 0), Vector3(1.9, 2.6, 0.8))
	_counter(Vector3(-5.0, 0, 3.6), 2.6, Color(0.1, 0.42, 0.34))
	_box("gloss", Vector3(-5.8, 1.35, 3.6), Vector3(0.45, 0.35, 0.4), Color(0.1, 0.1, 0.12))
	_box("gloss", Vector3(-4.4, 1.22, 3.6), Vector3(0.8, 0.08, 0.5), Color(0.25, 0.25, 0.28))
	for k in 3:
		_box("metal", Vector3(5.0 + k * 0.45, 0.7, hd - 1.3), Vector3(0.4, 0.7, 0.75), Color(0.6, 0.62, 0.66))
	_label("KASSA", Vector3(-5.0, 3.3, 3.3), 0.0, 0.36, Color(0.7, 1.0, 0.8))

func _clothing(e: Dictionary, _p: Dictionary) -> void:
	var hd: float = e.d / 2.0
	var cloth := [Color(0.85, 0.25, 0.3), Color(0.2, 0.45, 0.8), Color(0.95, 0.8, 0.25), Color(0.3, 0.6, 0.35), Color(0.9, 0.9, 0.9), Color(0.5, 0.25, 0.6), Color(0.1, 0.1, 0.12)]
	for side in [-1.0, 1.0]:
		var x: float = side * 4.2
		for end in [-2.4, 1.6]:
			_box("metal", Vector3(x, 0.95, end), Vector3(0.08, 1.9, 0.08), Color(0.7, 0.7, 0.74))
		_box("metal", Vector3(x, 1.9, -0.4), Vector3(0.07, 0.07, 4.1), Color(0.7, 0.7, 0.74))
		for i in 11:
			_box("cloth", Vector3(x, 1.25, -2.2 + i * 0.36), Vector3(0.75, 1.15, 0.12), cloth[(i + int(side)) % cloth.size()])
		_solid(Vector3(x, 1.0, -0.4), Vector3(0.8, 2.0, 4.1))
	# mirrors and the fitting corner
	for x in [-1.6, 0.0, 1.6]:
		_box("metal", Vector3(x, 1.6, -hd + 0.46), Vector3(1.3, 2.7, 0.06), Color(0.82, 0.68, 0.35))
		_box("gloss", Vector3(x, 1.6, -hd + 0.5), Vector3(1.15, 2.55, 0.02), Color(0.62, 0.72, 0.8))
	_cyl("cloth", Vector3(0, 0, -3.4), 1.0, 0.06, Color(0.6, 0.2, 0.4), -1.0, 20)
	_counter(Vector3(4.9, 0, 2.6), 1.2, Color(0.7, 0.4, 0.5))
	_label("GEYİN VƏ DƏYİŞ", Vector3(0, 3.5, -hd + 0.45), 0.0, 0.34, Color(1.0, 0.75, 0.85))

func _restaurant(e: Dictionary, _p: Dictionary) -> void:
	var hd: float = e.d / 2.0
	_counter(Vector3(0, 0, -4.1), 6.0, Color(0.16, 0.3, 0.42))
	# kitchen behind the counter
	for i in 5:
		_box("metal", Vector3(-4.0 + i * 2.0, 0.55, -hd + 0.75), Vector3(1.8, 1.1, 0.7), Color(0.72, 0.74, 0.78))
		_cyl("metal", Vector3(-4.0 + i * 2.0, 1.1, -hd + 0.75), 0.3, 0.32, Color(0.25, 0.26, 0.28))
	_box("metal", Vector3(0, 3.1, -hd + 0.75), Vector3(9.0, 0.5, 0.8), Color(0.55, 0.57, 0.6))
	# aquarium
	_box("trim", Vector3(-7.0, 0.5, -3.4), Vector3(0.8, 1.0, 2.4), Color(0.2, 0.22, 0.28), true)
	_box("glow", Vector3(-7.0, 1.55, -3.4), Vector3(0.7, 1.1, 2.3), Color(0.12, 0.45, 0.6))
	for i in 5:
		_box("gloss", Vector3(-6.62, 1.2 + (i % 3) * 0.3, -4.3 + i * 0.42), Vector3(0.03, 0.14, 0.3), Color(1.0, 0.55, 0.15))
	_plant(Vector3(6.9, 0, -4.6))
	_plant(Vector3(6.9, 0, 4.6))
	_label("BU GÜN: BALIQ DOLMASI", Vector3(0, 3.6, -hd + 0.45), 0.0, 0.3, Color(0.9, 1.0, 1.0))

func _teahouse(e: Dictionary, _p: Dictionary) -> void:
	var hd: float = e.d / 2.0
	_counter(Vector3(0, 0, -3.9), 4.4, Color(0.42, 0.2, 0.12))
	# samovar
	_cyl("metal", Vector3(-1.2, 1.18, -3.9), 0.16, 0.12, Color(0.85, 0.65, 0.25))
	_cyl("metal", Vector3(-1.2, 1.3, -3.9), 0.34, 0.6, Color(0.95, 0.74, 0.3), 0.26, 16)
	_cyl("metal", Vector3(-1.2, 1.9, -3.9), 0.12, 0.28, Color(0.95, 0.74, 0.3))
	for i in 6:
		_cyl("glass", Vector3(0.1 + i * 0.26, 1.18, -3.8), 0.07, 0.2, Color.WHITE, 0.09)
		_cyl("gloss", Vector3(0.1 + i * 0.26, 1.18, -3.8), 0.055, 0.14, Color(0.6, 0.2, 0.05))
	# carpets on the walls and floor
	for x in [-4.0, 4.0]:
		_box("cloth", Vector3(x, 2.5, -hd + 0.45), Vector3(2.6, 1.8, 0.04), Color(0.55, 0.1, 0.12))
		_box("cloth", Vector3(x, 2.5, -hd + 0.48), Vector3(2.1, 1.3, 0.02), Color(0.85, 0.65, 0.3))
		_box("cloth", Vector3(x, 2.5, -hd + 0.5), Vector3(1.4, 0.8, 0.02), Color(0.14, 0.2, 0.4))
	_box("cloth", Vector3(0, 0.05, 0.6), Vector3(2.4, 0.02, 7.0), Color(0.6, 0.12, 0.14))

func _arcade(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	var colors := [Color(0.9, 0.2, 0.55), Color(0.15, 0.75, 0.85), Color(0.95, 0.75, 0.15), Color(0.35, 0.8, 0.3), Color(0.55, 0.3, 0.95)]
	for i in 5:
		var at := Vector3(-7.5 if i == 0 else (7.5 if i == 4 else -5.0 + (i - 1) * 5.0), 0, -hd + 0.85)
		_box("gloss", at + Vector3(0, 1.2, -0.1), Vector3(1.5, 2.4, 0.8), colors[i].darkened(0.35))
		_box("glow", at + Vector3(0, 1.7, 0.32), Vector3(1.15, 0.8, 0.02), colors[i])
		_box("glow", at + Vector3(0, 2.5, 0.2), Vector3(1.4, 0.3, 0.3), colors[(i + 2) % 5])
		_box("gloss", at + Vector3(0, 1.05, 0.5), Vector3(1.4, 0.1, 0.45), Color(0.08, 0.08, 0.1))
		_cyl("gloss", at + Vector3(-0.35, 1.1, 0.5), 0.05, 0.22, Color(0.9, 0.1, 0.1))
		for k in 3:
			_cyl("gloss", at + Vector3(0.1 + k * 0.2, 1.1, 0.52), 0.07, 0.06, colors[k])
		_solid(at + Vector3(0, 1.2, 0), Vector3(1.5, 2.4, 1.0))
	# claw machines
	for z in [-2.0, 1.6]:
		var at := Vector3(hw - 1.4, 0, z)
		_box("gloss", at + Vector3(0, 0.55, 0), Vector3(1.4, 1.1, 1.4), Color(0.8, 0.15, 0.4))
		_box("glass", at + Vector3(0, 1.85, 0), Vector3(1.35, 1.5, 1.35), Color.WHITE)
		_box("gloss", at + Vector3(0, 2.75, 0), Vector3(1.4, 0.35, 1.4), Color(0.8, 0.15, 0.4))
		for k in 7:
			_cell.near.dome(P.get_mat("cloth"), _at(at + Vector3(-0.4 + (k % 3) * 0.4, 1.25, -0.4 + (k / 3) * 0.4)), 0.19, 0.24, colors[k % 5], 8, 3, -1.0)
		_solid(at + Vector3(0, 1.45, 0), Vector3(1.4, 2.9, 1.4))
	_counter(Vector3(8.6, 0, 4.4), 1.4, Color(0.3, 0.14, 0.45))
	_label("YÜKSƏK XAL!", Vector3(0, 3.6, -hd + 0.45), 0.0, 0.46, Color(0.4, 1.0, 0.9))

func _bowling(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	for i in 3:
		var x := -8.0 + i * 3.4
		_box("wood", Vector3(x, 0.05, -4.8), Vector3(2.2, 0.04, 15.0), Color(0.85, 0.65, 0.4))
		for side in [-1.0, 1.0]:
			_box("gloss", Vector3(x + side * 1.3, 0.07, -4.8), Vector3(0.35, 0.05, 15.0), Color(0.08, 0.08, 0.1))
		var pin := 0
		for row in 4:
			for k in row + 1:
				var at := Vector3(x - row * 0.22 + k * 0.44, 0.07, -10.6 - row * 0.4)
				_cyl("gloss", at, 0.11, 0.34, Color(0.96, 0.96, 0.94), 0.06)
				_cyl("gloss", at + Vector3(0, 0.34, 0), 0.065, 0.12, Color(0.82, 0.14, 0.14), 0.04)
				pin += 1
		_box("glow", Vector3(x, 2.6, -hd + 0.5), Vector3(2.2, 0.9, 0.04), Color(0.2, 0.3, 0.75))
		_cell.near.dome(P.get_mat("gloss"), _at(Vector3(x + 0.55, 0.95, 4.2)), 0.22, 0.22, Color(0.1, 0.15, 0.5), 12, 6, -PI / 2)
		_box("metal", Vector3(x + 0.55, 0.4, 4.2), Vector3(0.5, 0.8, 0.6), Color(0.45, 0.46, 0.5), true)
	# billiard tables
	for z in [-6.0, 2.6]:
		var at := Vector3(6.2, 0, z)
		_box("wood", at + Vector3(0, 0.82, 0), Vector3(2.4, 0.3, 4.2), Color(0.3, 0.17, 0.09))
		_box("cloth", at + Vector3(0, 0.99, 0), Vector3(2.0, 0.05, 3.8), Color(0.05, 0.45, 0.22))
		for x in [-1.0, 1.0]:
			for end in [-1.8, 1.8]:
				_box("wood", at + Vector3(x, 0.34, end), Vector3(0.22, 0.68, 0.22), Color(0.25, 0.14, 0.08))
		for k in 9:
			_cell.near.dome(P.get_mat("gloss"), _at(at + Vector3(-0.5 + (k % 3) * 0.45, 1.09, -0.9 + (k / 3) * 0.6)), 0.08, 0.08, Color.from_hsv(k / 9.0, 0.85, 0.9), 8, 4, -PI / 2)
		_solid(at + Vector3(0, 0.52, 0), Vector3(2.4, 1.04, 4.2))
	_counter(Vector3(9.6, 0, 8.6), 2.6, Color(0.16, 0.22, 0.5))
	_label("BOULİNQ", Vector3(-4.6, 3.6, -hd + 0.45), 0.0, 0.55, Color(1.0, 0.8, 0.35))

func _mall(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	for x in [-20.0, -10.0, 10.0, 20.0]:
		for z in [-9.0, 7.0]:
			_cyl("trim", Vector3(x, 0, z), 0.45, H, Color(0.9, 0.88, 0.84), -1.0, 16)
			_cyl("metal", Vector3(x, 0, z), 0.55, 0.3, Color(0.8, 0.65, 0.3), -1.0, 16)
			_solid(Vector3(x, H / 2, z), Vector3(0.9, H, 0.9))
	var stalls := [["ŞİRNİYYAT", Color(0.85, 0.3, 0.45)], ["KİTAB", Color(0.2, 0.4, 0.7)], ["TELEFON", Color(0.2, 0.55, 0.4)], ["OYUNCAQ", Color(0.9, 0.55, 0.1)]]
	var i := 0
	for p in [Vector3(-22, 0, -5.0), Vector3(22, 0, -5.0), Vector3(-13.2, 0, 4.2), Vector3(13.2, 0, 4.2)]:
		var back: float = -1.0 if p.z < 0 else 1.0
		var color: Color = stalls[i][1]
		_counter(p, 3.6, color)
		_shelf(p + Vector3(0, 0, back * 2.6), 3.6, [color, color.lightened(0.35), Color(0.95, 0.92, 0.85), color.darkened(0.3)])
		for k in 7:
			_box("gloss", p + Vector3(-1.4 + k * 0.45, 1.32, 0), Vector3(0.3, 0.26, 0.35), color.lightened((k % 3) * 0.22))
		_box("cloth", p + Vector3(0, 3.3, 0), Vector3(4.0, 0.12, 1.6), color)
		for x in [-1.9, 1.9]:
			_box("metal", p + Vector3(x, 1.65, 0), Vector3(0.08, 3.3, 0.08), Color(0.6, 0.62, 0.66))
		_label(stalls[i][0], p + Vector3(0, 3.0, -back * 0.82), 0.0 if back < 0 else PI, 0.34, Color.WHITE)
		i += 1
	# fountain in the middle of the hall
	_cyl("trim", Vector3(0, 0, -4.5), 2.0, 0.55, Color(0.75, 0.72, 0.66), -1.0, 24)
	_cyl("gloss", Vector3(0, 0.55, -4.5), 1.8, 0.03, Color(0.2, 0.5, 0.65), -1.0, 24)
	_cyl("trim", Vector3(0, 0.55, -4.5), 0.25, 1.5, Color(0.8, 0.78, 0.72), 0.16)
	_cell.near.dome(P.get_mat("trim"), _at(Vector3(0, 2.05, -4.5)), 0.8, 0.22, Color(0.8, 0.78, 0.72), 16, 3)
	_solid(Vector3(0, 0.6, -4.5), Vector3(3.2, 1.2, 3.2))
	for x in [-26.0, -16.0, 16.0, 26.0]:
		_plant(Vector3(x, 0, hd - 1.4))
	_label("BÖYÜK BAZAR", Vector3(0, 3.6, -hd + 0.45), 0.0, 0.7, Color(1.0, 0.86, 0.45))

func _police(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	_counter(Vector3(0, 0, -1.2), 4.0, Color(0.16, 0.24, 0.42))
	_box("gloss", Vector3(1.2, 1.4, -1.2), Vector3(0.6, 0.42, 0.06), Color(0.05, 0.05, 0.07))
	# an empty cell with bars
	for i in 13:
		_box("metal", Vector3(3.2 + i * 0.36, 1.55, -2.8), Vector3(0.07, 3.1, 0.07), Color(0.2, 0.22, 0.26))
	for y in [0.15, 3.05]:
		_box("metal", Vector3(5.35, y, -2.8), Vector3(4.5, 0.12, 0.12), Color(0.2, 0.22, 0.26))
	_solid(Vector3(5.35, 1.55, -2.8), Vector3(4.5, 3.1, 0.2))
	_box("metal", Vector3(3.15, 1.55, -4.3), Vector3(0.12, 3.1, 3.0), Color(0.45, 0.48, 0.55), true)
	_box("wood", Vector3(5.6, 0.5, -hd + 0.9), Vector3(2.6, 0.14, 0.8), Color(0.4, 0.3, 0.2))
	for i in 5:
		_box("metal", Vector3(-hw + 0.75, 1.1, -5.0 + i * 0.8), Vector3(0.6, 2.2, 0.75), Color(0.36, 0.45, 0.6))
	_solid(Vector3(-hw + 0.75, 1.1, -3.4), Vector3(0.65, 2.2, 4.0))
	_label("POLİS", Vector3(0, 3.5, -hd + 0.45), 0.0, 0.55, Color(0.75, 0.85, 1.0))

func _garage(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	# a car up on the lift
	for x in [-5.4, -1.8]:
		_box("metal", Vector3(x, 1.5, -1.4), Vector3(0.3, 3.0, 0.4), Color(0.85, 0.6, 0.1), true)
		_box("metal", Vector3(x + (0.55 if x < -3.0 else -0.55), 1.55, -1.4), Vector3(1.0, 0.16, 2.6), Color(0.5, 0.52, 0.56))
	var car := A.car(Color(0.1, 0.35, 0.6))
	car.position = _at(Vector3(-3.6, 1.65, -1.4))
	car.rotation.y = _yaw
	car.scale = Vector3.ONE * 0.85
	add_child(car)
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = 70.0
	for i in 4:
		_box("wood", Vector3(0.6 + i * 1.9, 0.9, -hd + 0.8), Vector3(1.8, 0.12, 0.8), Color(0.5, 0.36, 0.22))
		_box("metal", Vector3(0.6 + i * 1.9, 0.45, -hd + 0.8), Vector3(1.6, 0.8, 0.6), Color(0.6, 0.12, 0.1))
		for k in 4:
			_box("metal", Vector3(0.1 + i * 1.9 + k * 0.35, 1.9 + (k % 2) * 0.25, -hd + 0.46), Vector3(0.1, 0.7, 0.05), Color(0.6, 0.62, 0.65))
	_solid(Vector3(3.45, 0.55, -hd + 0.8), Vector3(7.6, 1.1, 0.85))
	for stack in [Vector3(hw - 1.2, 0, 3.4), Vector3(hw - 1.2, 0, 1.9), Vector3(-hw + 1.2, 0, 3.8)]:
		for k in 4:
			_cyl("cloth", stack + Vector3(0, k * 0.34, 0), 0.6, 0.3, Color(0.06, 0.06, 0.07), -1.0, 14)
			_cyl("metal", stack + Vector3(0, k * 0.34 + 0.3, 0), 0.28, 0.02, Color(0.55, 0.56, 0.6), -1.0, 14)
		_solid(stack + Vector3(0, 0.7, 0), Vector3(1.1, 1.4, 1.1))
	_label("QARAJ", Vector3(3.4, 3.4, -hd + 0.45), 0.0, 0.5, Color(1.0, 0.8, 0.3))

func _office(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	# a chart that only goes up
	_box("gloss", Vector3(0, 2.4, -hd + 0.45), Vector3(4.2, 2.2, 0.04), Color(0.95, 0.96, 0.98))
	for i in 7:
		_box("glow", Vector3(-1.6 + i * 0.52, 1.6 + i * 0.13, -hd + 0.5), Vector3(0.34, 0.25 + i * 0.26, 0.02), Color(0.2, 0.75, 0.35))
	_label("STONKS MMC", Vector3(0, 3.8, -hd + 0.45), 0.0, 0.36, Color(0.5, 1.0, 0.6))
	_plant(Vector3(-hw + 0.9, 0, -hd + 0.9))
	_plant(Vector3(-hw + 0.9, 0, hd - 1.2))
	_cyl("glass", Vector3(hw - 0.9, 0.9, 2.6), 0.24, 0.6, Color.WHITE)
	_box("metal", Vector3(hw - 0.9, 0.45, 2.6), Vector3(0.55, 0.9, 0.55), Color(0.85, 0.87, 0.9), true)

func _hotel(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	_counter(Vector3(-5.6, 0, -2.9), 4.6, Color(0.45, 0.28, 0.12))
	for i in 12:
		_box("metal", Vector3(-7.2 + (i % 6) * 0.65, 2.0 + (i / 6) * 0.6, -hd + 0.45), Vector3(0.4, 0.45, 0.05), Color(0.85, 0.68, 0.3))
	_label("QƏBUL", Vector3(-5.6, 3.5, -hd + 0.45), 0.0, 0.4, Color(1.0, 0.85, 0.5))
	# lift doors
	for x in [0.2, 2.2]:
		_box("metal", Vector3(x, 1.55, -hd + 0.46), Vector3(1.6, 3.1, 0.08), Color(0.82, 0.66, 0.3))
		_box("metal", Vector3(x, 1.5, -hd + 0.52), Vector3(1.35, 2.95, 0.04), Color(0.62, 0.64, 0.68))
		_box("gloss", Vector3(x, 1.5, -hd + 0.55), Vector3(0.03, 2.95, 0.02), Color(0.1, 0.1, 0.12))
		_box("glow", Vector3(x, 3.3, -hd + 0.52), Vector3(0.5, 0.18, 0.02), Color(1.0, 0.6, 0.2))
	_table(Vector3(5.6, 0, -1.6), Vector2(1.6, 0.9), Color(0.4, 0.26, 0.16))
	_plant(Vector3(hw - 0.9, 0, -hd + 0.9))
	_plant(Vector3(-hw + 0.9, 0, hd - 1.2))

func _home_things(e: Dictionary, tv_x: float) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	_box("wood", Vector3(tv_x, 0.35, -hd + 0.85), Vector3(2.4, 0.7, 0.6), Color(0.36, 0.22, 0.12), true)
	_tv(Vector3(tv_x, 1.45, -hd + 0.7))
	_table(Vector3(tv_x, 0, -0.9), Vector2(1.3, 0.8), Color(0.6, 0.42, 0.26))
	_box("cloth", Vector3(tv_x, 0.05, -0.6), Vector3(3.4, 0.02, 3.2), Color(0.6, 0.18, 0.2))
	# kitchen corner
	for i in 3:
		_box("wood", Vector3(hw - 0.85, 0.55, -hd + 1.0 + i * 1.1), Vector3(0.8, 1.1, 1.05), Color(0.82, 0.84, 0.8))
		_box("wood", Vector3(hw - 0.65, 2.5, -hd + 1.0 + i * 1.1), Vector3(0.4, 0.9, 1.05), Color(0.78, 0.8, 0.76))
	_box("metal", Vector3(hw - 0.85, 1.14, -hd + 2.1), Vector3(0.7, 0.04, 0.7), Color(0.15, 0.15, 0.17))
	_box("metal", Vector3(hw - 0.85, 1.1, -hd + 4.4), Vector3(0.85, 2.2, 0.9), Color(0.88, 0.9, 0.93))
	_solid(Vector3(hw - 0.85, 1.1, -hd + 2.6), Vector3(0.9, 2.2, 4.6))
	_plant(Vector3(-hw + 0.8, 0, -hd + 0.8))

func _house(e: Dictionary, _p: Dictionary) -> void:
	_home_things(e, -2.8)
	# bed
	_box("wood", Vector3(3.0, 0.3, 2.0), Vector3(2.2, 0.6, 3.0), Color(0.42, 0.28, 0.16), true)
	_box("cloth", Vector3(3.0, 0.7, 2.2), Vector3(2.05, 0.24, 2.4), Color(0.3, 0.45, 0.72))
	_box("cloth", Vector3(3.0, 0.88, 0.85), Vector3(1.5, 0.18, 0.55), Color(0.95, 0.95, 0.93))
	_box("wood", Vector3(3.0, 0.8, 0.45), Vector3(2.2, 1.2, 0.12), Color(0.36, 0.22, 0.12))

func _apartment(e: Dictionary, _p: Dictionary) -> void:
	_home_things(e, -3.6)
	var hd: float = e.d / 2.0
	# mailboxes and the stairs up
	for i in 12:
		_box("metal", Vector3(1.0 + (i % 4) * 0.55, 1.3 + (i / 4) * 0.45, -hd + 0.5), Vector3(0.5, 0.4, 0.16), Color(0.45, 0.55, 0.65))
	for i in 9:
		_box("trim", Vector3(3.2, 0.2 + i * 0.38, 3.0 - i * 0.5), Vector3(1.8, 0.4, 0.5), Color(0.62, 0.6, 0.56))
	_solid(Vector3(3.2, 1.2, 1.0), Vector3(1.8, 2.4, 4.4))
	_label("BİNA 12", Vector3(1.8, 2.9, -hd + 0.45), 0.0, 0.3, Color(0.9, 0.95, 1.0))

func _ruin(e: Dictionary, _p: Dictionary) -> void:
	var hw: float = e.w / 2.0
	var hd: float = e.d / 2.0
	var r: RandomNumberGenerator = _builder.rng
	for i in 45:
		var at := Vector3(r.randf_range(-hw + 0.8, hw - 0.8), 0, r.randf_range(-hd + 0.8, hd - 0.8))
		if absf(at.x) < 1.6: continue
		var s := r.randf_range(0.15, 0.55)
		_box("trim", at + Vector3(0, s * 0.3, 0), Vector3(s * 1.4, s * 0.6, s), Color(0.45, 0.38, 0.32).darkened(r.randf() * 0.3))
	_box("wood", Vector3(-3.4, 0.5, -1.4), Vector3(2.6, 0.14, 1.0), Color(0.3, 0.2, 0.12), true)
	_box("wood", Vector3(4.0, 0.9, -2.6), Vector3(0.14, 1.8, 2.2), Color(0.28, 0.18, 0.1), true)
	_label("DOLMA BURADA İDİ", Vector3(0, 2.4, -hd + 0.45), 0.0, 0.34, Color(0.8, 0.4, 0.3), false)

# ------------------------------------------------------------------ television

func _tv(at: Vector3) -> void:
	_box("gloss", at, Vector3(2.0, 1.2, 0.12), Color(0.04, 0.04, 0.05))
	var screen := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.84, 1.04)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.03)
	mat.roughness = 0.15
	mesh.material = mat
	screen.mesh = mesh
	screen.position = _at(at + Vector3(0, 0, 0.075))
	screen.rotation.y = _yaw
	screen.visibility_range_end = 80.0
	add_child(screen)
	_tvs.append([mat, false])

func _show_tv(index: int, on: bool) -> void:
	if index < 0 or index >= _tvs.size(): return
	_tvs[index][1] = on
	var mat: StandardMaterial3D = _tvs[index][0]
	mat.emission_enabled = on
	if on:
		mat.emission = Color(0.25, 0.45, 0.8)
		mat.emission_energy_multiplier = 1.4

# ------------------------------------------------------------------ using things

func _spot(at: Vector3, text: String, on_use: Callable, radius := 2.0, note := "") -> Node3D:
	var s := Spot.new()
	s.position = at
	s.text = text
	s.note = note
	s.radius = radius
	s.on_use = on_use
	add_child(s)
	return s

func _spots(e: Dictionary, plan_: Dictionary) -> void:
	for i in plan_.seats.size():
		var at := _at(plan_.seats[i].pos)
		var s := _spot(at, "Otur", func(): main.net.request("Interiors", "sit", [e.id, i]), 1.3)
		s.set("available", func(): return _seat_free(at))
	for item in plan_.spots:
		var at := _at(item[1])
		match item[0]:
			"shop": _spot(at, "Silah al", func(): main.open_shop(), 2.6)
			"snack":
				var id: String = e.id
				_spot(at, SNACKS[id][1], func(): main.net.request("Economy", "snack", [id]), 2.2, " (%d ₼)" % SNACKS[id][0])
			"wardrobe": _spot(at, "Personajı dəyiş", func(): main.open_characters(), 2.4)
			"catch": _spot(at, "Dolma tut oyna", func(): main.play_game("catch"), 1.8).set_meta("game", "catch")
			"bowl": _spot(at, "Boulinq oyna", func(): main.play_game("bowl"), 1.8).set_meta("game", "bowl")
			"tv":
				var index := _tvs.size() - 1
				_spot(at, "Televizoru aç / bağla", func(): main.net.request("Interiors", "tv", [index]), 2.0)

func _seat_free(at: Vector3) -> bool:
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if p != main.player and p.position.distance_to(at) < 0.9: return false
	return main.people == null or not main.people.sitting_at(at)

# distance from a point to the nearest machine of a mini game
func game_distance(kind: String, from: Vector3) -> float:
	var best := INF
	for c in get_children():
		if c is Spot and c.has_meta("game") and c.get_meta("game") == kind:
			best = minf(best, from.distance_to(c.position))
	return best

# ------------------------------------------------------------------ golden dolmas

func _make_loot() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.75, 0.2)
	gold.metallic = 0.8
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.65, 0.1)
	gold.emission_energy_multiplier = 0.5
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.17
	mesh.height = 0.62
	mesh.material = gold
	var all := collectibles()
	for id in all:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = all[id] + Vector3(0, 0.9, 0)
		node.rotation.z = 1.2
		node.visibility_range_end = 60.0
		add_child(node)
		_loot[id] = node

func refresh_loot() -> void:
	var have: Array = main.economy.mine.collectibles
	for id in _loot:
		_loot[id].visible = not id in have

# ------------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if main == null or main.player == null or main.economy == null: return
	var me: Vector3 = main.player.position
	var time: float = main.world.time
	for id in _loot:
		var node: Node3D = _loot[id]
		if not node.visible: continue
		node.rotation.y = time * 2.0
		node.position.y = 0.9 + sin(time * 2.5) * 0.12
		if Vector2(node.position.x - me.x, node.position.z - me.z).length() < COLLECT_REACH and absf(me.y) < 2.0 \
				and time - _asked.get(id, -10.0) > 2.0:
			_asked[id] = time
			main.net.request("Economy", "collect", [id])
	for door in _doors:
		var target: float = door[4]
		var k: float = move_toward(door[0].get_meta("k", 0.0), target, dt * 3.0)
		if k == door[0].get_meta("k", 0.0): continue
		door[0].set_meta("k", k)
		for side in 2:
			var pane: Node3D = door[side]
			var sign_ := -1.0 if side == 0 else 1.0
			pane.position = door[2] - door[3].cross(Vector3.UP) * 0.28 + door[3] * sign_ * (DOOR / 4.0 + k * DOOR / 2.0 * 0.92)
			pane.position.y = DOOR_H / 2 - 0.05
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.2
	refresh_loot()
	var cam: Vector3 = main.cam.global_position
	for light: OmniLight3D in _lights:
		light.visible = light.position.distance_squared_to(cam) < 45.0 * 45.0
	for door in _doors:
		var centre: Vector3 = door[2]
		var open := 0.0
		if centre.distance_squared_to(cam) < 90.0 * 90.0:
			for p: Node3D in get_tree().get_nodes_in_group("player"):
				if p.position.distance_to(centre) < 3.6: open = 1.0
			if open == 0.0 and main.people and main.people.anyone_near(centre, 2.6): open = 1.0
		door[4] = open

# ------------------------------------------------------------------ network

func net_request(peer: int, method: String, args: Array) -> void:
	var body = main.net.player_node(peer)
	if body == null: return
	if method == "sit" and args.size() == 2 and args[0] is String and args[1] is int:
		var e := entry(args[0])
		if e.is_empty(): return
		var seats: Array = layout(e).seats
		if args[1] < 0 or args[1] >= seats.size(): return
		var xf := transform_of(e)
		var at: Vector3 = xf * seats[args[1]].pos
		var flat := Vector2(body.position.x - at.x, body.position.z - at.z)
		if flat.length() > 3.0 or body.pose != 0 or body.rag or body.carrier or body.ride: return
		if main.people and main.people.sitting_at(at): return
		for p: Node3D in get_tree().get_nodes_in_group("player"):
			# only somebody already sitting there has the chair; people walking past do not
			# (the chair they chose, not where their body is yet)
			if p != body and p.pose == 1 and p.seat.distance_to(at + Vector3(0, 0.3, 0)) < 0.9: return
		var seat_at := at + Vector3(0, 0.3, 0)
		var yaw: float = seats[args[1]].yaw + e.face * PI / 2.0
		var exit: Vector3 = xf * seats[args[1]].exit
		body.sit(seat_at, yaw, exit)
		if peer != 1: main.net.event("Interiors", "sat", [seat_at, yaw, exit], peer)
	elif method == "tv" and args.size() == 1 and args[0] is int and args[0] >= 0 and args[0] < _tvs.size():
		main.net.event("Interiors", "tv", [args[0], not _tvs[args[0]][1]])

func net_event(method: String, args: Array) -> void:
	# a client needs to know the chair too, or its prediction would sit somewhere else
	if method == "sat" and args.size() == 3: main.player.sit(args[0], args[1], args[2])
	elif method == "tv" and args.size() == 2: _show_tv(int(args[0]), bool(args[1]))

func net_full() -> Variant:
	return _tvs.map(func(t): return t[1])

func net_apply_full(d) -> void:
	for i in d.size(): _show_tv(i, bool(d[i]))
