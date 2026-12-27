class_name GameHUD
extends Control
## First-person survival HUD:
## - Day/Night & Ceiling Lights status, IKEA biome aisle banner, Dynamic Music badge
## - Health, Hunger, Thirst, Stamina & Acoustic Noise/Stealth Meter
## - Contextual Harvesting/Interaction tooltip (showing Yield vs. Noise vs. Speed!)
## - 9-Slot Hotbar + Build Mode structure selector readout
## - Exit Beacon signal bearing strip & Stage 3 Holdout progress bar
## - Subtitles & Toast notification feed

var world_ref: GameWorld = null
var player_ref: PlayerController = null

var _phase_lbl: Label
var _biome_lbl: Label
var _music_lbl: Label

var _hp_bar: ProgressBar
var _hunger_bar: ProgressBar
var _thirst_bar: ProgressBar
var _stamina_bar: ProgressBar
var _noise_container: HBoxContainer
var _noise_bar: ProgressBar
var _status_badges: Label

var _prompt_panel: PanelContainer
var _prompt_title: Label
var _prompt_sub: Label

var _beacon_panel: PanelContainer
var _beacon_lbl: Label
var _beacon_bar: ProgressBar
var _beacon_fade: float = 0.0

var _holdout_panel: PanelContainer
var _holdout_lbl: Label
var _holdout_bar: ProgressBar

var _build_banner: PanelContainer
var _build_lbl: Label

var _hotbar_cards: Array[PanelContainer] = []
var _hotbar_labels: Array[Label] = []

var _subtitle_panel: PanelContainer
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
		_phase_lbl.text = "%s  (%d:%02d)" % [world_ref.day_night.get_phase_label(), rem / 60, rem % 60]
		_phase_lbl.add_theme_color_override(
			"font_color",
			UITheme.COL_DANGER if (world_ref.day_night.is_night or world_ref.day_night.holdout_alarm_mode) else UITheme.COL_IKEA_YELLOW
		)
	_biome_lbl.text = "Section: %s" % world_ref.get_current_biome_name()
	_music_lbl.text = "Audio Scene: %s" % AudioManager.get_current_music_scene().replace("_", " ").capitalize()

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
		var fill_col := Color(0.88, 0.24, 0.24).lerp(Color(1.0, 0.88, 0.88), _hp_flash_timer)
		_hp_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(fill_col))


