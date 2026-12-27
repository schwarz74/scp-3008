class_name UITheme
extends RefCounted
## Shared Scandinavian-Store x SCP-Dossier UI theme, glassmorphic cards,
## button presets, and crisp procedural HUD vector icons.

const COL_BG_DARK := Color(0.038, 0.058, 0.105, 0.94)
const COL_PANEL := Color(0.062, 0.095, 0.162, 0.93)
const COL_GLASS := Color(0.052, 0.082, 0.142, 0.84)
const COL_CARD := Color(0.092, 0.138, 0.228, 0.94)
const COL_CARD_HOVER := Color(0.125, 0.190, 0.310, 0.98)
const COL_BORDER := Color(0.22, 0.34, 0.54, 0.78)
const COL_IKEA_BLUE := Color(0.0, 0.345, 0.64, 1.0)
const COL_IKEA_YELLOW := Color(1.0, 0.855, 0.10, 1.0)
const COL_DANGER := Color(0.94, 0.25, 0.24, 1.0)
const COL_SUCCESS := Color(0.22, 0.86, 0.52, 1.0)
const COL_TEXT := Color(0.94, 0.96, 0.99, 1.0)
const COL_MUTED := Color(0.64, 0.72, 0.84, 1.0)

static var _hud_icon_cache: Dictionary = {}


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	# Frosted glass modal/HUD panels with soft depth shadow
	var panel_sb := _box_style(COL_PANEL, COL_BORDER, 1, 12, 16, 14)
	panel_sb.border_width_top = 2
	panel_sb.border_color = Color(0.28, 0.42, 0.66, 0.82)
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	panel_sb.shadow_size = 14
	panel_sb.shadow_offset = Vector2(0, 6)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)
	theme.set_stylebox("panel", "Panel", panel_sb)

	# Sleek tactile buttons
	var btn_normal := _box_style(Color(0.10, 0.165, 0.285, 0.96), Color(0.26, 0.40, 0.64, 0.85), 1, 8, 14, 9)
	btn_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	btn_normal.shadow_size = 4
	btn_normal.shadow_offset = Vector2(0, 2)

	var btn_hover := _box_style(Color(0.05, 0.33, 0.66, 1.0), COL_IKEA_YELLOW, 2, 8, 14, 9)
	btn_hover.shadow_color = Color(1.0, 0.85, 0.10, 0.18)
	btn_hover.shadow_size = 8

	var btn_pressed := _box_style(Color(0.03, 0.21, 0.46, 1.0), COL_IKEA_YELLOW, 2, 8, 14, 9)
	var btn_disabled := _box_style(Color(0.09, 0.11, 0.16, 0.65), Color(0.20, 0.24, 0.30, 0.55), 1, 8, 14, 9)

	for cls in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", cls, btn_normal)
		theme.set_stylebox("hover", cls, btn_hover)
		theme.set_stylebox("pressed", cls, btn_pressed)
		theme.set_stylebox("focus", cls, btn_hover)
		theme.set_stylebox("disabled", cls, btn_disabled)
		theme.set_color("font_color", cls, COL_TEXT)
		theme.set_color("font_hover_color", cls, COL_IKEA_YELLOW)
		theme.set_color("font_pressed_color", cls, Color.WHITE)
		theme.set_color("font_disabled_color", cls, Color(0.45, 0.50, 0.58))

	# Clean modern TabContainer
	var tab_panel := _box_style(Color(0.05, 0.08, 0.14, 0.94), Color(0.22, 0.34, 0.52, 0.80), 1, 10, 12, 12)
	theme.set_stylebox("panel", "TabContainer", tab_panel)

	var tab_sel := _box_style(COL_IKEA_BLUE, COL_IKEA_YELLOW, 0, 8, 16, 9)
	tab_sel.border_width_bottom = 3
	tab_sel.corner_radius_bottom_left = 0
	tab_sel.corner_radius_bottom_right = 0
	theme.set_stylebox("tab_selected", "TabContainer", tab_sel)

	var tab_unsel := _box_style(Color(0.08, 0.125, 0.21, 0.88), Color(0.18, 0.28, 0.42, 0.65), 1, 8, 16, 8)
	tab_unsel.corner_radius_bottom_left = 0
	tab_unsel.corner_radius_bottom_right = 0
	theme.set_stylebox("tab_unselected", "TabContainer", tab_unsel)

	var tab_hov := _box_style(Color(0.12, 0.21, 0.36, 0.95), COL_IKEA_YELLOW, 1, 8, 16, 8)
	tab_hov.corner_radius_bottom_left = 0
	tab_hov.corner_radius_bottom_right = 0
	theme.set_stylebox("tab_hovered", "TabContainer", tab_hov)
	theme.set_color("font_selected_color", "TabContainer", COL_IKEA_YELLOW)
	theme.set_color("font_unselected_color", "TabContainer", COL_MUTED)
	theme.set_color("font_hovered_color", "TabContainer", COL_TEXT)

	# Inputs & Sliders
	var line_sb := _box_style(Color(0.035, 0.06, 0.11, 0.96), Color(0.28, 0.44, 0.68, 0.9), 1, 7, 12, 8)
	var line_focus := _box_style(Color(0.04, 0.075, 0.14, 1.0), COL_IKEA_YELLOW, 2, 7, 12, 8)
	theme.set_stylebox("normal", "LineEdit", line_sb)
	theme.set_stylebox("focus", "LineEdit", line_focus)
	theme.set_color("font_color", "LineEdit", COL_TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", Color(0.48, 0.56, 0.68))

	var slider_bg := _box_style(Color(0.04, 0.07, 0.12, 0.95), Color(0.24, 0.35, 0.52, 0.8), 1, 4, 0, 4)
	var slider_fill := _box_style(COL_IKEA_YELLOW, COL_IKEA_YELLOW, 0, 4, 0, 4)
	theme.set_stylebox("slider", "HSlider", slider_bg)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box_style(Color(1.0, 0.92, 0.36), COL_IKEA_YELLOW, 0, 4, 0, 4))

	# Progress Bars
	var pb_bg := _box_style(Color(0.03, 0.05, 0.09, 0.92), Color(0.20, 0.30, 0.45, 0.72), 1, 6, 0, 0)
	var pb_fill := _box_style(COL_IKEA_YELLOW, COL_IKEA_YELLOW, 0, 5, 0, 0)
	theme.set_stylebox("background", "ProgressBar", pb_bg)
	theme.set_stylebox("fill", "ProgressBar", pb_fill)

	# Scrollbar styling
	var scroll_bg := _box_style(Color(0.03, 0.05, 0.09, 0.6), Color(0, 0, 0, 0), 0, 4, 2, 2)
	var scroll_grab := _box_style(Color(0.24, 0.38, 0.60, 0.85), Color(0, 0, 0, 0), 0, 4, 2, 2)
	var scroll_grab_hov := _box_style(COL_IKEA_YELLOW, Color(0, 0, 0, 0), 0, 4, 2, 2)
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)
	theme.set_stylebox("grabber", "VScrollBar", scroll_grab)
	theme.set_stylebox("grabber_highlight", "VScrollBar", scroll_grab_hov)
	theme.set_stylebox("grabber_pressed", "VScrollBar", scroll_grab_hov)

	# CheckBox
	theme.set_color("font_color", "CheckBox", COL_TEXT)
	theme.set_color("font_hover_color", "CheckBox", COL_IKEA_YELLOW)
	theme.set_color("font_pressed_color", "CheckBox", COL_IKEA_YELLOW)

	theme.set_color("font_color", "Label", COL_TEXT)
	return theme


