extends RefCounted
# The plan of Badımcan City: a seaside city. Pure data from a fixed seed, so every
# peer builds exactly the same streets and buildings and only changes need syncing.
# x = east, z = south (towards the sea).

const SEED := 20261229
const BOUNDS := Rect2(-470, -470, 940, 600)  # flat city ground; hills start outside
const SEA_Z := 132.0
const CANAL := Rect2(180, -480, 24, 612)
const PARKING := Rect2(-46, -205, 92, 40)    # underground car park below the mall
const PARKING_DEPTH := 4.2
const RAMP := Rect2(48, -200, 6, 26)         # car ramp down to it
const HIGHWAY_Z := -445.0
const HIGHWAY_Y := 8.0

# [x0, z0, x1, z1, width]; axis aligned centre lines
const ROADS := [
	[-470, 45, 470, 45, 9], [-470, -45, 470, -45, 8], [-60, -130, 470, -130, 8], [-60, -215, 470, -215, 8],
	[-470, -300, 470, -300, 9], [-470, -390, 470, -390, 8],
	[-400, -390, -400, 45, 8], [-300, -390, -300, 45, 8], [-215, -45, -215, 45, 7], [-215, -390, -215, -300, 7],
	[-125, -45, -125, 45, 7], [-125, -390, -125, -300, 7], [-60, -390, -60, 45, 8], [60, -390, 60, 45, 8],
	[150, -390, 150, 45, 8], [230, -390, 230, 45, 8], [320, -390, 320, 45, 8], [400, -390, 400, 45, 8],
]

const DISTRICTS := {
	"Mərkəz meydanı": Rect2(-56, -41, 112, 82), "Əyləncə parkı": Rect2(64, -41, 82, 82),
	"Sahil bulvarı": Rect2(-470, 52, 940, 80), "Köhnə Şəhər": Rect2(-296, -296, 232, 247),
	"Şüşə qüllələr": Rect2(64, -296, 110, 247), "Liman qüllələri": Rect2(234, -296, 82, 247),
	"Böyük Bazar": Rect2(-56, -213, 112, 81), "Neon məhəlləsi": Rect2(-56, -296, 112, 79),
	"Sənaye həyəti": Rect2(-56, -128, 112, 79), "Ticarət küçəsi": Rect2(234, -41, 236, 82),
	"Doqquzmərtəbəlilər": Rect2(-398, -296, 96, 247), "Şimal məhəlləsi": Rect2(-398, -386, 452, 82),
	"Neft mədənləri": Rect2(64, -470, 406, 166), "Bağlar": Rect2(-398, -41, 334, 82),
}

# where each mode / spawn choice puts players
const SPAWNS := [Vector3(0, 0.6, 9), Vector3(0, 0.6, 64), Vector3(-173, 0.6, -189), Vector3(107, 0.6, -113)]

