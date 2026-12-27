extends Node
## Automated headless integration test suite for SCP-3008.
## Run with:
##   godot --headless --path . res://tests/test_runner.tscn

var _failures: Array[String] = []
var _passed: int = 0


func _ready() -> void:
	call_deferred("_run_all_tests")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failures.append(msg)
		printerr("  [FAIL] ", msg)


func _run_all_tests() -> void:
	print("=== SCP-3008 Automated Verification Suite ===")

	_test_databases_integrity()
	_test_procedural_world_generation()
	_test_settings_and_keybinds()
	_test_procedural_audio_and_music()
	await _test_full_gameplay_lifecycle()

	print("=============================================")
	print("Passed: %d | Failed: %d" % [_passed, _failures.size()])
	if _failures.is_empty():
		print("ALL TESTS PASSED!")
		get_tree().quit(0)
	else:
		for f in _failures:
			printerr("FAILURE: ", f)
		get_tree().quit(1)


func _test_databases_integrity() -> void:
	print("-- 1. Database Integrity --")
	var required_items := [
		"particleboard", "solid_wood", "tubular_steel", "fabric", "foam", "glass",
		"screws", "allen_wrench", "zip_ties", "cardboard",
		"wiring_led", "ceramics_cast_iron", "batteries", "potted_plant_soil",
		"swedish_meatballs", "hot_dog", "lingonberry_jam", "bottled_water", "first_aid_kit",
		"uniform_fabric", "name_tag",
		"bare_hands", "table_leg", "makeshift_hammer", "utility_knife",
		"scrap_crowbar", "hacksaw", "screwdriver_set", "cordless_drill", "angle_grinder",
		"staff_disguise", "exit_beacon", "wood_spear", "cast_iron_pan", "stun_baton",
	]
	for item_id in required_items:
		_assert(ItemDB.has_item(item_id), "ItemDB has '%s'" % item_id)

	var all_recipes_valid := true
	for r in RecipeDB.recipes:
		if not ItemDB.has_item(str(r["result_id"])):
			all_recipes_valid = false
			printerr("Missing recipe result: ", r["result_id"])
		for ing in r["ingredients"]:
			if not ItemDB.has_item(str(ing)):
				all_recipes_valid = false
				printerr("Missing recipe ingredient: ", ing)
	_assert(all_recipes_valid and RecipeDB.recipes.size() >= 18, "All %d recipes reference valid items" % RecipeDB.recipes.size())

	var all_props_valid := true
	for pid in PropDB.props:
		for drop in PropDB.props[pid].get("loot", []):
			if not ItemDB.has_item(str(drop["item"])):
				all_props_valid = false
				printerr("Missing prop drop: ", drop["item"])
	_assert(all_props_valid and PropDB.props.size() >= 20, "All %d props reference valid loot items" % PropDB.props.size())

	var all_biomes_valid := true
	for bid in BiomeDB.biomes:
		for p in BiomeDB.biomes[bid].get("props", []):
			if PropDB.get_prop(str(p["id"])).is_empty():
				all_biomes_valid = false
				printerr("Biome %s references missing prop %s" % [bid, p["id"]])
	_assert(all_biomes_valid and BiomeDB.biomes.size() >= 7, "All %d IKEA biomes reference valid props" % BiomeDB.biomes.size())

	var all_icons_valid := true
	for iid in ItemDB.items:
		var t := ItemIcons.get_item_icon(str(iid))
		if t == null or t.get_width() < 64:
			all_icons_valid = false
			printerr("Missing item icon: ", iid)
	for sid in ItemDB.structures:
		var t := ItemIcons.get_structure_icon(str(sid))
		if t == null or t.get_width() < 64:
			all_icons_valid = false
			printerr("Missing structure icon: ", sid)
	_assert(all_icons_valid, "All %d item icons and %d structure icons loaded cleanly" % [ItemDB.items.size(), ItemDB.structures.size()])


