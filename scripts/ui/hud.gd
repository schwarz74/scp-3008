class_name GameHUD
extends Control
## First-person survival HUD:
## - Frosted glass Day/Night clock pill, IKEA biome banner, Audio mood badge
## - Icon-driven Health, Hunger, Thirst, Stamina & Acoustic Noise bars with live numbers
## - Dynamic custom-drawn reticle crosshair & contextual Interaction card with HP bar
## - 9-Slot visual Hotbar dock + Build Mode banner
## - Directional crimson damage vignette shader + low-health heartbeat border
## - Exit Beacon signal bearing strip, Stage 3 Holdout bar, cinematic Subtitles & Toast cards

class ReticleControl extends Control:
	var reticle_color: Color = Color(0.96, 0.98, 1.0, 0.88)
	var spread: float = 5.0

	func _draw() -> void:
		var c := size * 0.5
		var gap := spread
		var length := 5.0
		var shadow := Color(0.0, 0.0, 0.0, 0.72)
		# Dark outline for visibility on bright tiles AND dark warehouse shadows
		draw_circle(c, 2.6, shadow)
		draw_line(c + Vector2(-gap - length, 0), c + Vector2(-gap, 0), shadow, 3.2)
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + length, 0), shadow, 3.2)
		draw_line(c + Vector2(0, -gap - length), c + Vector2(0, -gap), shadow, 3.2)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + length), shadow, 3.2)
		# Foreground reticle ticks + center dot
		draw_circle(c, 1.6, reticle_color)
		draw_line(c + Vector2(-gap - length, 0), c + Vector2(-gap, 0), reticle_color, 1.5)
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + length, 0), reticle_color, 1.5)
		draw_line(c + Vector2(0, -gap - length), c + Vector2(0, -gap), reticle_color, 1.5)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + length), reticle_color, 1.5)

var world_ref: GameWorld = null
var player_ref: PlayerController = null

var _phase_dot: ColorRect
var _phase_lbl: Label
var _biome_lbl: Label
var _music_lbl: Label

var _hp_bar: ProgressBar
var _hp_val_lbl: Label
var _hunger_bar: ProgressBar
var _hunger_val_lbl: Label
var _thirst_bar: ProgressBar
var _thirst_val_lbl: Label
var _stamina_bar: ProgressBar
var _stamina_val_lbl: Label
var _noise_container: HBoxContainer
var _noise_bar: ProgressBar
var _noise_val_lbl: Label
var _status_badges_box: HFlowContainer

var _reticle: ReticleControl

var _prompt_panel: PanelContainer
var _prompt_title: Label
var _prompt_sub: Label
var _prompt_hp_bar: ProgressBar

var _beacon_panel: PanelContainer
var _beacon_lbl: Label
var _beacon_bar: ProgressBar
var _beacon_fade: float = 0.0

var _holdout_panel: PanelContainer
var _holdout_lbl: Label
var _holdout_bar: ProgressBar

var _build_banner: PanelContainer
var _build_lbl: Label
var _build_strip_row: HBoxContainer
var _build_strip_tiles: Dictionary = {} # structure_id -> PanelContainer

var _hotbar_cards: Array[PanelContainer] = []
var _hotbar_icons: Array[TextureRect] = []
var _hotbar_qty_labels: Array[Label] = []
var _hotbar_dur_bars: Array[ProgressBar] = []
var _hotbar_active_lbl: Label

var _subtitle_panel: PanelContainer
var _subtitle_speaker_pill: PanelContainer
var _subtitle_speaker_lbl: Label
var _subtitle_lbl: Label
var _subtitle_timer: float = 0.0

var _notif_box: VBoxContainer
var _controls_hint: Label

var _damage_overlay: ColorRect
var _damage_mat: ShaderMaterial
var _damage_flash: float = 0.0
var _damage_dir_fade: float = 0.0
var _damage_dir_angle: float = 0.0
var _low_hp_ratio: float = 0.0
var _hp_flash_timer: float = 0.0
var _damage_popup_lbl: Label
var _last_badges_hash: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.build_theme()
	_build_ui()
	_connect_events()


func bind_world(p_world: GameWorld) -> void:
	world_ref = p_world
	player_ref = p_world.player
	_refresh_hotbar()
	_refresh_controls_hint()