# enterable buildings: interior kind, centre, footprint, facing, upper floors
const ENTERABLE := [
	{"id": "weapons", "kind": "weapon_shop", "x": -30.0, "z": -61.0, "w": 14.0, "d": 11.0, "face": 0, "floors": 2, "name": "SİLAH DÜKANI"},
	{"id": "market", "kind": "supermarket", "x": 0.0, "z": -62.0, "w": 18.0, "d": 13.0, "face": 0, "floors": 1, "name": "SUPERMARKET"},
	{"id": "clothes", "kind": "clothing", "x": 30.0, "z": -61.0, "w": 14.0, "d": 11.0, "face": 0, "floors": 3, "name": "GEYİM EVİ"},
	{"id": "seafood", "kind": "restaurant", "x": 30.0, "z": 62.0, "w": 16.0, "d": 12.0, "face": 2, "floors": 2, "name": "SAHİL RESTORANI"},
	{"id": "teahouse", "kind": "teahouse", "x": -76.0, "z": -61.0, "w": 14.0, "d": 11.0, "face": 0, "floors": 2, "name": "ÇAYXANA"},
	{"id": "arcade", "kind": "arcade", "x": -28.0, "z": -231.0, "w": 22.0, "d": 16.0, "face": 0, "floors": 2, "name": "OYUN ZALI"},
	{"id": "bowling", "kind": "bowling", "x": 22.0, "z": -236.0, "w": 24.0, "d": 26.0, "face": 0, "floors": 1, "name": "BOULİNQ VƏ BİLYARD"},
	{"id": "mall", "kind": "mall", "x": 0.0, "z": -152.0, "w": 60.0, "d": 30.0, "face": 0, "floors": 2, "name": "BÖYÜK BAZAR"},
	{"id": "police", "kind": "police", "x": 250.0, "z": -20.0, "w": 16.0, "d": 12.0, "face": 0, "floors": 3, "name": "POLİS İDARƏSİ"},
	{"id": "garage", "kind": "garage", "x": 352.0, "z": -20.0, "w": 18.0, "d": 13.0, "face": 0, "floors": 1, "name": "QARAJ"},
	{"id": "office", "kind": "office", "x": 82.0, "z": -61.0, "w": 16.0, "d": 12.0, "face": 0, "floors": 8, "name": "STONKS MMC"},
	{"id": "hotel", "kind": "hotel", "x": 122.0, "z": -61.0, "w": 20.0, "d": 13.0, "face": 0, "floors": 10, "name": "OTEL XƏZƏR"},
	{"id": "house", "kind": "house", "x": -150.0, "z": 26.0, "w": 12.0, "d": 10.0, "face": 0, "floors": 1, "name": "EV"},
	{"id": "flat", "kind": "apartment", "x": -354.0, "z": -61.0, "w": 14.0, "d": 11.0, "face": 0, "floors": 9, "name": "BİNA 12"},
	{"id": "ruin", "kind": "ruin", "x": -282.0, "z": -62.0, "w": 14.0, "d": 11.0, "face": 0, "floors": 2, "name": "TƏRK EDİLMİŞ EV"},
]

# open ground that generated buildings must leave alone (the fuel station)
const RESERVED := [Rect2(243, -41, 26, 17)]

const SHOPS := ["MARKET", "APTEK", "ÇÖRƏK", "KİTAB", "AYAQQABI", "DONDURMA", "BƏRBƏR", "DOLMAXANA", "OYUNCAQ", "XƏRİTƏ", "TELEFON", "ŞİRNİYYAT", "GÜL EVİ", "PİTİXANA", "FOTO", "SAATSAZ"]

static func district_at(p: Vector3) -> String:
	for name in DISTRICTS:
		if DISTRICTS[name].has_point(Vector2(p.x, p.z)): return name
	return "Sahil" if p.z > 41.0 else "Şəhər kənarı"

static func road_rect(r: Array) -> Rect2:
	var half: float = r[4] / 2.0
	if r[1] == r[3]: return Rect2(r[0], r[1] - half, r[2] - r[0], r[4])
	return Rect2(r[0] - half, r[1], r[4], r[3] - r[1])

static func on_road(p: Vector2, margin := 0.0) -> bool:
	for r in ROADS:
		if road_rect(r).grow(margin).has_point(p): return true
	return false

static func _overlaps_entry(rect: Rect2) -> bool:
	for r in RESERVED:
		if rect.intersects(r): return true
	for e in ENTERABLE:
		if rect.intersects(Rect2(e.x - e.w / 2 - 1.5, e.z - e.d / 2 - 1.5, e.w + 3, e.d + 3)): return true
	return false

