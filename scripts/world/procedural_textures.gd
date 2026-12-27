class_name ProceduralTextures
extends RefCounted
## Generates and caches lightweight procedural textures & materials for the
## IKEA store environments, parking lot, signage, and Staff uniforms.

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func get_floor_material(style: String, tint: Color) -> StandardMaterial3D:
	var key := "floor_%s_%s" % [style, tint.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _get_floor_texture(style)
	mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	mat.uv1_triplanar = true
	match style:
		"concrete_industrial", "concrete_clean":
			mat.roughness = 0.78
		"tile_light", "tile_bistro":
			mat.roughness = 0.38
		"carpet_soft":
			mat.roughness = 0.96
		"asphalt":
			mat.roughness = 0.92
		_:
			mat.roughness = 0.52

	_mat_cache[key] = mat
	return mat


static func get_wall_material(tint: Color) -> StandardMaterial3D:
	var key := "wall_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.85
	_mat_cache[key] = mat
	return mat


static func get_colored_material(color: Color, roughness: float = 0.72, metallic: float = 0.0, emission_energy: float = 0.0) -> StandardMaterial3D:
	var key := "col_%s_%.2f_%.2f_%.2f" % [color.to_html(), roughness, metallic, emission_energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_energy
	_mat_cache[key] = mat
	return mat


static func get_staff_shirt_material() -> StandardMaterial3D:
	var key := "staff_shirt_striped"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var yellow := Color(0.98, 0.84, 0.12)
	var blue := Color(0.08, 0.28, 0.68)
	for y in range(64):
		for x in range(64):
			var is_stripe := ((x / 8) % 2) == 1
			var c := blue if is_stripe else yellow
			# Collar band at top
			if y < 7:
				c = blue
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.82
	_mat_cache[key] = mat
	return mat


static func get_arrow_material() -> StandardMaterial3D:
	var key := "floor_arrow_yellow"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var yellow := Color(0.98, 0.84, 0.14, 0.92)
	for y in range(64):
		for x in range(64):
			# Shaft
			if y >= 26 and y <= 58 and x >= 25 and x <= 39:
				img.set_pixel(x, y, yellow)
			# Arrowhead pointing -Y (forward)
			if y >= 6 and y < 28:
				var half_w := int((y - 6) * 0.95)
				if abs(x - 32) <= half_w:
					img.set_pixel(x, y, yellow)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.6
	_mat_cache[key] = mat
	return mat


static func _get_floor_texture(style: String) -> ImageTexture:
	if _tex_cache.has(style):
		return _tex_cache[style]

	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = style.hash()

	match style:
		"laminate_warm":
			for y in range(sz):
				var plank := int(y / 16)
				var shade := 0.94 + float((plank * 17) % 5) * 0.02
				for x in range(sz):
					var seam := (y % 16 == 0) or ((x + plank * 23) % 64 == 0)
					var grain := rng.randf_range(-0.03, 0.03)
					var v := 0.62 if seam else clampf(shade + grain, 0.0, 1.0)
					img.set_pixel(x, y, Color(v, v * 0.98, v * 0.94))
		"tile_light", "tile_bistro":
			for y in range(sz):
				for x in range(sz):
					var grout := (x % 32 == 0) or (y % 32 == 0)
					var checker := (((x / 32) + (y / 32)) % 2) == 0
					var base := 0.72 if grout else (0.98 if checker else (0.86 if style == "tile_bistro" else 0.93))
					var n := rng.randf_range(-0.02, 0.02)
					img.set_pixel(x, y, Color(base + n, base + n, base + n))
		"carpet_soft":
			for y in range(sz):
				for x in range(sz):
					var weave := 0.92 if ((x + y) % 2 == 0) else 0.86
					var n := rng.randf_range(-0.04, 0.04)
					var v := clampf(weave + n, 0.0, 1.0)
					img.set_pixel(x, y, Color(v, v, v))
		"asphalt":
			for y in range(sz):
				for x in range(sz):
					var n := rng.randf_range(0.76, 0.96)
					img.set_pixel(x, y, Color(n, n, n))
		_:
			# Industrial concrete with expansion joints
			for y in range(sz):
				for x in range(sz):
					var joint := (x == 0 or y == 0)
					var v := 0.58 if joint else clampf(0.88 + rng.randf_range(-0.06, 0.06), 0.0, 1.0)
					img.set_pixel(x, y, Color(v, v, v))

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[style] = tex
	return tex