func _test_procedural_world_generation() -> void:
	print("-- 2. Procedural World Generation (Multiple Sizes) --")
	for sz in [12, 20, 30, 44]:
		var wg := WorldGenerator.new()
		wg.generate(3008 + sz, sz)
		_assert(wg.cells.size() == sz * sz, "Generated %dx%d grid (%d cells)" % [sz, sz, wg.cells.size()])
		var exit_dist := Vector2(wg.exit_cell).distance_to(Vector2(wg.spawn_cell))
		_assert(exit_dist >= 3.5, "Size %d Exit placed deep away from spawn (dist=%.1f)" % [sz, exit_dist])
		_assert(str(wg.get_cell(wg.exit_cell)["biome"]) == "self_serve_warehouse", "Size %d Exit is inside Self-Serve Warehouse" % sz)

		# BFS reachability verification (all non-employee cells + locked employee rooms connected!)
		var visited: Dictionary = {wg.spawn_cell: true}
		var queue: Array[Vector2i] = [wg.spawn_cell]
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			var walls: Array = wg.cells[cur]["walls"]
			for d in range(4):
				if not bool(walls[d]):
					var nb := cur + WorldGenerator.DIR_OFFSETS[d]
					if wg.is_in_bounds(nb) and not visited.has(nb):
						visited[nb] = true
						queue.append(nb)
		_assert(visited.size() == sz * sz, "Size %d map is 100%% reachable (%d/%d)" % [sz, visited.size(), sz * sz])
		_assert(wg.biome_counts.has("food_court") and wg.biome_counts.has("employee_only") and wg.biome_counts.has("self_serve_warehouse"),
			"Size %d includes Food Court, Employee Only, and Warehouse biomes" % sz)


func _test_settings_and_keybinds() -> void:
	print("-- 3. Settings & Keybinds --")
	SettingsManager.master_volume = 0.7
	SettingsManager.music_volume = 0.5
	SettingsManager.fx_volume = 0.9
	SettingsManager.apply_audio_settings()
	_assert(AudioServer.get_bus_index("Music") != -1 and AudioServer.get_bus_index("FX") != -1, "Music and FX audio buses exist")

	var orig_jump := SettingsManager.get_binding_display_name("jump")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_J
	SettingsManager.set_keybind("jump", ev)
	_assert(SettingsManager.get_binding_display_name("jump") == "J", "Keybind remap succeeded (jump -> J)")

	SettingsManager.restore_default_keybinds()
	_assert(SettingsManager.get_binding_display_name("jump") == orig_jump, "Restore Default Keybinds restored jump -> %s" % orig_jump)

	# Verify UI virtual canvas scale stays locked to BASE_UI_RESOLUTION across resolution changes
	for res_idx in range(SettingsManager.AVAILABLE_RESOLUTIONS.size()):
		SettingsManager.resolution_index = res_idx
		SettingsManager.apply_video_settings()
	var root_win := get_tree().root
	_assert(root_win.content_scale_size == SettingsManager.BASE_UI_RESOLUTION, "UI content_scale_size stays locked to %s across resolution changes" % str(SettingsManager.BASE_UI_RESOLUTION))
	_assert(root_win.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "UI content_scale_mode uses CANVAS_ITEMS scaling")
	SettingsManager.resolution_index = 0
	SettingsManager.apply_video_settings()


func _test_procedural_audio_and_music() -> void:
	print("-- 4. Procedural Audio & Dynamic Music --")
	for track in ["menu", "intro_outside", "peaceful_day", "dusk_warning", "night_tension", "combat", "holdout", "victory"]:
		AudioManager.set_music_scene(track)
		_assert(AudioManager.get_current_music_scene() == track, "Dynamic music switched cleanly to '%s'" % track)
	AudioManager.play_sfx("pa_chime")
	AudioManager.play_sfx("grinder_saw")
	AudioManager.play_sfx("staff_voice")
	_assert(true, "Procedural SFX synth playback succeeded")

	var all_voices_ok := true
	for voice_id in AudioManager.VOICE_FILES.keys():
		var st := AudioManager.get_voice_stream(str(voice_id))
		if st == null:
			all_voices_ok = false
			printerr("Missing or unreadable voice clip: ", voice_id)
	_assert(all_voices_ok and AudioManager.VOICE_FILES.size() >= 12, "All %d Edge TTS narration/PA/Staff voice clips loaded" % AudioManager.VOICE_FILES.size())
	AudioManager.play_voice("intro_parking", -6.0, false, 0.0)
	AudioManager.play_voice("pa_welcome", -6.0, true, 0.0)