func _process(delta: float) -> void:
	if not visible or world_ref == null:
		return

	if world_ref.day_night:
		var rem := int(world_ref.day_night.get_remaining_phase_seconds())
		_phase_lbl.text = "%s  •  %d:%02d" % [world_ref.day_night.get_phase_label(), rem / 60, rem % 60]
		var is_danger := world_ref.day_night.is_night or world_ref.day_night.holdout_alarm_mode
		var phase_col := UITheme.COL_DANGER if is_danger else UITheme.COL_IKEA_YELLOW
		_phase_lbl.add_theme_color_override("font_color", phase_col)
		if _phase_dot:
			var pulse := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.005)) if is_danger else 1.0
			_phase_dot.color = Color(phase_col.r, phase_col.g, phase_col.b, pulse)

	_biome_lbl.text = world_ref.get_current_biome_name()
	_music_lbl.text = "♪  %s" % AudioManager.get_current_music_scene().replace("_", " ").capitalize()

	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			_subtitle_panel.visible = false

	if _beacon_fade > 0.0:
		_beacon_fade -= delta
		if _beacon_fade <= 0.0:
			_beacon_panel.visible = false

	if _damage_flash > 0.0:
		_damage_flash = maxf(0.0, _damage_flash - delta * 1.9)
	if _damage_dir_fade > 0.0:
		_damage_dir_fade = maxf(0.0, _damage_dir_fade - delta * 1.15)
	if _damage_mat:
		_damage_mat.set_shader_parameter("flash_intensity", _damage_flash)
		_damage_mat.set_shader_parameter("low_hp_intensity", _low_hp_ratio)
		_damage_mat.set_shader_parameter("dir_intensity", _damage_dir_fade)
		_damage_mat.set_shader_parameter("dir_angle", _damage_dir_angle)

	if _hp_flash_timer > 0.0:
		_hp_flash_timer = maxf(0.0, _hp_flash_timer - delta * 3.5)
		var fill_col := Color(0.90, 0.24, 0.25).lerp(Color(1.0, 0.88, 0.88), _hp_flash_timer)
		_hp_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(fill_col))


