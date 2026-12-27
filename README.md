# SCP-3008: Endless Store

A first-person 3D horror survival crafting game built in **Godot 4.8** inspired by [SCP-3008 ("A Perfectly Normal, Regular Old IKEA")](https://scp-wiki.wikidot.com/scp-3008).

Scavenge mundane home goods across procedurally generated IKEA departments, balance **Yield vs. Noise vs. Speed** when disassembling furniture, fortify safe rooms before the ceiling lights snap off, survive encounters with **SCP-3008-2 ("Staff")**, and complete the 3-stage **"Find & Pry"** escape sequence.

---

## Core Features

### Procedural Infinite Store & Save System
- **Selectable World Size**: Choose presets (**Small 12×12**, **Medium 20×20**, **Large 30×30**, **Huge 44×44**) or tune a custom grid size (`10×10` to `48×48` cells at 12m per cell) plus optional custom seeds.
- **Voronoi + Braided Corridor Generator (`WorldGenerator`)**: Partitions the store into distinct IKEA department biomes with guaranteed 100% reachability, yellow showroom floor arrows, department signage, locked **Employee Only** backrooms, and a deep dark **Self-Serve Warehouse** containing the **Sealed Fire Exit**.
- **7 IKEA Biomes**:
  - **Living Rooms** (sofas, bookshelves, desks, curtains, mirrors, flat-pack boxes)
  - **Bedrooms** (hardwood bed frames, mattresses, wardrobes, mirrors)
  - **Kitchens & Dining** (oak tables, kitchen islands, cookware & ceramics, LEDs)
  - **Lighting & Home Decor** (LED kiosks, botanical potted plants & soil, mirrors)
  - **Food Court & Bistro** (warm Swedish Meatballs, Hot Dogs, Lingonberry Jam, Bottled Water)
  - **Self-Serve Warehouse** (towering steel pallet racks, bulk fasteners, wrapped pallets, warehouse office tool cabinets)
  - **Employee Only Backrooms** (locked behind Tier 2 Crowbar doors — First Aid Kits, Batteries, Power Tool Parts, Staff Lockers)
- **Scripted Lore Intro**: Fresh worlds begin outside in a normal evening parking lot facing the blue-and-yellow big-box entrance (`MÖBEL-3008`). Walk through the automatic sliding glass doors into the reception showroom — once the outside world leaves your line of sight, the entrance silently vanishes into endless aisles.
- **Persistent Save & Load**: Human-readable versioned JSON saves (`user://saves/*.json`) preserving player stats, inventory, equipment, day/night time, harvested furniture deltas, opened locked doors, fortifications, planter growth, and Exit breach state.

### Yield vs. Noise vs. Speed Harvesting & 4-Tier Tool Progression
Every furniture prop balances **Primary Action (`LMB` Smash — fast, loud, lower yield)** against **Secondary Action (`RMB` Quiet Disassemble — slower, whisper-quiet, higher yield + bonus intact fasteners)**:
- **Tier 0 (Improvised)**: *Bare Hands / Stomping*, *Broken Table Leg / Heavy Book*
- **Tier 1 (Basic Disassembly)**: *Scavenged Allen Wrench* (disposable silent unscrewing), *Makeshift Hammer* (fast & loud), *Glass-Shard Utility Knife* (clean fabric/foam/wiring harvesting + bleed)
- **Tier 2 (Demolition & Precision)**: *Scrap Crowbar* (breaches locked Employee Only doors & crates), *Improvised Hacksaw / Wire Cutters*, *Reinforced Screwdriver Set*
- **Tier 3 (Power Tools)**: *Cordless Drill* (strips rooms in seconds at loud whine cost), *Reciprocating Saw / Angle Grinder* (cuts cast iron, security crates, and the Sealed Exit with sparks & massive noise)

### Day/Night Ceiling Light Cycle & SCP-3008-2 ("Staff")
- **Ceiling Lights = Clock**: Bright buzzing fluorescent lighting marks daytime; a PA closing chime and flickering tubes warn of dusk before overhead breakers clunk OFF into claustrophobic darkness.
- **Staff AI**: Tall, disproportionate, faceless humanoids in striped yellow-and-blue uniforms patrol passively during the day and turn relentlessly hostile at night — hunting by sight and acoustic noise, smashing player barricades, and chanting *"The store is now closed, please exit the building."*
- **Stealth, Combat & Counterplay**: Craft a **Staff Uniform Disguise** (from Staff-dropped Uniform Fabric & Name Tags) to cut daytime aggro range, hide inside **Cardboard Hiding Boxes**, muffle crafting with **Sound-Dampening Foam Panels**, throw **Broken Ceramic Plates** as loud distractions, set **Glass Noise Chimes** & **Perimeter Alarms**, dazzle Staff with **Battery LED Spotlights**, or shock them with a **Wired Stun Baton**.

### Dynamic Procedural Audio & Adaptive Music
- Pure GDScript PCM synthesis (`ProceduralSynth` + `AudioManager`) with separate **Master**, **Music**, and **FX** audio buses.
- Smoothly crossfades music between `menu`, `intro_outside`, `peaceful_day` (uncanny retail Muzak + fluorescent hum), `dusk_warning`, `night_tension`, `combat`, `holdout`, and `victory`.

### Endgame: Escaping SCP-3008 ("Find & Pry")
1. **Locate (Exit Beacon)**: Craft the *Exit Beacon* (`Wiring & LED Bulbs`, `Batteries`, `Tubular Steel`, `Ceramics & Cast Iron`, `Glass`) and follow its intensifying audio pings & HUD compass bearing.
2. **Breach (Sealed Fire Exit / Loading Bay)**: Locate the magnetically locked steel doors inside a deep dark Self-Serve Warehouse and bring a Tier 3 *Reciprocating Saw / Angle Grinder*, Tier 2 *Scrap Crowbar*, and *2× Extra Batteries*.
3. **Survive the Holdout**: Starting the cut triggers massive sparks, flashing red emergency lights, a store-closing alarm, and relentless Staff waves for 2–3 minutes. Fortify a perimeter with stockpiled walls, scaffolding, spotlights, and traps until the doors burst open into real daylight!

### 4-Tab Settings Menu
Accessible from both the Main Menu and Pause Menu (persisted in `user://settings.cfg`):
- **Audio**: Separate sliders for Master, Music, and FX volume + test chime.
- **Video**: Display Mode (`Fullscreen`, `Windowed`, `Borderless Windowed`), Resolution dropdown (`1280×720` up to `3840×2160`), V-Sync, Lighting Quality, and Brightness.
- **Gameplay**: FOV, Mouse Sensitivity, Invert Y, Head Bob, Difficulty, Day/Night Cycle length, Exit Holdout duration, Subtitles, and Noise Meter toggle.
- **Controls**: Interactive keyboard/mouse keybind remapping for every action with predefined defaults and a one-click **Restore Default Keybinds** button.

---

## Running the Game

1. Open the project folder in **Godot 4.8** (`project.godot`).
2. Press **F5** (or click **Run Project**) to launch `res://scenes/main.tscn`.

### Running Automated Verification Tests (Headless)
```powershell
godot --headless --path . res://tests/test_runner.tscn
```

---

## Default Controls

| Action | Default Binding |
|---|---|
| Move | `W` `A` `S` `D` |
| Jump / Sprint / Crouch | `Space` / `Shift` / `C` |
| Smash / Attack / Place Structure | `LMB` |
| Quiet Disassemble / Throw Plate / Cancel Build | `RMB` |
| Interact / Pickup / Rest / Harvest Planter / Breach Exit | `E` |
| Inventory, Crafting & Fortifications | `Tab` |
| Toggle Build Mode / Rotate Structure | `B` / `R` (`Scroll` cycles blueprint) |
| Toggle Flashlight / Exit Beacon | `F` (`Shift+F` toggles Beacon anytime) |
| Hotbar Slots | `1`–`9` or `Scroll` |
| Quick Save / Pause Menu | `F5` / `Esc` |

---

## Extending the Project

See [ARCHITECTURE.md](ARCHITECTURE.md) for a detailed developer guide covering autoloads, data registries, world generation, chunk streaming, AI states, and how to add new biomes, items, tools, recipes, or structures cleanly.