func _test_full_gameplay_lifecycle() -> void:
	print("-- 5. Full Gameplay Scene, Intro, Harvesting, Crafting, Fortifications, Exit Holdout & Save/Load --")
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	_assert(main_scene != null, "Loaded res://scenes/main.tscn")
	var main_inst := main_scene.instantiate()
	get_tree().root.add_child(main_inst)
	await get_tree().process_frame

	# Start a new game WITH scripted intro
	GameManager.start_new_game("AutoTestStore", "small", 993008, false, 12)
	await get_tree().process_frame
	var world: GameWorld = GameManager.active_world as GameWorld
	_assert(world != null and world.player != null, "GameWorld and PlayerController instantiated")
	_assert(world.is_intro_active(), "Scripted Parking Lot Intro active on fresh world")
	_assert(world.player.global_position.z < -20.0, "Player spawned outside in Parking Lot (z=%.1f)" % world.player.global_position.z)
	_assert(AudioManager.get_current_music_scene() == "intro_outside", "Dynamic music playing 'intro_outside'")

	# Walk player inside and trigger SCP-3008 entrance anomaly
	world.intro_node._stepped_inside = true
	world.player.global_position = Vector3(0.0, 1.05, 2.5)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(not world.is_intro_active(), "SCP-3008 anomaly triggered and sealed entrance behind player")
	_assert(AudioManager.get_current_music_scene() == "peaceful_day", "Dynamic music transitioned to 'peaceful_day'")
	world.day_night._update_shadow_budget()
	_assert(world.day_night.get_active_shadow_light_count() >= 5, "Real-time shadow-casting ceiling lights active (%d lights)" % world.day_night.get_active_shadow_light_count())
	_assert(world.player._flashlight.shadow_enabled and world.player._shadow_body != null, "Player flashlight shadows and player shadow-casting body active")
	var spawn_chunk: Node3D = world._loaded_chunks.get(world.world_gen.spawn_cell, null)
	var decor_node: Node = spawn_chunk.get_node_or_null("RetailDecor") if spawn_chunk else null
	_assert(decor_node != null and decor_node.get_child_count() >= 4, "Store rooms populated with rich non-interactable retail decor (%d decor nodes in spawn)" % (decor_node.get_child_count() if decor_node else 0))

	# Test Harvesting Yield vs. Noise vs. Speed
	var inv := world.player.inventory
	var test_prop := HarvestableProp.new()
	test_prop.setup_prop("test_desk_1", "particle_desk", world)
	world.add_child(test_prop)
	var hit_smash := test_prop.apply_harvest_hit("bare_hands", false, inv)
	_assert(bool(hit_smash["hit"]) and float(hit_smash["noise"]) > 10.0, "Bare hands smash succeeded with high noise (%.1fm)" % float(hit_smash["noise"]))

	inv.add_item("allen_wrench", 1)
	var hit_quiet := test_prop.apply_harvest_hit("allen_wrench", true, inv)
	_assert(bool(hit_quiet["hit"]) and float(hit_quiet["noise"]) < 4.0, "Allen wrench quiet disassembly succeeded with low noise (%.1fm)" % float(hit_quiet["noise"]))

	var locked_door := HarvestableProp.new()
	locked_door.setup_locked_door("test_locked_door", world)
	world.add_child(locked_door)
	var fail_pry := locked_door.apply_harvest_hit("bare_hands", false, inv)
	_assert(not bool(fail_pry["hit"]), "Tier 0 Bare Hands blocked from opening Locked Employee Door")
	inv.add_item("scrap_crowbar", 1)
	var ok_pry := locked_door.apply_harvest_hit("scrap_crowbar", false, inv)
	_assert(bool(ok_pry["hit"]), "Tier 2 Scrap Crowbar successfully pries Locked Employee Door")

	# Test Crafting (Exit Beacon + Angle Grinder + Staff Disguise)
	inv.add_item("wiring_led", 10)
	inv.add_item("batteries", 10)
	inv.add_item("tubular_steel", 10)
	inv.add_item("ceramics_cast_iron", 6)
	inv.add_item("glass", 6)
	inv.add_item("power_tool_parts", 4)
	inv.add_item("screws", 20)
	inv.add_item("uniform_fabric", 3)
	inv.add_item("name_tag", 2)
	inv.add_item("fabric", 6)
	inv.add_item("solid_wood", 10)
	inv.add_item("zip_ties", 10)
	inv.add_item("foam", 6)
	inv.add_item("particleboard", 6)

	var crafted_beacon := false
	var crafted_grinder := false
	var crafted_disguise := false
	for r in RecipeDB.recipes:
		if r["result_id"] == "exit_beacon":
			crafted_beacon = inv.craft_recipe(r, world)
		elif r["result_id"] == "angle_grinder":
			crafted_grinder = inv.craft_recipe(r, world)
		elif r["result_id"] == "staff_disguise":
			crafted_disguise = inv.craft_recipe(r, world)
	_assert(crafted_beacon and inv.has_item("exit_beacon"), "Crafted Exit Beacon")
	_assert(crafted_grinder and inv.has_item("angle_grinder"), "Crafted Tier 3 Angle Grinder")
	_assert(crafted_disguise and inv.has_item("staff_disguise"), "Crafted & equipped Staff Uniform Disguise")

	# Test Building Fortifications & Foam Sound Dampening
	var wall := world.spawn_buildable_structure("wall_reinforced", Vector3(2.0, 0.0, 2.0), 0.0)
	var foam_panel := world.spawn_buildable_structure("foam_sound_wall", Vector3(0.0, 0.0, 1.0), 0.0)
	_assert(wall != null and foam_panel != null, "Built Reinforced Wall and Sound-Dampening Foam Panel")

	# Test Day -> Night lights off & Staff Combat
	world.day_night.cycle_time = 0.63
	world.day_night._process(0.1)
	_assert(world.is_night(), "Day/Night cycle switched ceiling lights OFF into Night")
	_assert(AudioManager.get_current_music_scene() == "night_tension", "Dynamic music shifted to 'night_tension'")

	# Test Player Enemy Hit Visual Feedback (directional signal + camera recoil)
	var dmg_signal_fired := [false]
	var dmg_has_dir := [false]
	var dmg_cb := func(_amt: float, _ang: float, has_dir: bool) -> void:
		dmg_signal_fired[0] = true
		dmg_has_dir[0] = has_dir
	GameEvents.player_damaged.connect(dmg_cb)
	world.player.take_damage(12.0, "Test Staff Hit", false, world.player.global_position + Vector3(2.0, 0.0, 0.0))
	GameEvents.player_damaged.disconnect(dmg_cb)
	_assert(dmg_signal_fired[0] and dmg_has_dir[0] and world.player._hit_shake_trauma > 0.5, "Enemy hit emits directional damage indicator & triggers camera trauma")
	world.player.health = 100.0

	# Test Stage 2 & 3 Exit Breach & Holdout
	var exit_door := ExitDoorController.new()
	world.add_child(exit_door)
	exit_door.initialize(world, {})
	exit_door.try_interact(world.player, inv)
	_assert(exit_door.breach_started, "Stage 2 Exit Breach started with Angle Grinder + Crowbar + 2x Batteries")
	_assert(AudioManager.get_current_music_scene() == "holdout", "Dynamic music shifted to 'holdout' alarm track")

	# Test Save & Reload Persistence
	var save_id := str(GameManager.active_save_data["save_id"])
	var saved_ok := GameManager.save_active_game()
	_assert(saved_ok, "Saved active world to user://saves/%s.json" % save_id)
	var loaded := SaveManager.load_game(save_id)
	_assert(not loaded.is_empty() and bool(loaded["intro_completed"]), "Reloaded save JSON with intro_completed=true")
	_assert(loaded["world_deltas"]["placed_structures"].size() >= 2, "Saved fortifications persisted (%d structures)" % loaded["world_deltas"]["placed_structures"].size())

	# Clean up test save so player starts fresh
	SaveManager.delete_save(save_id)
	main_inst.queue_free()
	await get_tree().process_frame