func _connect_events() -> void:
	GameEvents.player_stats_changed.connect(func(stats: Dictionary) -> void:
		var hp_val := float(stats.get("health", 100.0))
		var hu_val := float(stats.get("hunger", 100.0))
		var th_val := float(stats.get("thirst", 100.0))
		var st_val := float(stats.get("stamina", 100.0))

		_hp_bar.value = hp_val
		_hp_val_lbl.text = "%d" % int(round(hp_val))
		_low_hp_ratio = clampf((38.0 - hp_val) / 38.0, 0.0, 1.0)

		_hunger_bar.value = hu_val
		_hunger_val_lbl.text = "%d" % int(round(hu_val))
		_thirst_bar.value = th_val
		_thirst_val_lbl.text = "%d" % int(round(th_val))
		_stamina_bar.value = st_val
		_stamina_val_lbl.text = "%d" % int(round(st_val))

		var badges: Array[Dictionary] = []
		if bool(stats.get("is_hidden", false)):
			badges.append({"t": "HIDDEN", "c": UITheme.COL_SUCCESS})
		elif bool(stats.get("is_crouching", false)):
			badges.append({"t": "CROUCH", "c": Color(0.55, 0.82, 1.0)})
		if bool(stats.get("disguise_active", false)):
			badges.append({"t": "DISGUISED", "c": UITheme.COL_IKEA_YELLOW})
		if bool(stats.get("flashlight_on", false)):
			badges.append({"t": "LIGHT ON", "c": Color(1.0, 0.94, 0.65)})
		if bool(stats.get("beacon_active", false)):
			badges.append({"t": "BEACON", "c": UITheme.COL_SUCCESS})

		var h := hash(badges)
		if h != _last_badges_hash:
			_last_badges_hash = h
			_rebuild_status_pills(badges)
	)

	GameEvents.player_noise_level_changed.connect(func(ratio: float) -> void:
		_noise_container.visible = SettingsManager.show_noise_meter
		_noise_bar.value = ratio * 100.0
		_noise_val_lbl.text = "%d" % int(round(ratio * 100.0))
	)

	GameEvents.interaction_prompt_changed.connect(func(prompt: Dictionary) -> void:
		if prompt.is_empty():
			_prompt_panel.visible = false
			if _reticle:
				_reticle.reticle_color = Color(0.96, 0.98, 1.0, 0.85)
				_reticle.spread = 5.0
				_reticle.queue_redraw()
			return

		var blocked := bool(prompt.get("blocked", false))
		var accent := UITheme.COL_DANGER if blocked else UITheme.COL_IKEA_YELLOW
		_prompt_panel.visible = true
		_prompt_panel.add_theme_stylebox_override("panel", UITheme.make_accent_card_style(accent))
		_prompt_title.text = str(prompt.get("title", ""))
		_prompt_sub.text = str(prompt.get("subtitle", ""))
		_prompt_title.add_theme_color_override("font_color", accent)

		var hp_ratio := float(prompt.get("hp_ratio", -1.0))
		if hp_ratio >= 0.0 and hp_ratio < 0.999:
			_prompt_hp_bar.visible = true
			_prompt_hp_bar.value = clampf(hp_ratio * 100.0, 0.0, 100.0)
		else:
			_prompt_hp_bar.visible = false

		if _reticle:
			_reticle.reticle_color = accent
			_reticle.spread = 7.5
			_reticle.queue_redraw()
	)

	GameEvents.inventory_changed.connect(_refresh_hotbar)
	GameEvents.hotbar_selection_changed.connect(func(_idx: int) -> void: _refresh_hotbar())

	GameEvents.build_mode_changed.connect(func(active: bool, st_id: String) -> void:
		_build_banner.visible = active
		if active:
			_refresh_build_strip(st_id)
	)

	GameEvents.exit_beacon_ping.connect(func(dist: float, bearing: float, strength: float) -> void:
		_beacon_panel.visible = true
		_beacon_fade = 3.2
		var dir_arrow := "↑ AHEAD"
		if bearing < -0.55:
			dir_arrow = "← TURN LEFT"
		elif bearing > 0.55:
			dir_arrow = "→ TURN RIGHT"
		if absf(bearing) > 2.2:
			dir_arrow = "↓ BEHIND YOU"
		_beacon_lbl.text = "EXIT BEACON SIGNAL: %s   (~%.0fm)" % [dir_arrow, dist]
		_beacon_bar.value = strength * 100.0
	)

	GameEvents.exit_holdout_started.connect(func(_dur: float) -> void:
		_holdout_panel.visible = true
	)
	GameEvents.exit_holdout_progress.connect(func(elapsed: float, total: float, saw_hp: float, staff_cnt: int) -> void:
		_holdout_panel.visible = true
		var rem := maxi(0, int(ceil(total - elapsed)))
		_holdout_bar.value = (elapsed / maxf(total, 1.0)) * 100.0
		_holdout_lbl.text = "BREACHING SEALED EXIT — %d:%02d REMAINING  •  Saw HP: %d%%  •  Hostile Staff: %d" % [
			rem / 60, rem % 60, int(saw_hp), staff_cnt
		]
	)
	GameEvents.exit_holdout_completed.connect(func() -> void:
		_holdout_lbl.text = "EXIT BREACHED! RUN THROUGH THE OPEN LOADING BAY DOORS!"
		_holdout_bar.value = 100.0
	)

	GameEvents.subtitle_requested.connect(func(speaker: String, text: String, dur: float) -> void:
		if not SettingsManager.show_subtitles:
			return
		_subtitle_panel.visible = true
		if speaker.is_empty():
			_subtitle_speaker_pill.visible = false
		else:
			_subtitle_speaker_pill.visible = true
			_subtitle_speaker_lbl.text = speaker.to_upper()
			var pill_col := Color(0.05, 0.30, 0.64, 0.92)
			var text_col := UITheme.COL_IKEA_YELLOW
			if speaker.contains("ALARM") or speaker.contains("3008"):
				pill_col = Color(0.62, 0.12, 0.12, 0.95)
				text_col = Color(1.0, 0.92, 0.88)
			elif speaker == "You":
				pill_col = Color(0.16, 0.24, 0.38, 0.95)
				text_col = UITheme.COL_TEXT
			_subtitle_speaker_pill.add_theme_stylebox_override("panel", UITheme.make_pill_style(pill_col, text_col))
			_subtitle_speaker_lbl.add_theme_color_override("font_color", text_col)
		_subtitle_lbl.text = text
		_subtitle_timer = dur
	)

	GameEvents.notification_requested.connect(_push_notification)
	GameEvents.keybinds_changed.connect(_refresh_controls_hint)

	GameEvents.player_damaged.connect(func(amount: float, hit_angle: float, has_direction: bool) -> void:
		_damage_flash = clampf(0.58 + amount / 32.0, 0.65, 1.0)
		_hp_flash_timer = 1.0
		if has_direction:
			_damage_dir_fade = 1.0
			_damage_dir_angle = hit_angle
		if _damage_popup_lbl:
			_damage_popup_lbl.text = "-%d HP" % maxi(1, int(round(amount)))
			_damage_popup_lbl.modulate = Color(1.0, 0.25, 0.22, 1.0)
			_damage_popup_lbl.visible = true
			var tw := create_tween()
			tw.tween_property(_damage_popup_lbl, "modulate:a", 0.0, 0.9)
			tw.tween_callback(func() -> void: _damage_popup_lbl.visible = false)
	)


func _rebuild_status_pills(badges: Array[Dictionary]) -> void:
	for c in _status_badges_box.get_children():
		c.queue_free()
	for b in badges:
		var col: Color = b["c"]
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UITheme.make_pill_style(Color(col.r, col.g, col.b, 0.18), col))
		var lbl := Label.new()
		lbl.text = str(b["t"])
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", col)
		pill.add_child(lbl)
		_status_badges_box.add_child(pill)


func _refresh_build_strip(selected_id: String) -> void:
	var st := ItemDB.get_structure(selected_id)
	var costs: Array[String] = []
	for k in st.get("cost", {}):
		var have := player_ref.inventory.get_count(str(k)) if player_ref else 0
		costs.append("%s %d/%d" % [str(ItemDB.get_item(str(k)).get("name", k)), have, int(st["cost"][k])])
	_build_lbl.text = "%s (HP %.0f)  •  Cost: %s  •  [LMB] Place  |  [Scroll] Switch  |  [B] Build Menu  |  [R] Rotate  |  [RMB] Exit" % [
		str(st.get("name", selected_id)),
		float(st.get("max_hp", 100.0)),
		", ".join(costs),
	]
	for sid in _build_strip_tiles:
		var tile: PanelContainer = _build_strip_tiles[sid]
		var is_sel := (str(sid) == selected_id)
		var afford := player_ref != null and player_ref.inventory != null and player_ref.inventory.can_build(str(sid))
		var bcol := UITheme.COL_IKEA_YELLOW if is_sel else (UITheme.COL_SUCCESS if afford else Color(0.22, 0.30, 0.44, 0.65))
		var bgc := Color(0.14, 0.24, 0.42, 0.96) if is_sel else Color(0.05, 0.08, 0.14, 0.85)
		var sb := UITheme.make_card_style(bcol, bgc, 7)
		sb.set_border_width_all(2 if is_sel else 1)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		tile.add_theme_stylebox_override("panel", sb)
		tile.modulate = Color.WHITE if (is_sel or afford) else Color(0.62, 0.66, 0.72, 0.75)


func _refresh_hotbar() -> void:
	if player_ref == null or player_ref.inventory == null:
		return
	var inv := player_ref.inventory
	if _build_banner and _build_banner.visible:
		_refresh_build_strip(player_ref.get_selected_structure_id())
	var active_name := "Bare Hands"
	for i in range(PlayerInventory.HOTBAR_SIZE):
		var item_id := inv.hotbar[i]
		var is_sel := (i == inv.active_slot)
		var border_c := UITheme.COL_IKEA_YELLOW if is_sel else Color(0.24, 0.35, 0.52, 0.72)
		var bg_c := Color(0.11, 0.20, 0.36, 0.96) if is_sel else Color(0.06, 0.095, 0.16, 0.86)
		var sb := UITheme.make_card_style(border_c, bg_c, 8)
		sb.set_border_width_all(2 if is_sel else 1)
		sb.content_margin_left = 5
		sb.content_margin_right = 5
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		_hotbar_cards[i].add_theme_stylebox_override("panel", sb)

		if item_id.is_empty() or not inv.has_item(item_id):
			_hotbar_icons[i].texture = null
			_hotbar_qty_labels[i].text = ""
			_hotbar_dur_bars[i].visible = false
		else:
			var def := ItemDB.get_item(item_id)
			if is_sel:
				active_name = str(def.get("name", item_id))
			_hotbar_icons[i].texture = ItemIcons.get_item_icon(item_id)
			var qty := inv.get_count(item_id)
			_hotbar_qty_labels[i].text = ("x%d" % qty) if qty > 1 else ""
			if int(def.get("durability", -1)) > 0:
				var dur_ratio := inv.get_tool_durability_ratio(item_id)
				_hotbar_dur_bars[i].visible = true
				_hotbar_dur_bars[i].value = dur_ratio * 100.0
				var bar_col := UITheme.COL_SUCCESS if dur_ratio > 0.4 else (UITheme.COL_IKEA_YELLOW if dur_ratio > 0.2 else UITheme.COL_DANGER)
				_hotbar_dur_bars[i].add_theme_stylebox_override("fill", UITheme.make_bar_style(bar_col))
			else:
				_hotbar_dur_bars[i].visible = false

	if _hotbar_active_lbl:
		_hotbar_active_lbl.text = active_name