static func make_glass_panel(border_color: Color = COL_BORDER, radius: int = 10, pad_h: int = 12, pad_v: int = 9) -> StyleBoxFlat:
	var sb := _box_style(COL_GLASS, border_color, 1, radius, pad_h, pad_v)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_card_style(border_color: Color = COL_BORDER, bg_color: Color = COL_CARD, radius: int = 8) -> StyleBoxFlat:
	var sb := _box_style(bg_color, border_color, 1, radius, 10, 8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_accent_card_style(accent_color: Color, bg_color: Color = COL_GLASS) -> StyleBoxFlat:
	var sb := _box_style(bg_color, Color(accent_color.r, accent_color.g, accent_color.b, 0.55), 1, 8, 12, 8)
	sb.border_width_left = 4
	sb.border_color = accent_color
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_pill_style(bg_color: Color, border_color: Color = Color(1, 1, 1, 0.15)) -> StyleBoxFlat:
	return _box_style(bg_color, border_color, 1, 12, 10, 3)


static func make_bar_style(fill_color: Color) -> StyleBoxFlat:
	var sb := _box_style(fill_color, fill_color.lightened(0.25), 0, 5, 0, 0)
	sb.border_width_top = 1
	return sb


static func apply_primary_button(btn: Button) -> void:
	var norm := _box_style(COL_IKEA_YELLOW, Color(1.0, 0.94, 0.45), 1, 8, 16, 10)
	norm.shadow_color = Color(1.0, 0.85, 0.10, 0.25)
	norm.shadow_size = 10
	norm.shadow_offset = Vector2(0, 3)
	var hov := _box_style(Color(1.0, 0.91, 0.28), Color.WHITE, 2, 8, 16, 10)
	var prs := _box_style(Color(0.86, 0.72, 0.06), COL_IKEA_YELLOW, 2, 8, 16, 10)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_color_override("font_color", Color(0.04, 0.08, 0.16))
	btn.add_theme_color_override("font_hover_color", Color(0.02, 0.05, 0.12))
	btn.add_theme_color_override("font_pressed_color", Color(0.02, 0.05, 0.12))


static func apply_danger_button(btn: Button) -> void:
	var norm := _box_style(Color(0.32, 0.09, 0.10, 0.92), Color(0.82, 0.26, 0.26, 0.85), 1, 8, 14, 9)
	var hov := _box_style(Color(0.68, 0.16, 0.16, 1.0), Color(1.0, 0.48, 0.45), 2, 8, 14, 9)
	var prs := _box_style(Color(0.48, 0.10, 0.10, 1.0), Color(1.0, 0.42, 0.40), 2, 8, 14, 9)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.86))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)


