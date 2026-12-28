extends RefCounted
# küydən yaradılan roughness map (qırmızı kanal material.roughness ilə vurulur)
static var cache: NoiseTexture2D

static func texture() -> NoiseTexture2D:
	if cache == null:
		var noise := FastNoiseLite.new()
		noise.frequency = .03
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(.5, .5, .5), Color.WHITE])
		cache = NoiseTexture2D.new()
		cache.noise = noise
		cache.seamless = true
		cache.color_ramp = ramp
	return cache

static func apply(m: StandardMaterial3D) -> void:
	m.roughness_texture = texture()

# GLB modellərində UV yoxdur, ona görə triplanar
static func apply_mesh(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var m = mesh.surface_get_material(i)
		if m is StandardMaterial3D:
			apply(m)
			m.uv1_triplanar = true