func _refresh_controls_hint() -> void:
	_controls_hint.text = "[%s] Pack & Craft   •   [%s] Build Menu   •   [%s] Light/Beacon   •   [%s] Quick Save   •   [%s] Pause" % [
		SettingsManager.get_binding_display_name("inventory"),
		SettingsManager.get_binding_display_name("build_mode"),
		SettingsManager.get_binding_display_name("toggle_beacon"),
		SettingsManager.get_binding_display_name("quick_save"),
		SettingsManager.get_binding_display_name("pause_menu"),
	]


func _push_notification(text: String, category: String) -> void:
	var accent := UITheme.COL_IKEA_BLUE
	var text_col := UITheme.COL_TEXT
	match category:
		"warning":
			accent = UITheme.COL_DANGER
			text_col = Color(1.0, 0.86, 0.84)
		"success":
			accent = UITheme.COL_SUCCESS
			text_col = Color(0.86, 1.0, 0.92)
		"loot":
			accent = UITheme.COL_IKEA_YELLOW
			text_col = Color(1.0, 0.96, 0.82)

	var toast := PanelContainer.new()
	toast.add_theme_stylebox_override("panel", UITheme.make_accent_card_style(accent, Color(0.05, 0.08, 0.14, 0.88)))
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", text_col)
	toast.add_child(lbl)

	_notif_box.add_child(toast)
	if _notif_box.get_child_count() > 5:
		_notif_box.get_child(0).queue_free()

	toast.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, 0.16)
	tw.tween_interval(4.0)
	tw.tween_property(toast, "modulate:a", 0.0, 0.45)
	tw.tween_callback(toast.queue_free)


