class_name ProceduralTextures
extends RefCounted
## High-detail procedural PBR texture & material generator for SCP-3008.
## Synthesizes mipmapped 128x128 Albedo + Sobel Normal + Roughness maps
## using fast PackedByteArray generation and caches every texture & material.

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func get_floor_material(style: String, tint: Color) -> Material:
	var key := "floor_shader_%s_%s" % [style, tint.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var pack := _get_pbr_pack("floor_" + style)
	var floor_shader := load("res://assets/shaders/store_floor_sheen.gdshader") as Shader
	if floor_shader:
		var smat := ShaderMaterial.new()
		smat.shader = floor_shader
		smat.set_shader_parameter("albedo_tint", tint)
		smat.set_shader_parameter("albedo_tex", pack["albedo"])
		smat.set_shader_parameter("normal_tex", pack["normal"])
		smat.set_shader_parameter("roughness_tex", pack["roughness"])
		smat.set_shader_parameter("uv_scale", 0.30 if style == "laminate_warm" else 0.26)
		match style:
			"concrete_industrial", "concrete_clean":
				smat.set_shader_parameter("base_roughness", 0.62)
				smat.set_shader_parameter("normal_strength", 0.78)
				smat.set_shader_parameter("sheen_strength", 0.42)
			"tile_light", "tile_bistro":
				smat.set_shader_parameter("base_roughness", 0.32)
				smat.set_shader_parameter("normal_strength", 0.90)
				smat.set_shader_parameter("sheen_strength", 0.65)
			"carpet_soft":
				smat.set_shader_parameter("base_roughness", 0.94)
				smat.set_shader_parameter("normal_strength", 1.25)
				smat.set_shader_parameter("sheen_strength", 0.05)
			"asphalt":
				smat.set_shader_parameter("base_roughness", 0.86)
				smat.set_shader_parameter("normal_strength", 1.30)
				smat.set_shader_parameter("sheen_strength", 0.14)
			_:
				smat.set_shader_parameter("base_roughness", 0.42)
				smat.set_shader_parameter("normal_strength", 0.85)
				smat.set_shader_parameter("sheen_strength", 0.50)
		_mat_cache[key] = smat
		return smat

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.roughness_texture = pack["roughness"]
	mat.uv1_scale = Vector3(2.4, 2.4, 2.4)
	mat.uv1_triplanar = true
	mat.roughness = 0.52
	_mat_cache[key] = mat
	return mat


static func get_wall_material(tint: Color) -> StandardMaterial3D:
	var key := "wall_pbr_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("drywall")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 0.55
	mat.roughness = 0.84
	mat.uv1_scale = Vector3(1.8, 1.8, 1.8)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_ceiling_material(tint: Color = Color(0.32, 0.34, 0.37)) -> StandardMaterial3D:
	var key := "ceil_pbr_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("ceiling_tiles")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 0.85
	mat.roughness = 0.88
	mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_corrugated_metal_material(tint: Color) -> StandardMaterial3D:
	var key := "corrugated_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("corrugated")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 1.4
	mat.roughness = 0.52
	mat.metallic = 0.32
	mat.uv1_scale = Vector3(0.75, 0.75, 0.75)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_wood_material(tint: Color, roughness: float = 0.62) -> StandardMaterial3D:
	var key := "wood_pbr_%s_%.2f" % [tint.to_html(), roughness]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("wood_grain")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 0.75
	mat.roughness = roughness
	mat.uv1_scale = Vector3(1.5, 1.5, 1.5)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_fabric_material(tint: Color) -> StandardMaterial3D:
	var key := "fabric_pbr_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("fabric_weave")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 1.15
	mat.roughness = 0.92
	mat.uv1_scale = Vector3(2.8, 2.8, 2.8)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_metal_material(tint: Color, roughness: float = 0.32, metallic: float = 0.78) -> StandardMaterial3D:
	var key := "metal_pbr_%s_%.2f_%.2f" % [tint.to_html(), roughness, metallic]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("brushed_metal")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 0.55
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_cardboard_material(tint: Color = Color(0.76, 0.60, 0.40)) -> StandardMaterial3D:
	var key := "cardboard_pbr_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("cardboard")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 0.85
	mat.roughness = 0.88
	mat.uv1_scale = Vector3(1.6, 1.6, 1.6)
	mat.uv1_triplanar = true
	_mat_cache[key] = mat
	return mat


static func get_foliage_material(tint: Color = Color(0.22, 0.62, 0.26)) -> StandardMaterial3D:
	var key := "foliage_pbr_%s" % tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var pack := _get_pbr_pack("foliage")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pack["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pack["normal"]
	mat.normal_scale = 0.90
	mat.roughness = 0.62
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = mat
	return mat


static func get_rug_material(base_col: Color, accent_col: Color) -> StandardMaterial3D:
	var key := "rug_%s_%s" % [base_col.to_html(), accent_col.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sz := 128
	var data := PackedByteArray()
	data.resize(sz * sz * 4)
	var hdata := PackedByteArray()
	hdata.resize(sz * sz)
	for y in range(sz):
		for x in range(sz):
			var border := x < 12 or x >= sz - 12 or y < 12 or y >= sz - 12
			var inner_line := (x >= 16 and x <= 19) or (x >= sz - 20 and x <= sz - 17) or (y >= 16 and y <= 19) or (y >= sz - 20 and y <= sz - 17)
			var diamond: bool = absi((x % 32) - 16) + absi((y % 32) - 16) <= 9
			var c := accent_col if (border or inner_line or diamond) else base_col
			var weave := 0.95 if ((x + y) % 2 == 0) else 1.05
			var idx := (y * sz + x) * 4
			data[idx] = clampi(int(c.r * weave * 255.0), 0, 255)
			data[idx + 1] = clampi(int(c.g * weave * 255.0), 0, 255)
			data[idx + 2] = clampi(int(c.b * weave * 255.0), 0, 255)
			data[idx + 3] = 255
			hdata[y * sz + x] = 165 if ((x + y) % 2 == 0) else 110
	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = _height_bytes_to_normal(hdata, sz, 1.6)
	mat.roughness = 0.95
	_mat_cache[key] = mat
	return mat


static func get_poster_material(variant: int) -> StandardMaterial3D:
	var v := absi(variant) % 5
	var key := "poster_art_%d" % v
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bg_palettes := [
		[Color(0.95, 0.92, 0.86), Color(0.84, 0.36, 0.24), Color(0.16, 0.26, 0.44)],
		[Color(0.92, 0.95, 0.92), Color(0.20, 0.48, 0.34), Color(0.92, 0.78, 0.26)],
		[Color(0.06, 0.28, 0.64), Color(0.98, 0.84, 0.10), Color(0.96, 0.96, 0.98)],
		[Color(0.94, 0.90, 0.88), Color(0.22, 0.24, 0.28), Color(0.82, 0.56, 0.34)],
		[Color(0.14, 0.18, 0.26), Color(0.96, 0.82, 0.22), Color(0.32, 0.66, 0.82)],
	]
	var pal: Array = bg_palettes[v]
	var c0: Color = pal[0]
	var c1: Color = pal[1]
	var c2: Color = pal[2]
	img.fill(c0)
	for y in range(12, sz - 12):
		for x in range(12, sz - 12):
			var nx := float(x - 64) / 52.0
			var ny := float(y - 64) / 52.0
			match v:
				0: # Mid-century Scandinavian arches
					if nx * nx + (ny + 0.15) * (ny + 0.15) < 0.42:
						img.set_pixel(x, y, c1)
					elif ny > 0.25 and absf(nx) < 0.65:
						img.set_pixel(x, y, c2)
				1: # Botanical circles & stems
					if Vector2(nx + 0.22, ny + 0.18).length() < 0.36:
						img.set_pixel(x, y, c1)
					if Vector2(nx - 0.25, ny - 0.22).length() < 0.28:
						img.set_pixel(x, y, c2)
				2: # Bold IKEA promo poster
					if ny > -0.35 and ny < 0.35 and (nx * nx / 0.72 + ny * ny / 0.14) < 1.0:
						img.set_pixel(x, y, c1)
					elif ny > 0.52 and absf(nx) < 0.7:
						img.set_pixel(x, y, c2)
				3: # Minimalist Nordic hills
					if ny > sin(nx * 3.1) * 0.22 + 0.12:
						img.set_pixel(x, y, c1)
					elif Vector2(nx - 0.32, ny + 0.42).length() < 0.22:
						img.set_pixel(x, y, c2)
				4: # Geometric bauhaus blocks
					if nx < -0.05 and ny < 0.15:
						img.set_pixel(x, y, c1)
					elif Vector2(nx - 0.22, ny - 0.15).length() < 0.42:
						img.set_pixel(x, y, c2)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.42
	_mat_cache[key] = mat
	return mat


static func get_hazard_stripe_material() -> StandardMaterial3D:
	var key := "hazard_stripes"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var yel := Color(0.96, 0.78, 0.10)
	var blk := Color(0.11, 0.12, 0.14)
	for y in range(sz):
		for x in range(sz):
			var band := ((x + y) / 10) % 2 == 0
			img.set_pixel(x, y, yel if band else blk)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.65
	mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
	mat.uv1_triplanar = true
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
	var key := "staff_shirt_striped_pbr"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sz := 128
	var data := PackedByteArray()
	data.resize(sz * sz * 4)
	var hdata := PackedByteArray()
	hdata.resize(sz * sz)
	var yellow := Color(0.98, 0.84, 0.12)
	var blue := Color(0.06, 0.28, 0.68)
	for y in range(sz):
		for x in range(sz):
			var is_stripe := ((x / 16) % 2) == 1
			var c := blue if is_stripe else yellow
			if y < 14:
				c = blue.darkened(0.12)
			# Center placket seam & subtle polo fabric weave
			var weave := 0.94 if ((x + y) % 2 == 0) else 1.04
			if absi(x - 64) <= 2 and y < 56:
				c = c.darkened(0.22)
			var idx := (y * sz + x) * 4
			data[idx] = clampi(int(c.r * weave * 255.0), 0, 255)
			data[idx + 1] = clampi(int(c.g * weave * 255.0), 0, 255)
			data[idx + 2] = clampi(int(c.b * weave * 255.0), 0, 255)
			data[idx + 3] = 255
			hdata[y * sz + x] = 152 if ((x + y) % 2 == 0) else 118
	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = _height_bytes_to_normal(hdata, sz, 1.3)
	mat.roughness = 0.86
	_mat_cache[key] = mat
	return mat


static func get_arrow_material() -> StandardMaterial3D:
	var key := "floor_arrow_yellow_hi"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var yellow := Color(0.99, 0.85, 0.12, 0.94)
	var border := Color(0.86, 0.68, 0.04, 0.94)
	for y in range(sz):
		for x in range(sz):
			var in_shaft := y >= 50 and y <= 116 and x >= 50 and x <= 78
			var in_head := false
			if y >= 12 and y < 56:
				var half_w := int((y - 12) * 0.96)
				in_head = absi(x - 64) <= half_w
			if in_shaft or in_head:
				var edge: bool = (in_shaft and (x <= 52 or x >= 76 or y >= 114)) or (in_head and absi(x - 64) >= int((y - 12) * 0.96) - 2)
				img.set_pixel(x, y, border if edge else yellow)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.52
	_mat_cache[key] = mat
	return mat


# =============================================================================
# FAST PACKED-BYTE PBR PACK SYNTHESIS (Albedo + Sobel Normal + Roughness)
# =============================================================================
static func _get_pbr_pack(pack_id: String) -> Dictionary:
	if _tex_cache.has(pack_id):
		return _tex_cache[pack_id]

	var sz := 128
	var albedo := PackedByteArray()
	albedo.resize(sz * sz * 4)
	var height := PackedByteArray()
	height.resize(sz * sz)
	var rough := PackedByteArray()
	rough.resize(sz * sz)

	var rng := RandomNumberGenerator.new()
	rng.seed = pack_id.hash()

	for y in range(sz):
		for x in range(sz):
			var idx4 := (y * sz + x) * 4
			var idx1 := y * sz + x
			var r := 0.9
			var g := 0.9
			var b := 0.9
			var h := 0.5
			var ro := 0.7

			match pack_id:
				"floor_laminate_warm":
					var plank := int(y / 24)
					var plank_off := (plank * 47) % sz
					var px := (x + plank_off) % sz
					var py := y % 24
					var seam := (py == 0 or py == 23 or px == 0)
					var shade := 0.90 + float((plank * 19 + ((x + plank_off) / sz) * 7) % 6) * 0.022
					var wave := sin(float(x) * 0.08 + sin(float(y) * 0.25) * 1.4 + float(plank) * 2.1) * 0.038
					var fine := rng.randf_range(-0.015, 0.015)
					var v := 0.52 if seam else clampf(shade + wave + fine, 0.0, 1.0)
					r = v
					g = v * 0.97
					b = v * 0.92
					h = 0.14 if seam else clampf(0.62 + wave * 3.2 + fine, 0.0, 1.0)
					ro = 0.85 if seam else clampf(0.42 - wave * 1.2, 0.25, 0.72)

				"floor_tile_light", "floor_tile_bistro":
					var tx := x % 64
					var ty := y % 64
					var grout := tx < 3 or ty < 3
					var bevel := (not grout) and (tx < 5 or ty < 5 or tx > 61 or ty > 61)
					var checker := (((x / 64) + (y / 64)) % 2) == 0
					var base := 0.64 if grout else (0.98 if checker else (0.84 if pack_id == "floor_tile_bistro" else 0.92))
					var speck := rng.randf_range(-0.025, 0.025)
					var v := clampf(base + speck, 0.0, 1.0)
					r = v
					g = v
					b = v * 0.99
					h = 0.12 if grout else (0.48 if bevel else 0.78 + speck)
					ro = 0.92 if grout else clampf(0.30 + speck * 2.0, 0.18, 0.50)

				"floor_carpet_soft":
					var loop := 0.94 if (((x / 2) + (y / 2)) % 2 == 0) else 0.84
					var n := rng.randf_range(-0.055, 0.055)
					var v := clampf(loop + n, 0.0, 1.0)
					r = v
					g = v
					b = v
					h = clampf(0.5 + (loop - 0.89) * 3.5 + n * 2.0, 0.0, 1.0)
					ro = 0.96

				"floor_asphalt":
					var n1 := rng.randf_range(-0.14, 0.14)
					var agg := 0.10 if (rng.randi() % 11 == 0) else 0.0
					var v := clampf(0.82 + n1 + agg, 0.50, 1.0)
					r = v
					g = v
					b = v * 1.02
					h = clampf(0.5 + n1 * 2.4 + agg * 1.8, 0.0, 1.0)
					ro = clampf(0.88 - agg * 0.8, 0.65, 0.98)

				"floor_concrete_industrial", "floor_concrete_clean":
					var joint := (x < 2 or y < 2)
					var blotch := sin(float(x) * 0.09) * cos(float(y) * 0.09) * 0.05
					var grain := rng.randf_range(-0.05, 0.05)
					var v := 0.50 if joint else clampf(0.88 + blotch + grain, 0.65, 1.0)
					r = v
					g = v
					b = v * 1.01
					h = 0.10 if joint else clampf(0.55 + blotch * 2.5 + grain * 1.8, 0.0, 1.0)
					ro = 0.92 if joint else clampf(0.62 - blotch * 2.0, 0.40, 0.86)

				"drywall":
					var stipple := rng.randf_range(-0.025, 0.025)
					var band := sin(float(y) * 0.12) * 0.012
					var v := clampf(0.96 + stipple + band, 0.85, 1.0)
					r = v
					g = v
					b = v
					h = clampf(0.5 + stipple * 5.0, 0.0, 1.0)
					ro = 0.86

				"ceiling_tiles":
					var tx := x % 64
					var ty := y % 64
					var bar := tx < 3 or ty < 3
					var pin := (not bar) and (rng.randi() % 24 == 0)
					var v := 0.72 if bar else (0.78 if pin else clampf(0.95 + rng.randf_range(-0.02, 0.02), 0.85, 1.0))
					r = v
					g = v
					b = v
					h = 0.85 if bar else (0.20 if pin else 0.56)
					ro = 0.45 if bar else 0.92

				"corrugated":
					var rib := sin(float(x) * TAU / 16.0)
					var v := clampf(0.90 + rib * 0.08 + rng.randf_range(-0.015, 0.015), 0.72, 1.0)
					r = v
					g = v
					b = v
					h = clampf(0.5 + rib * 0.44, 0.0, 1.0)
					ro = clampf(0.52 - rib * 0.08, 0.35, 0.70)

				"wood_grain":
					var ring := sin(float(y) * 0.28 + sin(float(x) * 0.06) * 2.2) * 0.065
					var streak := rng.randf_range(-0.02, 0.02)
					var v := clampf(0.93 + ring + streak, 0.74, 1.0)
					r = v
					g = v * 0.97
					b = v * 0.93
					h = clampf(0.52 + ring * 4.0 + streak * 2.0, 0.0, 1.0)
					ro = clampf(0.58 - ring * 1.5, 0.38, 0.78)

				"fabric_weave":
					var warp := sin(float(x) * PI * 0.5) * 0.05
					var weft := sin(float(y) * PI * 0.5) * 0.05
					var w := warp if ((x / 2 + y / 2) % 2 == 0) else weft
					var v := clampf(0.94 + w + rng.randf_range(-0.025, 0.025), 0.76, 1.0)
					r = v
					g = v
					b = v
					h = clampf(0.5 + w * 6.0, 0.0, 1.0)
					ro = 0.94

				"brushed_metal":
					var line_n := sin(float(y) * 1.7 + float(x) * 0.04) * 0.035 + rng.randf_range(-0.02, 0.02)
					var v := clampf(0.94 + line_n, 0.80, 1.0)
					r = v
					g = v
					b = v
					h = clampf(0.5 + line_n * 3.5, 0.0, 1.0)
					ro = clampf(0.35 + line_n * 2.0, 0.18, 0.55)

				"cardboard":
					var flute := sin(float(y) * TAU / 8.0) * 0.035
					var tape: bool = absi(x - 64) < 7
					var fiber := rng.randf_range(-0.035, 0.035)
					var v := clampf((1.02 if tape else 0.92) + flute + fiber, 0.72, 1.0)
					r = v
					g = v * (0.98 if tape else 0.94)
					b = v * (0.86 if tape else 0.84)
					h = 0.74 if tape else clampf(0.50 + flute * 5.0 + fiber * 1.5, 0.0, 1.0)
					ro = 0.42 if tape else 0.90

				"foliage":
					var midrib: bool = absi(x - 64) < 3
					var vein := sin((float(y) - absf(float(x - 64)) * 0.85) * 0.45) * 0.07
					var v := clampf((1.06 if midrib else 0.92) + vein + rng.randf_range(-0.03, 0.03), 0.70, 1.0)
					r = v * 0.92
					g = v
					b = v * 0.88
					h = 0.82 if midrib else clampf(0.5 + vein * 4.0, 0.0, 1.0)
					ro = 0.56

			albedo[idx4] = clampi(int(r * 255.0), 0, 255)
			albedo[idx4 + 1] = clampi(int(g * 255.0), 0, 255)
			albedo[idx4 + 2] = clampi(int(b * 255.0), 0, 255)
			albedo[idx4 + 3] = 255
			height[idx1] = clampi(int(h * 255.0), 0, 255)
			rough[idx1] = clampi(int(ro * 255.0), 0, 255)

	var alb_img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, albedo)
	alb_img.generate_mipmaps()
	var rgh_img := Image.create_from_data(sz, sz, false, Image.FORMAT_L8, rough)
	rgh_img.generate_mipmaps()

	var pack := {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": _height_bytes_to_normal(height, sz, 2.2),
		"roughness": ImageTexture.create_from_image(rgh_img),
	}
	_tex_cache[pack_id] = pack
	return pack


static func _height_bytes_to_normal(height: PackedByteArray, sz: int, strength: float) -> ImageTexture:
	var ndata := PackedByteArray()
	ndata.resize(sz * sz * 3)
	var mask := sz - 1 # sz is power-of-two (128)
	for y in range(sz):
		var ym := (y - 1) & mask
		var yp := (y + 1) & mask
		for x in range(sz):
			var xm := (x - 1) & mask
			var xp := (x + 1) & mask
			var hl := float(height[y * sz + xm]) / 255.0
			var hr := float(height[y * sz + xp]) / 255.0
			var hu := float(height[ym * sz + x]) / 255.0
			var hd := float(height[yp * sz + x]) / 255.0
			var dx := (hl - hr) * strength
			var dy := (hu - hd) * strength
			var n := Vector3(dx, dy, 1.0).normalized()
			var idx3 := (y * sz + x) * 3
			ndata[idx3] = clampi(int((n.x * 0.5 + 0.5) * 255.0), 0, 255)
			ndata[idx3 + 1] = clampi(int((n.y * 0.5 + 0.5) * 255.0), 0, 255)
			ndata[idx3 + 2] = clampi(int((n.z * 0.5 + 0.5) * 255.0), 0, 255)
	var nimg := Image.create_from_data(sz, sz, false, Image.FORMAT_RGB8, ndata)
	nimg.generate_mipmaps()
	return ImageTexture.create_from_image(nimg)
