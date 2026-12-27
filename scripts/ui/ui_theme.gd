class_name UITheme
extends RefCounted
## Shared IKEA-horror / SCP-dossier UI styling helpers.

const COL_BG_DARK := Color(0.055, 0.085, 0.145, 0.94)
const COL_PANEL := Color(0.085, 0.13, 0.215, 0.95)
const COL_CARD := Color(0.11, 0.165, 0.265, 0.95)
const COL_IKEA_BLUE := Color(0.05, 0.30, 0.68, 1.0)
const COL_IKEA_YELLOW := Color(0.98, 0.84, 0.14, 1.0)
const COL_DANGER := Color(0.92, 0.24, 0.22, 1.0)
const COL_SUCCESS := Color(0.24, 0.86, 0.48, 1.0)
const COL_TEXT := Color(0.92, 0.94, 0.98, 1.0)
const COL_MUTED := Color(0.66, 0.72, 0.82, 1.0)


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	var panel_sb := _box_style(COL_PANEL, Color(0.24, 0.36, 0.56, 0.9), 2, 8)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)
	theme.set_stylebox("panel", "Panel", panel_sb)

	var btn_normal := _box_style(Color(0.12, 0.20, 0.34, 0.96), Color(0.26, 0.40, 0.65), 1, 6)
	var btn_hover := _box_style(COL_IKEA_BLUE, COL_IKEA_YELLOW, 2, 6)
	var btn_pressed := _box_style(Color(0.03, 0.20, 0.48), COL_IKEA_YELLOW, 2, 6)
	var btn_disabled := _box_style(Color(0.12, 0.14, 0.18, 0.7), Color(0.22, 0.25, 0.30), 1, 6)

	for cls in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", cls, btn_normal)
		theme.set_stylebox("hover", cls, btn_hover)
		theme.set_stylebox("pressed", cls, btn_pressed)
		theme.set_stylebox("disabled", cls, btn_disabled)
		theme.set_color("font_color", cls, COL_TEXT)
		theme.set_color("font_hover_color", cls, COL_IKEA_YELLOW)
		theme.set_color("font_disabled_color", cls, Color(0.45, 0.48, 0.54))

	var tab_panel := _box_style(Color(0.07, 0.11, 0.18, 0.96), Color(0.24, 0.36, 0.56), 1, 6)
	theme.set_stylebox("panel", "TabContainer", tab_panel)
	theme.set_stylebox("tab_selected", "TabContainer", _box_style(COL_IKEA_BLUE, COL_IKEA_YELLOW, 2, 4))
	theme.set_stylebox("tab_unselected", "TabContainer", _box_style(Color(0.10, 0.15, 0.24), Color(0.20, 0.30, 0.45), 1, 4))
	theme.set_stylebox("tab_hovered", "TabContainer", _box_style(Color(0.14, 0.24, 0.42), COL_IKEA_YELLOW, 1, 4))
	theme.set_color("font_selected_color", "TabContainer", COL_IKEA_YELLOW)
	theme.set_color("font_unselected_color", "TabContainer", COL_MUTED)

	var line_sb := _box_style(Color(0.05, 0.08, 0.14), Color(0.30, 0.46, 0.70), 1, 5)
	theme.set_stylebox("normal", "LineEdit", line_sb)
	theme.set_color("font_color", "LineEdit", COL_TEXT)

	var pb_bg := _box_style(Color(0.04, 0.06, 0.10, 0.9), Color(0.22, 0.30, 0.44), 1, 4)
	var pb_fill := _box_style(COL_IKEA_YELLOW, COL_IKEA_YELLOW, 0, 4)
	theme.set_stylebox("background", "ProgressBar", pb_bg)
	theme.set_stylebox("fill", "ProgressBar", pb_fill)

	theme.set_color("font_color", "Label", COL_TEXT)
	return theme


static func make_card_style(border_color: Color = Color(0.24, 0.36, 0.56)) -> StyleBoxFlat:
	return _box_style(COL_CARD, border_color, 1, 6)


static func make_bar_style(fill_color: Color) -> StyleBoxFlat:
	return _box_style(fill_color, fill_color, 0, 3)


static func _box_style(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb
