class_name HarvestableProp
extends StaticBody3D
## Represents any scavengeable furniture prop, loot station, or locked Employee
## Only door in SCP-3008.
## Implements the core Yield vs. Noise vs. Speed harvesting loop.

var prop_uid: String = ""
var prop_id: String = ""
var display_name: String = "Furniture"
var material_tag: String = "particleboard"
var min_tier: int = 0
var max_hp: float = 40.0
var current_hp: float = 40.0
var is_locked_door: bool = false
var instant_loot: bool = false
var loot_table: Array = []
var world_ref: Node = null

var _visual_root: Node3D = null
var _shake_tween: Tween = null


func setup_prop(uid: String, p_prop_id: String, p_world: Node, saved_hp: float = -1.0) -> void:
	prop_uid = uid
	prop_id = p_prop_id
	world_ref = p_world

	var def := PropDB.get_prop(prop_id)
	display_name = str(def.get("name", "Furniture"))
	material_tag = str(def.get("material_tag", "particleboard"))
	min_tier = int(def.get("min_tier", 0))
	max_hp = float(def.get("hp", 40.0))
	current_hp = saved_hp if saved_hp > 0.0 else max_hp
	instant_loot = bool(def.get("instant_loot", false))
	loot_table = def.get("loot", [])
	add_to_group("harvestable")


func setup_locked_door(uid: String, p_world: Node) -> void:
	prop_uid = uid
	prop_id = "locked_staff_door"
	display_name = "Locked Employee Only Door"
	material_tag = "locked_door"
	min_tier = 2
	max_hp = 85.0
	current_hp = 85.0
	is_locked_door = true
	instant_loot = false
	loot_table = [{"item": "screws", "min": 1, "max": 2}]
	world_ref = p_world
	add_to_group("harvestable")


func set_visual_root(node: Node3D) -> void:
	_visual_root = node


func get_interaction_prompt(equipped_tool_id: String) -> Dictionary:
	var tool := ItemDB.get_item(equipped_tool_id)
	var tool_tier := int(tool.get("tier", 0))
	var tool_stats: Dictionary = tool.get("tool_stats", {})
	var can_list: Array = tool_stats.get("can_harvest", [])
	var can_use := (tool_tier >= min_tier) and (can_list.has(material_tag) or instant_loot)

	if is_locked_door:
		if can_use:
			return {
				"title": display_name,
				"subtitle": "[LMB] Pry Open (%d%%) — Requires Tier 2 Crowbar or Power Saw" % int(round((current_hp / max_hp) * 100.0)),
				"hp_ratio": current_hp / max_hp,
				"blocked": false,
			}
		return {
			"title": display_name,
			"subtitle": "LOCKED — Craft a Tier 2 Scrap Crowbar or Tier 3 Angle Grinder to breach!",
			"hp_ratio": current_hp / max_hp,
			"blocked": true,
		}

	if instant_loot:
		return {
			"title": display_name,
			"subtitle": "[E] or [LMB] Scavenge Supplies (Quiet)",
			"hp_ratio": current_hp / max_hp,
			"blocked": false,
		}

	if not can_use:
		return {
			"title": display_name,
			"subtitle": "Requires Tier %d+ tool for [%s] (Current: %s)" % [min_tier, material_tag.capitalize(), str(tool.get("name", "Hands"))],
			"hp_ratio": current_hp / max_hp,
			"blocked": true,
		}

	var smash_noise := float(tool_stats.get("smash_noise", 14.0))
	var quiet_allowed := bool(tool_stats.get("quiet_allowed", false))
	var quiet_noise := float(tool_stats.get("quiet_noise", 4.0))
	var hint := "[LMB] Smash (Fast | Loud %.0fm | Low Yield)" % smash_noise
	if quiet_allowed:
		hint += "\n[RMB] Quiet Disassemble (Slow | Quiet %.0fm | High Yield)" % quiet_noise
	return {
		"title": "%s (%d%%)" % [display_name, int(round((current_hp / max_hp) * 100.0))],
		"subtitle": hint,
		"hp_ratio": current_hp / max_hp,
		"blocked": false,
	}


func apply_harvest_hit(tool_id: String, quiet_mode: bool, inventory: Node) -> Dictionary:
	var tool := ItemDB.get_item(tool_id)
	var tool_tier := int(tool.get("tier", 0))
	var tool_stats: Dictionary = tool.get("tool_stats", {})
	var can_list: Array = tool_stats.get("can_harvest", [])

	if instant_loot:
		return _finish_harvest(1.0, 1.0, 3.0, inventory)

	if tool_tier < min_tier or not can_list.has(material_tag):
		AudioManager.play_sfx("smash_metal", -8.0, 0.7)
		var msg := "Need a Tier %d+ tool (%s) for %s!" % [min_tier, material_tag.capitalize(), display_name]
		if is_locked_door:
			msg = "Locked Employee Only Door! Requires a Scrap Crowbar (Tier 2) or Angle Grinder (Tier 3)."
		GameEvents.notification_requested.emit(msg, "warning")
		return {"hit": false, "destroyed": false, "noise": 4.0}

	var use_quiet := quiet_mode and bool(tool_stats.get("quiet_allowed", false))
	var base_dmg := float(tool_stats.get("damage", 15.0))
	var speed_mult := float(tool_stats.get("quiet_speed", 0.6)) if use_quiet else float(tool_stats.get("speed", 1.0))
	var bonus_tags: Array = tool_stats.get("bonus_tags", [])
	var tag_bonus := 1.35 if bonus_tags.has(material_tag) else 1.0
	var dmg := base_dmg * speed_mult * tag_bonus

	var noise := float(tool_stats.get("quiet_noise", 4.0)) if use_quiet else float(tool_stats.get("smash_noise", 16.0))
	var yield_mult := float(tool_stats.get("quiet_yield", 1.35)) if use_quiet else float(tool_stats.get("smash_yield", 0.85))
	var screw_bonus := float(tool_stats.get("screw_bonus", 1.0))

	# Emit acoustic noise into the world (dampened if player built Foam Sound Walls nearby)
	if world_ref and world_ref.has_method("emit_noise"):
		world_ref.call("emit_noise", global_position, noise, clampf(noise / 45.0, 0.08, 1.0), "harvest")
	else:
		GameEvents.noise_emitted.emit(global_position, noise, clampf(noise / 45.0, 0.08, 1.0), "harvest")

	_play_harvest_sfx(tool_id, use_quiet)
	_play_hit_shake()

	if bool(tool_stats.get("sparks", false)):
		_spawn_spark_burst()

	current_hp = maxf(0.0, current_hp - dmg)

	if current_hp <= 0.0:
		return _finish_harvest(yield_mult, screw_bonus, noise, inventory)

	if world_ref and world_ref.has_method("record_prop_delta"):
		world_ref.call("record_prop_delta", prop_uid, current_hp)

	return {"hit": true, "destroyed": false, "noise": noise, "remaining_hp": current_hp}


func _finish_harvest(yield_mult: float, screw_bonus: float, noise: float, inventory: Node) -> Dictionary:
	var gained: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = prop_uid.hash() ^ int(Time.get_ticks_usec())

	for entry in loot_table:
		var item_id: String = str(entry["item"])
		var mn: int = int(entry["min"])
		var mx: int = int(entry["max"])
		var raw := float(rng.randi_range(mn, mx))
		var mult := yield_mult
		if item_id == "screws":
			mult *= screw_bonus
		var final_amt := int(round(raw * mult))
		if mn > 0 and final_amt < 1:
			final_amt = 1
		if final_amt > 0 and inventory and inventory.has_method("add_item"):
			var added: int = int(inventory.call("add_item", item_id, final_amt))
			if added > 0:
				gained[item_id] = int(gained.get(item_id, 0)) + added

	if is_locked_door:
		AudioManager.play_sfx("door_pry", 1.0)
		GameEvents.notification_requested.emit("Breached Employee Only Door!", "success")
		if world_ref and world_ref.has_method("record_door_opened"):
			world_ref.call("record_door_opened", prop_uid)
	else:
		if world_ref and world_ref.has_method("record_prop_delta"):
			world_ref.call("record_prop_delta", prop_uid, 0.0)
		if world_ref and world_ref.has_method("increment_stat"):
			world_ref.call("increment_stat", "resources_harvested", 1)

		if not gained.is_empty():
			var parts: Array[String] = []
			for k in gained:
				var def := ItemDB.get_item(k)
				parts.append("+%d %s" % [int(gained[k]), str(def.get("name", k))])
			GameEvents.notification_requested.emit("Harvested: " + ", ".join(parts), "loot")

	queue_free()
	return {"hit": true, "destroyed": true, "noise": noise, "gained": gained}


func _play_harvest_sfx(tool_id: String, quiet_mode: bool) -> void:
	if tool_id == "angle_grinder":
		AudioManager.play_sfx("grinder_saw", 1.0, randf_range(0.92, 1.08))
		return
	if tool_id == "cordless_drill":
		AudioManager.play_sfx("drill_whine", 0.0, randf_range(0.94, 1.08))
		return
	if quiet_mode:
		if tool_id == "utility_knife":
			AudioManager.play_sfx("knife_cut", -4.0, randf_range(0.92, 1.12))
		else:
			AudioManager.play_sfx("unscrew_click", -5.0, randf_range(0.90, 1.12))
		return

	match material_tag:
		"glass":
			AudioManager.play_sfx("smash_glass", -1.0, randf_range(0.92, 1.08))
		"steel", "heavy_metal", "locked_door", "security_door", "hardware":
			AudioManager.play_sfx("smash_metal", -1.0, randf_range(0.90, 1.12))
		"soft", "cardboard":
			AudioManager.play_sfx("smash_soft", -2.0, randf_range(0.92, 1.10))
		_:
			AudioManager.play_sfx("smash_wood", -1.0, randf_range(0.90, 1.10))


func _play_hit_shake() -> void:
	if _visual_root == null or not is_instance_valid(_visual_root):
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_property(_visual_root, "position", Vector3(randf_range(-0.06, 0.06), 0.03, randf_range(-0.06, 0.06)), 0.04)
	_shake_tween.tween_property(_visual_root, "position", Vector3.ZERO, 0.08)


func _spawn_spark_burst() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var spark_light := OmniLight3D.new()
	spark_light.light_color = Color(1.0, 0.72, 0.22)
	spark_light.light_energy = 4.0
	spark_light.omni_range = 6.5
	spark_light.position = Vector3(0.0, 0.9, 0.0)
	add_child(spark_light)
	var tw := create_tween()
	tw.tween_property(spark_light, "light_energy", 0.0, 0.22)
	tw.tween_callback(spark_light.queue_free)