# every non-enterable building in the city
static func buildings() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var out := []
	var add := func(spec: Dictionary) -> void:
		var r := Rect2(spec.x - spec.w / 2, spec.z - spec.d / 2, spec.w, spec.d)
		if _overlaps_entry(r.grow(1.0)): return
		spec["seed"] = rng.randi()
		# nothing stands on a road (the number above is drawn first, so other buildings keep theirs)
		for road in ROADS:
			if road_rect(road).intersects(r.grow(-0.05)): return
		out.append(spec)
	# buildings lined up along the edges of a block, facing the streets
	var perimeter := func(block: Rect2, kinds: Array, floors: Vector2i, width: Vector2, depth: float, gap: float, sides: Array) -> void:
		for side in sides:
			var along: float = block.size.x if side % 2 == 0 else block.size.y - 2.0 * (depth + gap)
			var at := 0.0
			while along - at >= width.x:
				var w := minf(rng.randf_range(width.x, width.y), along - at)
				var d := depth * rng.randf_range(0.85, 1.0)
				var x: float
				var z: float
				match side:
					0:
						x = block.position.x + at + w / 2
						z = block.end.y - d / 2
					2:
						x = block.position.x + at + w / 2
						z = block.position.y + d / 2
					1:
						x = block.end.x - d / 2
						z = block.position.y + depth + gap + at + w / 2
					_:
						x = block.position.x + d / 2
						z = block.position.y + depth + gap + at + w / 2
				var spec := {"kind": kinds[rng.randi() % kinds.size()], "x": x, "z": z, "w": w if side % 2 == 0 else d,
					"d": d if side % 2 == 0 else w, "floors": rng.randi_range(floors.x, floors.y), "face": side}
				if spec.kind in ["brick", "office"] and rng.randf() < 0.6:
					spec["sign"] = SHOPS[rng.randi() % SHOPS.size()]
				add.call(spec)
				at += w + gap

	# downtown: towers on wide podiums
	for bx in [[66.0, 144.0], [236.0, 314.0]]:
		for bz in [[-294.0, -221.0], [-209.0, -136.0], [-124.0, -51.0]]:
			if bx[0] == 66.0 and bz[0] == -209.0:
				add.call({"kind": "landmark", "x": 105.0, "z": -172.0, "w": 32.0, "d": 32.0, "floors": 30, "face": 0})
				perimeter.call(Rect2(bx[0], bz[0], bx[1] - bx[0], bz[1] - bz[0]), ["office"], Vector2i(3, 5), Vector2(14, 18), 11.0, 3.0, [1, 3])
				continue
			for cx in [0.27, 0.73]:
				for cz in [0.27, 0.73]:
					if rng.randf() < 0.14: continue
					var x: float = lerpf(bx[0], bx[1], cx)
					var z: float = lerpf(bz[0], bz[1], cz)
					var tall: int = rng.randi_range(14, 40) if bx[0] < 200 else rng.randi_range(10, 28)
					add.call({"kind": "tower", "x": x, "z": z, "w": rng.randf_range(18, 26), "d": rng.randf_range(18, 26),
						"floors": tall, "face": 0 if cz > 0.5 else 2, "sign": ["BADBANK", "STONKS", "DOLMA CORP", "XƏZƏR", "BİZNES"][rng.randi() % 5]})
	# east commercial
	for bx in [[326.0, 394.0]]:
		for bz in [[-294.0, -221.0], [-209.0, -136.0], [-124.0, -51.0]]:
			perimeter.call(Rect2(bx[0], bz[0], bx[1] - bx[0], bz[1] - bz[0]), ["brick", "office", "flats"], Vector2i(3, 7), Vector2(13, 20), 13.0, 1.0, [0, 1, 2, 3])
	perimeter.call(Rect2(236, -39, 78, 78), ["brick", "office"], Vector2i(2, 5), Vector2(12, 18), 12.0, 1.0, [0, 2, 3])
	perimeter.call(Rect2(326, -39, 68, 78), ["brick", "flats"], Vector2i(2, 4), Vector2(12, 18), 12.0, 1.0, [0, 2])
	perimeter.call(Rect2(406, -39, 60, 78), ["brick"], Vector2i(2, 3), Vector2(12, 18), 12.0, 2.0, [0, 2])
	# park edge of the canal
	perimeter.call(Rect2(156, -294, 20, 243), ["flats"], Vector2i(4, 8), Vector2(14, 18), 14.0, 5.0, [3])
	perimeter.call(Rect2(208, -294, 18, 243), ["flats", "office"], Vector2i(4, 9), Vector2(14, 18), 13.0, 5.0, [1])
	# neon quarter, mall surroundings
	for e in [[-46.0, -277.0, 4], [-18.0, -280.0, 3], [-44.0, -256.0, 2], [44.0, -264.0, 4], [44.0, -236.0, 3], [12.0, -280.0, 3]]:
		add.call({"kind": "venue", "x": e[0], "z": e[1], "w": 16.0, "d": 14.0, "floors": e[2], "face": 0,
			"sign": ["KİNO", "KARAOKE", "DİSKOTEKA", "LUNA KLUB", "TEATR", "VR ZAL"][rng.randi() % 6]})
	# apartment slabs
	for bz in [[-294.0, -221.0], [-209.0, -136.0], [-124.0, -74.0]]:
		for cz in [0.2, 0.8]:
			add.call({"kind": "massiv", "x": -350.0, "z": lerpf(bz[0], bz[1], cz), "w": 72.0, "d": 12.0,
				"floors": rng.randi_range(5, 9), "face": 0 if cz > 0.5 else 2})
	for bx in [[-384.0, -310.0], [-290.0, -228.0], [-202.0, -136.0], [-114.0, -70.0], [-50.0, 50.0]]:
		for z in [-370.0, -322.0]:
			add.call({"kind": "massiv", "x": (bx[0] + bx[1]) / 2, "z": z, "w": minf(bx[1] - bx[0] - 6.0, 64.0), "d": 12.0,
				"floors": rng.randi_range(5, 12), "face": 0 if z > -340.0 else 2})
	# old town: tight rows, narrow lanes, a few little squares
	var z := -288.0
	while z < -62.0:
		var depth := rng.randf_range(9.0, 13.0)
		var x := -288.0
		while x < -78.0:
			var w := rng.randf_range(7.0, 12.0)
			var centre := Vector2(x + w / 2, z + depth / 2)
			var square: bool = centre.distance_to(Vector2(-178, -172)) < 20.0 or centre.distance_to(Vector2(-105, -100)) < 11.0
			if not square and x + w < -68.0:
				add.call({"kind": "old", "x": centre.x, "z": centre.y + rng.randf_range(-0.4, 0.4), "w": w, "d": depth - rng.randf_range(0.0, 1.4),
					"floors": rng.randi_range(2, 3), "face": 0 if rng.randf() < 0.6 else 2,
					"sign": "ÇAY EVİ" if rng.randf() < 0.05 else ("XALÇA" if rng.randf() < 0.05 else "")})
			x += w + (rng.randf_range(3.0, 4.5) if rng.randf() < 0.3 else 0.15)
		z += depth + rng.randf_range(2.8, 4.0)
	# suburbs
	for bx in [[-394.0, -306.0], [-294.0, -221.0], [-209.0, -131.0]]:
		for cz in [-24.0, 24.0]:
			var x: float = bx[0] + 10.0
			while x < bx[1] - 6.0:
				add.call({"kind": "house", "x": x, "z": cz, "w": rng.randf_range(9.0, 12.0), "d": rng.randf_range(8.0, 10.0),
					"floors": 1 if rng.randf() < 0.55 else 2, "face": 0 if cz > 0 else 2})
				x += 19.0
	# oil district sheds
	for x in [90.0, 122.0, 262.0, 292.0]:
		add.call({"kind": "shed", "x": x, "z": -340.0, "w": 24.0, "d": 18.0, "floors": 1, "face": 0, "sign": ["ANBAR 1", "ANBAR 2", "NEFT", "SEX 4"][rng.randi() % 4]})
	# kiosks and cafés on the boulevard
	for x in [-420.0, -330.0, -250.0, -110.0, 110.0, 250.0, 340.0, 420.0]:
		add.call({"kind": "brick" if rng.randf() < 0.5 else "old", "x": x + rng.randf_range(-8, 8), "z": 60.0, "w": 11.0, "d": 8.0,
			"floors": 1, "face": 2, "sign": ["ÇAY", "DONDURMA", "KOFE", "QARPIZ"][rng.randi() % 4]})
	return out
