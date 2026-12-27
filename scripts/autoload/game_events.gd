extends Node
## Global typed signal bus for decoupled communication between game systems.
## Add new cross-system events here rather than hard-coupling node paths.

# Lifecycle & world state
signal game_started(save_data: Dictionary)
signal game_paused(is_paused: bool)
signal intro_started()
signal intro_completed()
signal player_died(reason: String)
signal player_escaped(stats: Dictionary)

# Day / night cycle
signal time_of_day_changed(is_night: bool, day_number: int, normalized_phase: float)
signal dusk_warning_triggered()
signal lights_toggled(lights_on: bool)

# Player & survival
signal player_stats_changed(stats: Dictionary)
signal player_damaged(amount: float, hit_angle: float, has_direction: bool)
signal inventory_changed()
signal hotbar_selection_changed(slot_index: int)
signal equipment_changed()
signal interaction_prompt_changed(prompt_data: Dictionary)
signal build_mode_changed(active: bool, structure_id: String)

# Acoustic / stealth / combat
signal noise_emitted(world_position: Vector3, radius: float, loudness: float, source_tag: String)
signal player_noise_level_changed(noise_ratio: float)
signal staff_alert_state_changed(alert_count: int, combat_active: bool)
signal subtitle_requested(speaker: String, text: String, duration: float)
signal notification_requested(text: String, category: String)

# Endgame ("Find & Pry")
signal exit_beacon_ping(distance: float, bearing_angle: float, signal_strength: float)
signal exit_holdout_started(total_duration: float)
signal exit_holdout_progress(elapsed: float, total_duration: float, saw_health: float, active_staff: int)
signal exit_holdout_completed()

# Settings
signal settings_changed(section: String)
signal keybinds_changed()
