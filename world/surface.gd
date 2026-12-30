extends RefCounted
# The surface map: one pixel per metre, painted from the city plan.
# Used by the ground shader (looks) and by footsteps (sound), so they always agree.
const L = preload("res://world/layout.gd")

const GRASS := 0
const ASPHALT := 1
const SIDEWALK := 2
const SQUARE := 3
const COBBLE := 4
const CONCRETE := 5
const SAND := 6
const GRANITE := 7
const DIRT := 8
const PARKING := 9

static var image: Image

static func _paint(rect: Rect2, id: int, axis := 0) -> void:
	var r := Rect2i(Vector2i((rect.position - L.BOUNDS.position).floor()), Vector2i(rect.size.ceil()))
	r = r.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if r.has_area(): image.fill_rect(r, Color8(id, axis, 128, 0))

static func build() -> Image:
	if image: return image
	image = Image.create(int(L.BOUNDS.size.x), int(L.BOUNDS.size.y), false, Image.FORMAT_RGBA8)
	image.fill(Color8(GRASS, 0, 128, 0))
	# district floors
	_paint(Rect2(-396, -384, 862, 425), CONCRETE)
	_paint(Rect2(-396, -41, 330, 82), GRASS)          # suburbs keep their lawns
	_paint(Rect2(-396, -296, 96, 247), GRASS)         # courtyards between the slabs
	for x in [-372.0, -330.0]:
		_paint(Rect2(x, -296, 3, 247), SIDEWALK)
	_paint(Rect2(64, -41, 82, 82), GRASS)             # amusement park
	_paint(Rect2(62, -41, 4, 82), SIDEWALK)
	_paint(Rect2(-56, -41, 112, 82), SQUARE)
	_paint(Rect2(-296, -296, 232, 247), COBBLE)
	_paint(Rect2(64, -296, 112, 247), GRANITE)
	_paint(Rect2(234, -296, 82, 247), GRANITE)
	_paint(Rect2(154, -296, 26, 247), SIDEWALK)
	_paint(Rect2(204, -296, 26, 247), SIDEWALK)
	_paint(Rect2(-56, -296, 112, 79), GRANITE)
	_paint(Rect2(-46, -209, 92, 72), GRANITE)
	_paint(Rect2(48, -209, 8, 36), PARKING)
	_paint(Rect2(-396, -470, 462, 80), GRASS)
	_paint(Rect2(64, -470, 406, 166), DIRT)
	_paint(Rect2(330, -209, 62, 72), PARKING)
	_paint(Rect2(244, -41, 24, 20), PARKING)
	_paint(Rect2(330, -14, 44, 28), PARKING)
	# sea front: promenade, lawns and the beach
	_paint(Rect2(-470, 50, 940, 23), SQUARE)
	_paint(Rect2(-470, 68, 940, 6), GRASS)
	_paint(Rect2(-470, 74, 940, 58), SAND)
	# pavements first, roads on top
	for r in L.ROADS:
		_paint(L.road_rect(r).grow_individual(3.0 if r[0] == r[2] else 0.0, 3.0 if r[1] == r[3] else 0.0,
			3.0 if r[0] == r[2] else 0.0, 3.0 if r[1] == r[3] else 0.0), SIDEWALK)
	var origin := L.BOUNDS.position
	for r in L.ROADS:
		var horizontal: bool = r[1] == r[3]
		var rect := L.road_rect(r)
		var from := Vector2i((rect.position - origin).floor())
		var to := Vector2i((rect.end - origin).ceil())
		for py in range(maxi(from.y, 0), mini(to.y, image.get_height())):
			for px in range(maxi(from.x, 0), mini(to.x, image.get_width())):
				var old := image.get_pixel(px, py)
				var wx := origin.x + px + 0.5
				var wz := origin.y + py + 0.5
				var across: float = (wz - r[1]) / (r[4] / 2.0) if horizontal else (wx - r[0]) / (r[4] / 2.0)
				var axis := 1 if horizontal else 2
				if old.r8 == ASPHALT and old.g8 != 0 and old.g8 != axis: axis = 3
				image.set_pixel(px, py, Color8(ASPHALT, axis, clampi(int(across * 127.5 + 127.5), 0, 255), 0))
	# zebra crossings on every arm of every junction
	for h in L.ROADS:
		if h[1] != h[3]: continue
		for v in L.ROADS:
			if v[0] != v[2]: continue
			if v[0] < h[0] - 1 or v[0] > h[2] + 1 or h[1] < v[1] - 1 or h[1] > v[3] + 1: continue
			for off in [-1.0, 1.0]:
				_zebra(Rect2(v[0] + off * (v[4] / 2.0 + 2.0) - 1.5, h[1] - h[4] / 2.0, 3.0, h[4]), 1)
				_zebra(Rect2(v[0] - v[4] / 2.0, h[1] + off * (h[4] / 2.0 + 2.0) - 1.5, v[4], 3.0), 2)
	return image

static func _zebra(rect: Rect2, axis: int) -> void:
	var from := Vector2i((rect.position - L.BOUNDS.position).round())
	for y in range(from.y, from.y + int(rect.size.y)):
		for x in range(from.x, from.x + int(rect.size.x)):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height(): continue
			var p := image.get_pixel(x, y)
			if p.r8 == ASPHALT and p.g8 == axis:
				p.a8 = 255
				image.set_pixel(x, y, p)

static func at(x: float, z: float) -> int:
	if image == null: build()
	var px := int(floor(x - L.BOUNDS.position.x))
	var py := int(floor(z - L.BOUNDS.position.y))
	if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
		return SAND if z > L.SEA_Z - 8.0 else GRASS
	return image.get_pixel(px, py).r8