func _connect_events() -> void:
	GameEvents.player_stats_changed.connect(func(stats: Dictionary) -> void:
		var hp_val := float(stats.get("health", 100.0))
		_hp_bar.value = hp_val
		_low_hp_ratio = clampf((38.0 - hp_val) / 38.0, 0.0, 1.0)
		_hunger_bar.value = float(stats.get("hunger", 100.0))
		_thirst_bar.value = float(stats.get("thirst", 100.0))
		_stamina_bar.value = float(stats.get("stamina", 100.0))

		var badges: Array[String] = []
		if bool(stats.get("is_hidden", false)):
			badges.append("[HIDDEN IN BOX]")
		elif bool(stats.get("is_crouching", false)):
			badges.append("[CROUCHING]")
		if bool(stats.get("disguise_active", false)):
			badges.append("[STAFF DISGUISE]")
		if bool(stats.get("flashlight_on", false)):
			badges.append("[FLASHLIGHT]")
		if bool(stats.get("beacon_active", false)):
			badges.append("[EXIT BEACON ON]")
		_status_badges.text = "  ".join(badges)
	)

	GameEvents.player_noise_level_changed.connect(func(ratio: float) -> void:
		_noise_container.visible = SettingsManager.show_noise_meter
		_noise_bar.value = ratio * 100.0
	)

	GameEvents.interaction_prompt_changed.connect(func(prompt: Dictionary) -> void:
		if prompt.is_empty():
			_prompt_panel.visible = false
			return
		_prompt_panel.visible = true
		_prompt_title.text = str(prompt.get("title", ""))
		_prompt_sub.text = str(prompt.get("subtitle", ""))
		_prompt_title.add_theme_color_override("font_color", UITheme.COL_DANGER if bool(prompt.get("blocked", false)) else UITheme.COL_IKEA_YELLOW)
	)

	GameEvents.inventory_changed.connect(_refresh_hotbar)
	GameEvents.hotbar_selection_changed.connect(func(_idx: int) -> void: _refresh_hotbar())

	GameEvents.build_mode_changed.connect(func(active: bool, st_id: String) -> void:
		_build_banner.visible = active
		if active:
			var st := ItemDB.get_structure(st_id)
			var costs: Array[String] = []
			for k in st.get("cost", {}):
				var have := player_ref.inventory.get_count(str(k)) if player_ref else 0
				costs.append("%s %d/%d" % [str(ItemDB.get_item(str(k)).get("name", k)), have, int(st["cost"][k])])
			_build_lbl.text = "BUILD MODE: %s  (HP %.0f)\nCost: %s\n[LMB] Place  |  [Scroll] Switch  |  [R] Rotate  |  [RMB/B] Exit" % [
				str(st.get("name", st_id)),
				float(st.get("max_hp", 100.0)),
				", ".join(costs),
			]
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
		_holdout_lbl.text = "BREACHING SEALED EXIT — %d:%02d REMAINING  |  Saw HP: %d%%  |  Hostile Staff: %d" % [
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
		_subtitle_lbl.text = ("%s: %s" % [speaker, text]) if not speaker.is_empty() else text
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


func _refresh_hotbar() -> void:
	if player_ref == null or player_ref.inventory == null:
		return
	var inv := player_ref.inventory
	for i in range(PlayerInventory.HOTBAR_SIZE):
		var item_id := inv.hotbar[i]
		var is_sel := (i == inv.active_slot)
		_hotbar_cards[i].add_theme_stylebox_override(
			"panel",
			UITheme.make_card_style(UITheme.COL_IKEA_YELLOW if is_sel else Color(0.22, 0.32, 0.48))
		)
		if item_id.is_empty() or not inv.has_item(item_id):
			_hotbar_labels[i].text = "%d\n—" % (i + 1)
		else:
			var def := ItemDB.get_item(item_id)
			var short_name := str(def.get("name", item_id)).substr(0, 11)
			var qty := inv.get_count(item_id)
			var dur_str := ""
			if int(def.get("durability", -1)) > 0:
				dur_str = " %d%%" % int(round(inv.get_tool_durability_ratio(item_id) * 100.0))
			elif qty > 1:
				dur_str = " x%d" % qty
			_hotbar_labels[i].text = "%d%s\n%s" % [i + 1, dur_str, short_name]


func _refresh_controls_hint() -> void:
	_controls_hint.text = "[%s] Inv/Craft | [%s] Build | [%s] Flashlight/Beacon | [%s] Quick Save | [%s] Pause" % [
		SettingsManager.get_binding_display_name("inventory"),
		SettingsManager.get_binding_display_name("build_mode"),
		SettingsManager.get_binding_display_name("toggle_beacon"),
		SettingsManager.get_binding_display_name("quick_save"),
		SettingsManager.get_binding_display_name("pause_menu"),
	]


func _push_notification(text: String, category: String) -> void:
	var lbl := Label.new()
	lbl.text = "• " + text
	lbl.add_theme_font_size_override("font_size", 14)
	match category:
		"warning": lbl.add_theme_color_override("font_color", UITheme.COL_DANGER)
		"success": lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS)
		"loot": lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
		_: lbl.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_notif_box.add_child(lbl)
	if _notif_box.get_child_count() > 5:
		_notif_box.get_child(0).queue_free()

	var tw := create_tween()
	tw.tween_interval(4.2)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(lbl.queue_free)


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

	# Top-Left: Store Clock, Biome, Music Scene
	var tl := PanelContainer.new()
	tl.position = Vector2(16, 16)
	tl.custom_minimum_size = Vector2(340, 82)
	add_child(tl)
	var tl_vb := VBoxContainer.new()
	tl.add_child(tl_vb)

	_phase_lbl = Label.new()
	_phase_lbl.text = "DAY 1 — LIGHTS ON"
	_phase_lbl.add_theme_font_size_override("font_size", 18)
	_phase_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	tl_vb.add_child(_phase_lbl)

	_biome_lbl = Label.new()
	_biome_lbl.text = "Section: Living Rooms"
	tl_vb.add_child(_biome_lbl)

	_music_lbl = Label.new()
	_music_lbl.text = "Audio Scene: Peaceful Day"
	_music_lbl.add_theme_font_size_override("font_size", 12)
	_music_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	tl_vb.add_child(_music_lbl)

	# Top-Center: Exit Beacon & Holdout Progress
	var tc := VBoxContainer.new()
	tc.anchor_left = 0.5
	tc.anchor_right = 0.5
	tc.offset_left = -280
	tc.offset_right = 280
	tc.offset_top = 16
	tc.add_theme_constant_override("separation", 8)
	add_child(tc)

	_holdout_panel = PanelContainer.new()
	_holdout_panel.visible = false
	_holdout_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_DANGER))
	tc.add_child(_holdout_panel)
	var hv := VBoxContainer.new()
	_holdout_panel.add_child(hv)
	_holdout_lbl = Label.new()
	_holdout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_holdout_lbl.add_theme_color_override("font_color", UITheme.COL_DANGER)
	hv.add_child(_holdout_lbl)
	_holdout_bar = ProgressBar.new()
	_holdout_bar.custom_minimum_size = Vector2(0, 16)
	_holdout_bar.show_percentage = false
	_holdout_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COL_DANGER))
	hv.add_child(_holdout_bar)

	_beacon_panel = PanelContainer.new()
	_beacon_panel.visible = false
	_beacon_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_SUCCESS))
	tc.add_child(_beacon_panel)
	var bv := VBoxContainer.new()
	_beacon_panel.add_child(bv)
	_beacon_lbl = Label.new()
	_beacon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_beacon_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS)
	bv.add_child(_beacon_lbl)
	_beacon_bar = ProgressBar.new()
	_beacon_bar.custom_minimum_size = Vector2(0, 10)
	_beacon_bar.show_percentage = false
	_beacon_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COL_SUCCESS))
	bv.add_child(_beacon_bar)

	# Top-Right: Toast Notification Feed
	_notif_box = VBoxContainer.new()
	_notif_box.anchor_left = 1.0
	_notif_box.anchor_right = 1.0
	_notif_box.offset_left = -420
	_notif_box.offset_right = -16
	_notif_box.offset_top = 16
	_notif_box.add_theme_constant_override("separation", 4)
	add_child(_notif_box)

	# Center Crosshair
	var cross := Label.new()
	cross.text = "+"
	cross.anchor_left = 0.5
	cross.anchor_right = 0.5
	cross.anchor_top = 0.5
	cross.anchor_bottom = 0.5
	cross.offset_left = -10
	cross.offset_right = 10
	cross.offset_top = -14
	cross.offset_bottom = 14
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.add_theme_font_size_override("font_size", 24)
	add_child(cross)

	# Center-Below Interaction / Harvest Prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 0.5
	_prompt_panel.anchor_bottom = 0.5
	_prompt_panel.offset_left = -250
	_prompt_panel.offset_right = 250
	_prompt_panel.offset_top = 28
	_prompt_panel.offset_bottom = 112
	add_child(_prompt_panel)
	var pv := VBoxContainer.new()
	_prompt_panel.add_child(pv)
	_prompt_title = Label.new()
	_prompt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_title.add_theme_font_size_override("font_size", 16)
	pv.add_child(_prompt_title)
	_prompt_sub = Label.new()
	_prompt_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	_prompt_sub.add_theme_font_size_override("font_size", 13)
	pv.add_child(_prompt_sub)

	# Build Mode Banner
	_build_banner = PanelContainer.new()
	_build_banner.visible = false
	_build_banner.anchor_left = 0.5
	_build_banner.anchor_right = 0.5
	_build_banner.anchor_bottom = 1.0
	_build_banner.anchor_top = 1.0
	_build_banner.offset_left = -300
	_build_banner.offset_right = 300
	_build_banner.offset_top = -220
	_build_banner.offset_bottom = -132
	_build_banner.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_IKEA_YELLOW))
	add_child(_build_banner)
	_build_lbl = Label.new()
	_build_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_build_banner.add_child(_build_lbl)

	# Subtitles Bar
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.visible = false
	_subtitle_panel.anchor_left = 0.5
	_subtitle_panel.anchor_right = 0.5
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_left = -360
	_subtitle_panel.offset_right = 360
	_subtitle_panel.offset_top = -170
	_subtitle_panel.offset_bottom = -114
	add_child(_subtitle_panel)
	_subtitle_lbl = Label.new()
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_subtitle_panel.add_child(_subtitle_lbl)

	# Bottom-Left: Survival Needs & Noise Meter
	var bl := PanelContainer.new()
	bl.anchor_top = 1.0
	bl.anchor_bottom = 1.0
	bl.offset_left = 16
	bl.offset_right = 276
	bl.offset_top = -196
	bl.offset_bottom = -16
	add_child(bl)
	var bl_vb := VBoxContainer.new()
	bl_vb.add_theme_constant_override("separation", 5)
	bl.add_child(bl_vb)

	_hp_bar = _add_stat_bar(bl_vb, "Health", Color(0.88, 0.24, 0.24))
	_hunger_bar = _add_stat_bar(bl_vb, "Hunger", Color(0.90, 0.56, 0.20))
	_thirst_bar = _add_stat_bar(bl_vb, "Thirst", Color(0.24, 0.66, 0.94))
	_stamina_bar = _add_stat_bar(bl_vb, "Stamina", Color(0.32, 0.84, 0.44))

	_noise_container = HBoxContainer.new()
	var nl := Label.new()
	nl.text = "Noise"
	nl.custom_minimum_size = Vector2(68, 0)
	nl.add_theme_font_size_override("font_size", 13)
	_noise_container.add_child(nl)
	_noise_bar = ProgressBar.new()
	_noise_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_noise_bar.custom_minimum_size = Vector2(0, 14)
	_noise_bar.show_percentage = false
	_noise_bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(UITheme.COL_IKEA_YELLOW))
	_noise_container.add_child(_noise_bar)
	bl_vb.add_child(_noise_container)

	_status_badges = Label.new()
	_status_badges.add_theme_font_size_override("font_size", 11)
	_status_badges.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	bl_vb.add_child(_status_badges)

	# Bottom-Center: 9-Slot Hotbar + Controls Hint
	var bc := VBoxContainer.new()
	bc.anchor_left = 0.5
	bc.anchor_right = 0.5
	bc.anchor_top = 1.0
	bc.anchor_bottom = 1.0
	bc.offset_left = -336
	bc.offset_right = 336
	bc.offset_top = -102
	bc.offset_bottom = -12
	bc.add_theme_constant_override("separation", 4)
	add_child(bc)

	var hb_row := HBoxContainer.new()
	hb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hb_row.add_theme_constant_override("separation", 5)
	bc.add_child(hb_row)

	for i in range(PlayerInventory.HOTBAR_SIZE):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(70, 56)
		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%d\n—" % (i + 1)
		card.add_child(lbl)
		hb_row.add_child(card)
		_hotbar_cards.append(card)
		_hotbar_labels.append(lbl)

	_controls_hint = Label.new()
	_controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_hint.add_theme_font_size_override("font_size", 12)
	_controls_hint.add_theme_color_override("font_color", UITheme.COL_MUTED)
	bc.add_child(_controls_hint)


func _add_stat_bar(parent: VBoxContainer, lbl_text: String, fill_col: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = lbl_text
	l.custom_minimum_size = Vector2(68, 0)
	l.add_theme_font_size_override("font_size", 13)
	row.add_child(l)

	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(fill_col))
	row.add_child(bar)
	parent.add_child(row)
	return bar