func _build_ui() -> void:
	# Full-screen directional damage vignette & low-health crimson heartbeat overlay
	_damage_overlay = ColorRect.new()
	_damage_overlay.name = "DamageVignetteOverlay"
	_damage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_overlay.color = Color(1.0, 1.0, 1.0, 1.0)
	var dmg_shader := load("res://assets/shaders/damage_vignette.gdshader") as Shader
	if dmg_shader:
		_damage_mat = ShaderMaterial.new()
		_damage_mat.shader = dmg_shader
		_damage_overlay.material = _damage_mat
	else:
		_damage_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	add_child(_damage_overlay)

	# Floating damage amount indicator near center-bottom
	_damage_popup_lbl = Label.new()
	_damage_popup_lbl.visible = false
	_damage_popup_lbl.anchor_left = 0.5
	_damage_popup_lbl.anchor_right = 0.5
	_damage_popup_lbl.anchor_top = 0.5
	_damage_popup_lbl.anchor_bottom = 0.5
	_damage_popup_lbl.offset_left = -80
	_damage_popup_lbl.offset_right = 80
	_damage_popup_lbl.offset_top = -68
	_damage_popup_lbl.offset_bottom = -34
	_damage_popup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_damage_popup_lbl.add_theme_font_size_override("font_size", 24)
	_damage_popup_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_damage_popup_lbl.add_theme_constant_override("outline_size", 5)
	add_child(_damage_popup_lbl)

	# Top-Left: Sleek Store Status Card
	var tl := PanelContainer.new()
	tl.position = Vector2(18, 18)
	tl.custom_minimum_size = Vector2(332, 86)
	tl.add_theme_stylebox_override("panel", UITheme.make_glass_panel(UITheme.COL_BORDER, 10, 14, 10))
	add_child(tl)
	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 4)
	tl.add_child(tl_vb)

	var phase_row := HBoxContainer.new()
	phase_row.add_theme_constant_override("separation", 8)
	tl_vb.add_child(phase_row)

	_phase_dot = ColorRect.new()
	_phase_dot.custom_minimum_size = Vector2(10, 10)
	_phase_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_phase_dot.color = UITheme.COL_IKEA_YELLOW
	phase_row.add_child(_phase_dot)

	_phase_lbl = Label.new()
	_phase_lbl.text = "DAY 1 — LIGHTS ON"
	_phase_lbl.add_theme_font_size_override("font_size", 16)
	_phase_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	phase_row.add_child(_phase_lbl)

	tl_vb.add_child(UITheme.make_divider())

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	tl_vb.add_child(sub_row)

	_biome_lbl = Label.new()
	_biome_lbl.text = "Living Rooms"
	_biome_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_biome_lbl.add_theme_font_size_override("font_size", 13)
	sub_row.add_child(_biome_lbl)

	_music_lbl = Label.new()
	_music_lbl.text = "♪ Peaceful Day"
	_music_lbl.add_theme_font_size_override("font_size", 11)
	_music_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	sub_row.add_child(_music_lbl)

	# Top-Center: Exit Beacon & Holdout Progress
	var tc := VBoxContainer.new()
	tc.anchor_left = 0.5
	tc.anchor_right = 0.5
	tc.offset_left = -290
	tc.offset_right = 290
	tc.offset_top = 18
	tc.add_theme_constant_override("separation", 8)
	add_child(tc)

	_holdout_panel = PanelContainer.new()
	_holdout_panel.visible = false
	_holdout_panel.add_theme_stylebox_override("panel", UITheme.make_accent_card_style(UITheme.COL_DANGER))
	tc.add_child(_holdout_panel)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 5)
	_holdout_panel.add_child(hv)
	_holdout_lbl = Label.new()
	_holdout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_holdout_lbl.add_theme_font_size_override("font_size", 14)
	_holdout_lbl.add_theme_color_override("font_color", UITheme.COL_DANGER)
	hv.add_child(_holdout_lbl)
	_holdout_bar = ProgressBar.new()
	_holdout_bar.custom_minimum_size = Vector2(0, 14)
	_holdout_bar.show_percentage = false
	_holdout_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COL_DANGER))
	hv.add_child(_holdout_bar)

	_beacon_panel = PanelContainer.new()
	_beacon_panel.visible = false
	_beacon_panel.add_theme_stylebox_override("panel", UITheme.make_accent_card_style(UITheme.COL_SUCCESS))
	tc.add_child(_beacon_panel)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_beacon_panel.add_child(bv)
	_beacon_lbl = Label.new()
	_beacon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_beacon_lbl.add_theme_font_size_override("font_size", 14)
	_beacon_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS)
	bv.add_child(_beacon_lbl)
	_beacon_bar = ProgressBar.new()
	_beacon_bar.custom_minimum_size = Vector2(0, 9)
	_beacon_bar.show_percentage = false
	_beacon_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COL_SUCCESS))
	bv.add_child(_beacon_bar)

	# Top-Right: Frosted Toast Notification Feed
	_notif_box = VBoxContainer.new()
	_notif_box.anchor_left = 1.0
	_notif_box.anchor_right = 1.0
	_notif_box.offset_left = -380
	_notif_box.offset_right = -18
	_notif_box.offset_top = 18
	_notif_box.add_theme_constant_override("separation", 6)
	add_child(_notif_box)

	# Center Custom Drawn Dynamic Crosshair Reticle
	_reticle = ReticleControl.new()
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.anchor_left = 0.5
	_reticle.anchor_right = 0.5
	_reticle.anchor_top = 0.5
	_reticle.anchor_bottom = 0.5
	_reticle.offset_left = -20
	_reticle.offset_right = 20
	_reticle.offset_top = -20
	_reticle.offset_bottom = 20
	add_child(_reticle)

	# Center-Below Interaction / Harvest Prompt Card
	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 0.5
	_prompt_panel.anchor_bottom = 0.5
	_prompt_panel.offset_left = -245
	_prompt_panel.offset_right = 245
	_prompt_panel.offset_top = 30
	_prompt_panel.offset_bottom = 118
	add_child(_prompt_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	_prompt_panel.add_child(pv)
	_prompt_title = Label.new()
	_prompt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_title.add_theme_font_size_override("font_size", 15)
	pv.add_child(_prompt_title)
	_prompt_hp_bar = ProgressBar.new()
	_prompt_hp_bar.visible = false
	_prompt_hp_bar.custom_minimum_size = Vector2(0, 7)
	_prompt_hp_bar.show_percentage = false
	_prompt_hp_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COL_IKEA_YELLOW))
	pv.add_child(_prompt_hp_bar)
	_prompt_sub = Label.new()
	_prompt_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	_prompt_sub.add_theme_font_size_override("font_size", 12)
	_prompt_sub.add_theme_color_override("font_color", UITheme.COL_MUTED)
	pv.add_child(_prompt_sub)

	# Build Mode Visual Picture Strip Banner
	_build_banner = PanelContainer.new()
	_build_banner.visible = false
	_build_banner.anchor_left = 0.5
	_build_banner.anchor_right = 0.5
	_build_banner.anchor_bottom = 1.0
	_build_banner.anchor_top = 1.0
	_build_banner.offset_left = -360
	_build_banner.offset_right = 360
	_build_banner.offset_top = -238
	_build_banner.offset_bottom = -132
	_build_banner.add_theme_stylebox_override("panel", UITheme.make_glass_panel(UITheme.COL_IKEA_YELLOW, 10, 10, 8))
	add_child(_build_banner)
	var build_vb := VBoxContainer.new()
	build_vb.add_theme_constant_override("separation", 6)
	_build_banner.add_child(build_vb)

	_build_strip_row = HBoxContainer.new()
	_build_strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_build_strip_row.add_theme_constant_override("separation", 5)
	build_vb.add_child(_build_strip_row)

	for st_id in ItemDB.get_all_structure_ids():
		var st_tile := PanelContainer.new()
		st_tile.custom_minimum_size = Vector2(56, 56)
		var st_ic := TextureRect.new()
		st_ic.texture = ItemIcons.get_structure_icon(st_id)
		st_ic.custom_minimum_size = Vector2(46, 46)
		st_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		st_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		st_tile.add_child(st_ic)
		_build_strip_row.add_child(st_tile)
		_build_strip_tiles[st_id] = st_tile

	_build_lbl = Label.new()
	_build_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_build_lbl.add_theme_font_size_override("font_size", 12)
	_build_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	build_vb.add_child(_build_lbl)

	# Cinematic Subtitles Bar with Speaker Pill (cleanly clears bottom-left vitals & hotbar)
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.visible = false
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -332
	_subtitle_panel.offset_right = 332
	_subtitle_panel.offset_top = -194
	_subtitle_panel.offset_bottom = -134
	_subtitle_panel.add_theme_stylebox_override("panel", UITheme.make_glass_panel(Color(0.32, 0.48, 0.72, 0.65), 10, 14, 8))
	add_child(_subtitle_panel)
	var sub_hb := HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.add_theme_constant_override("separation", 10)
	_subtitle_panel.add_child(sub_hb)

	_subtitle_speaker_pill = PanelContainer.new()
	_subtitle_speaker_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_hb.add_child(_subtitle_speaker_pill)
	_subtitle_speaker_lbl = Label.new()
	_subtitle_speaker_lbl.add_theme_font_size_override("font_size", 11)
	_subtitle_speaker_pill.add_child(_subtitle_speaker_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_subtitle_lbl.add_theme_font_size_override("font_size", 14)
	sub_hb.add_child(_subtitle_lbl)

	# Bottom-Left: Survival Vitals Cluster with Crisp Icons & Live Readouts
	var bl := PanelContainer.new()
	bl.anchor_top = 1.0
	bl.anchor_bottom = 1.0
	bl.offset_left = 18
	bl.offset_right = 278
	bl.offset_top = -204
	bl.offset_bottom = -18
	bl.add_theme_stylebox_override("panel", UITheme.make_glass_panel(UITheme.COL_BORDER, 10, 12, 10))
	add_child(bl)
	var bl_vb := VBoxContainer.new()
	bl_vb.add_theme_constant_override("separation", 7)
	bl.add_child(bl_vb)

	var hp_r := _add_stat_bar(bl_vb, "health", Color(0.90, 0.24, 0.25))
	_hp_bar = hp_r["bar"]
	_hp_val_lbl = hp_r["val"]

	var hu_r := _add_stat_bar(bl_vb, "hunger", Color(0.94, 0.58, 0.18))
	_hunger_bar = hu_r["bar"]
	_hunger_val_lbl = hu_r["val"]

	var th_r := _add_stat_bar(bl_vb, "thirst", Color(0.22, 0.70, 0.96))
	_thirst_bar = th_r["bar"]
	_thirst_val_lbl = th_r["val"]

	var st_r := _add_stat_bar(bl_vb, "stamina", Color(0.28, 0.86, 0.46))
	_stamina_bar = st_r["bar"]
	_stamina_val_lbl = st_r["val"]

	var ns_r := _add_stat_bar(bl_vb, "noise", UITheme.COL_IKEA_YELLOW)
	_noise_container = ns_r["row"]
	_noise_bar = ns_r["bar"]
	_noise_val_lbl = ns_r["val"]
	_noise_bar.value = 0.0
	_noise_val_lbl.text = "0"

	_status_badges_box = HFlowContainer.new()
	_status_badges_box.add_theme_constant_override("h_separation", 5)
	_status_badges_box.add_theme_constant_override("v_separation", 4)
	bl_vb.add_child(_status_badges_box)

	# Bottom-Center: Framed 9-Slot Hotbar Dock + Active Item Label + Controls Hint
	var bc := VBoxContainer.new()
	bc.anchor_left = 0.5
	bc.anchor_right = 0.5
	bc.anchor_top = 1.0
	bc.anchor_bottom = 1.0
	bc.offset_left = -352
	bc.offset_right = 352
	bc.offset_top = -124
	bc.offset_bottom = -12
	bc.add_theme_constant_override("separation", 4)
	add_child(bc)

	_hotbar_active_lbl = Label.new()
	_hotbar_active_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotbar_active_lbl.add_theme_font_size_override("font_size", 13)
	_hotbar_active_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	_hotbar_active_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_hotbar_active_lbl.add_theme_constant_override("outline_size", 3)
	bc.add_child(_hotbar_active_lbl)

	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", UITheme.make_glass_panel(UITheme.COL_BORDER, 10, 8, 6))
	bc.add_child(dock)

	var hb_row := HBoxContainer.new()
	hb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hb_row.add_theme_constant_override("separation", 5)
	dock.add_child(hb_row)

	for i in range(PlayerInventory.HOTBAR_SIZE):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(68, 66)
		var slot_vb := VBoxContainer.new()
		slot_vb.add_theme_constant_override("separation", 1)
		card.add_child(slot_vb)

		var top_r := HBoxContainer.new()
		slot_vb.add_child(top_r)

		var num_l := Label.new()
		num_l.text = "%d" % (i + 1)
		num_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		num_l.add_theme_font_size_override("font_size", 10)
		num_l.add_theme_color_override("font_color", UITheme.COL_MUTED)
		top_r.add_child(num_l)

		var qty_l := Label.new()
		qty_l.text = ""
		qty_l.add_theme_font_size_override("font_size", 10)
		qty_l.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
		top_r.add_child(qty_l)

		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(38, 38)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_vb.add_child(ic)

		var dur := ProgressBar.new()
		dur.visible = false
		dur.custom_minimum_size = Vector2(0, 4)
		dur.show_percentage = false
		slot_vb.add_child(dur)

		hb_row.add_child(card)
		_hotbar_cards.append(card)
		_hotbar_icons.append(ic)
		_hotbar_qty_labels.append(qty_l)
		_hotbar_dur_bars.append(dur)

	_controls_hint = Label.new()
	_controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_hint.add_theme_font_size_override("font_size", 11)
	_controls_hint.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92, 0.88))
	_controls_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_controls_hint.add_theme_constant_override("outline_size", 2)
	bc.add_child(_controls_hint)


func _add_stat_bar(parent: VBoxContainer, icon_kind: String, fill_col: Color) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var icon := TextureRect.new()
	icon.texture = UITheme.get_hud_icon(icon_kind)
	icon.custom_minimum_size = Vector2(18, 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(fill_col))
	row.add_child(bar)

	var val := Label.new()
	val.text = "100"
	val.custom_minimum_size = Vector2(30, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 12)
	val.add_theme_color_override("font_color", UITheme.COL_TEXT)
	row.add_child(val)

	parent.add_child(row)
	return {"row": row, "bar": bar, "val": val}
