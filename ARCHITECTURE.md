# SCP-3008 Architecture & Expansion Guide

This codebase is structured for clean long-term maintenance and easy expansion by both human developers and AI coding assistants.

## Directory Layout

```text
scp-3008/
├── project.godot                       # Godot 4.8 project config & autoloads
├── default_bus_layout.tres             # Master / Music / FX audio buses
├── scenes/
│   └── main.tscn                       # Root coordinator scene
├── scripts/
│   ├── main.gd                         # Scene & UI layer coordinator
│   ├── autoload/
│   │   ├── game_events.gd              # Global typed signal bus
│   │   ├── settings_manager.gd         # Audio/Video/Gameplay/Controls persistence
│   │   ├── audio_manager.gd            # Adaptive crossfading music & SFX pool
│   │   ├── save_manager.gd             # Versioned JSON save/load manager
│   │   └── game_manager.gd             # Session lifecycle & pause controller
│   ├── audio/
│   │   └── procedural_synth.gd         # Pure GDScript PCM WAV generator
│   ├── data/                           # Pure data registries (add content here!)
│   │   ├── item_database.gd            # Resources, tools (T0-T3), gear & structures
│   │   ├── recipe_database.gd          # Crafting recipes grouped by tab
│   │   ├── biome_database.gd           # IKEA departments & weighted prop tables
│   │   └── prop_database.gd            # Furniture HP, material tags & loot tables
│   ├── world/
│   │   ├── procedural_textures.gd      # Cached procedural materials & signage
│   │   ├── world_generator.gd          # Voronoi biomes + spanning tree + Exit logic
│   │   ├── chunk_builder.gd            # 3D IKEA cell geometry & multi-part furniture
│   │   ├── intro_sequence.gd           # Parking lot -> sliding doors -> anomaly swap
│   │   ├── day_night_manager.gd        # Ceiling light cycle, PA warning, fog & alarm
│   │   ├── harvestable_prop.gd         # Yield vs. Noise vs. Speed harvesting logic
│   │   ├── buildable_structure.gd      # Fortifications, traps, lights, beds, planters
│   │   ├── exit_door_controller.gd     # 3-stage Find & Pry Exit breach & holdout
│   │   └── game_world.gd               # Chunk streaming, noise bus, Staff director
│   ├── entities/
│   │   ├── player_controller.gd        # FPS movement, combat, beacon & build ghost
│   │   ├── player_inventory.gd         # Inventory slots, hotbar, equipment, crafting
│   │   ├── staff_entity.gd             # SCP-3008-2 procedural model & day/night AI
│   │   └── thrown_distraction.gd       # Thrown ceramic plates acoustic distraction
│   └── ui/
│       ├── ui_theme.gd                 # Shared IKEA-horror palette & styles
│       ├── main_menu.gd                # New Game (world size/seed) & Load Game UI
│       ├── settings_menu.gd            # 4-tab Settings (Audio/Video/Gameplay/Controls)
│       ├── hud.gd                      # Survival bars, noise meter, hotbar, radar
│       ├── inventory_crafting_ui.gd    # Inventory, Equipment, Crafting & Blueprints
│       ├── pause_menu.gd               # In-game Pause overlay
│       └── end_screen_ui.gd            # Game Over & Escape Victory screen
└── tests/
    ├── test_runner.tscn                # Headless Godot automated test entrypoint
    └── run_tests.gd                    # End-to-end systems verification script
```

## Key Architectural Patterns

### 1. Decoupled Signal Bus (`GameEvents`)
All cross-cutting gameplay events (time-of-day shifts, noise events, inventory changes, Staff combat state, Exit beacon pings, holdout updates, notifications) flow through `GameEvents`. UI panels and audio systems subscribe to signals without polling internal world nodes.

### 2. Data-Driven Content Registries (`scripts/data/`)
All gameplay balance and content definitions live in four dedicated autoload scripts:
- **Adding a new Resource / Tool / Weapon / Structure**: Add a single entry in `scripts/data/item_database.gd`.
- **Adding a new Crafting Recipe**: Append `_add(...)` in `scripts/data/recipe_database.gd`.
- **Adding a new Harvestable Furniture Prop**: Register it in `scripts/data/prop_database.gd` and reference its ID in any biome's `props` table.
- **Adding a new IKEA Department / Biome**: Add a biome entry in `scripts/data/biome_database.gd` with `depth_min`, `depth_max`, floor/wall/light palette, and weighted props. `WorldGenerator` automatically picks it up.

### 3. Deterministic Chunk Streaming + Delta Persistence
`WorldGenerator.generate(seed, grid_size)` deterministically builds the entire logical store grid in milliseconds. `GameWorld` streams a `7×7` window of 3D chunks around the player (`CHUNK_VIEW_RADIUS = 3`), freeing distant geometry while persisting only compact player-modified deltas (`harvested_props`, `opened_doors`, `placed_structures`, `exit_state`) inside `user://saves/<save_id>.json`.

### 4. Acoustic Noise & Yield vs. Noise vs. Speed
Every action (`PlayerController`, `HarvestableProp`, `ThrownDistraction`, `BuildableStructure`, `ExitDoorController`) routes sound through `GameWorld.emit_noise(pos, radius, loudness, source_tag)`. Nearby player-built **Sound-Dampening Foam Panels** dynamically attenuate non-alarm radius by 45% before broadcasting to patrolling `StaffEntity` listeners.

### 5. Procedural Audio Synthesis (`ProceduralSynth`)
All music tracks and SFX are generated cleanly as 16-bit PCM `AudioStreamWAV` resources at runtime and cached in `AudioManager`. To swap any procedural track or SFX with recorded `.ogg`/`.wav` assets later, simply return `load("res://assets/audio/...")` inside `AudioManager._get_sfx_stream()` or `AudioManager.set_music_scene()`.
