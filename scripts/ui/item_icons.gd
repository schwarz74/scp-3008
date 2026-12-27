class_name ItemIcons
extends RefCounted
## Cached texture loader for all 128x128 illustrated item & structure icons.

static var _item_cache: Dictionary = {}
static var _struct_cache: Dictionary = {}


static func get_item_icon(item_id: String) -> Texture2D:
	if _item_cache.has(item_id):
		return _item_cache[item_id]
	var path := "res://assets/icons/items/%s.png" % item_id
	var tex := _load_tex(path, ItemDB.get_item(item_id).get("color", Color(0.5, 0.6, 0.7)))
	_item_cache[item_id] = tex
	return tex


static func get_structure_icon(structure_id: String) -> Texture2D:
	if _struct_cache.has(structure_id):
		return _struct_cache[structure_id]
	var path := "res://assets/icons/structures/%s.png" % structure_id
	var tex := _load_tex(path, ItemDB.get_structure(structure_id).get("color", Color(0.6, 0.5, 0.4)))
	_struct_cache[structure_id] = tex
	return tex


static func _load_tex(path: String, fallback_col: Color) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path) as Texture2D
		if loaded != null:
			return loaded
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	# Clean rounded color swatch fallback
	var fb := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	fb.fill(Color(0, 0, 0, 0))
	for y in range(8, 56):
		for x in range(8, 56):
			fb.set_pixel(x, y, fallback_col)
	return ImageTexture.create_from_image(fb)