static func make_divider(color: Color = Color(0.32, 0.46, 0.68, 0.35)) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


static func get_hud_icon(kind: String) -> ImageTexture:
	if _hud_icon_cache.has(kind):
		return _hud_icon_cache[kind]

	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	match kind:
		"health":
			var col := Color(0.95, 0.28, 0.28)
			for y in range(sz):
				for x in range(sz):
					var nx := (float(x) - 15.5) / 11.0
					var ny := -(float(y) - 16.5) / 11.0
					# Classic smooth heart implicit equation
					var a := nx * nx + ny * ny - 0.72
					if a * a * a - nx * nx * ny * ny * ny <= 0.0:
						img.set_pixel(x, y, col)
		"hunger":
			# Warm Swedish meatball bowl / drumstick icon
			var col := Color(0.96, 0.62, 0.22)
			var hi := Color(1.0, 0.82, 0.52)
			for y in range(sz):
				for x in range(sz):
					var d1 := Vector2(x - 12, y - 13).length()
					var d2 := Vector2(x - 20, y - 13).length()
					var d3 := Vector2(x - 16, y - 9).length()
					if d1 < 5.0 or d2 < 5.0 or d3 < 4.5:
						img.set_pixel(x, y, hi if y < 12 else col)
					# Bowl arc below
					var bx := (float(x) - 16.0) / 12.0
					var by := (float(y) - 16.0) / 10.0
					if y >= 16 and bx * bx + by * by <= 1.0:
						img.set_pixel(x, y, Color(0.92, 0.92, 0.96))
		"thirst":
			# Crisp water droplet
			var col := Color(0.28, 0.74, 0.98)
			var hi := Color(0.75, 0.94, 1.0)
			for y in range(4, 29):
				var t := float(y - 4) / 24.0
				var half_w := sin(pow(t, 0.72) * PI) * 9.5
				if y > 20:
					var dy := float(y - 20) / 8.5
					half_w = sqrt(maxf(0.0, 1.0 - dy * dy)) * 8.8
				for x in range(sz):
					if absf(float(x) - 16.0) <= half_w:
						var is_hi := x < 14 and y > 13 and y < 22 and absf(float(x) - 12.0) < 2.2
						img.set_pixel(x, y, hi if is_hi else col)
		"stamina":
			# Crisp lightning bolt
			var col := Color(0.32, 0.92, 0.50)
			for y in range(3, 29):
				for x in range(sz):
					var in_top := y < 17 and x >= int(19 - (y - 3) * 0.78) and x <= int(23 - (y - 3) * 0.42)
					var in_bot := y >= 14 and x >= int(14 - (y - 14) * 0.25) and x <= int(24 - (y - 14) * 0.85)
					if in_top or in_bot:
						img.set_pixel(x, y, col)
		"noise":
			# Speaker + acoustic wave arcs
			var col := COL_IKEA_YELLOW
			for y in range(sz):
				for x in range(sz):
					if x >= 5 and x <= 10 and y >= 12 and y <= 20:
						img.set_pixel(x, y, col)
					elif x > 10 and x <= 16:
						var span := 4.0 + float(x - 10) * 1.15
						if absf(float(y) - 16.0) <= span:
							img.set_pixel(x, y, col)
					elif x > 17:
						var r := Vector2(x - 16, y - 16).length()
						if (absf(r - 5.5) < 1.3 or absf(r - 9.8) < 1.3) and absf(float(y) - 16.0) < r * 0.78:
							img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_hud_icon_cache[kind] = tex
	return tex


static func _box_style(bg: Color, border: Color, border_w: int, radius: int, pad_h: int = 10, pad_v: int = 7) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb
