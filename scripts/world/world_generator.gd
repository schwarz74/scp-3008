class_name WorldGenerator
extends RefCounted
## Deterministic procedural map generator for SCP-3008.
##
## Algorithm overview (3 layered stages):
##   1. Jittered Voronoi Regions: partitions the grid into IKEA department biomes
##      with radial depth weighting (Showrooms & Bistro near center; deep dark
##      Self-Serve Warehouses & Employee Only rooms further out).
##   2. Spanning-Tree + Braided Corridors: guarantees 100% reachability across
##      every room/aisle while creating realistic showroom loops, partition walls,
##      and Crowbar-locked Employee Only doorways.
##   3. Landmark & Prop Placement: guarantees a Food Court within early reach,
##      places the Sealed Fire Exit / Loading Bay deep inside a dark Warehouse
##      zone, and deterministically populates each cell with biome furniture.

const CELL_SIZE := 12.0
const CEILING_HEIGHT := 5.2

const DIR_N := 0 # -Z
const DIR_E := 1 # +X
const DIR_S := 2 # +Z
const DIR_W := 3 # -X

const DIR_OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]
const DIR_OPPOSITE: Array[int] = [DIR_S, DIR_W, DIR_N, DIR_E]

var seed_value: int = 3008
var grid_size: int = 20
var spawn_cell: Vector2i = Vector2i.ZERO
var exit_cell: Vector2i = Vector2i.ZERO
var cells: Dictionary = {} # Vector2i -> cell_data Dictionary
var biome_counts: Dictionary = {}


func generate(p_seed: int, p_grid_size: int) -> void:
	seed_value = p_seed
	grid_size = clampi(p_grid_size, 10, 60)
	cells.clear()
	biome_counts.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	spawn_cell = Vector2i(grid_size / 2, grid_size / 2)

	# Stage 1: Biome assignment via jittered Voronoi sites
	var voronoi_sites := _generate_voronoi_sites(rng)
	_assign_biomes(voronoi_sites, rng)

	# Guarantee approachable early progression: spawn is Living Rooms,
	# and at least one Food Court & one Employee Only room exist at reachable depth.
	_enforce_key_departments(rng)

	# Stage 2: Guarantee full connectivity with spanning tree + showroom loop braiding
	_carve_aisles_and_walls(rng)

	# Stage 3: Place the Sealed Fire Exit inside a deep dark Warehouse cell
	_place_sealed_exit(rng)

	# Stage 4: Mark showroom yellow floor arrows radiating along the starter tour
	_mark_guiding_arrows()

	# Stage 5: Deterministically populate furniture, racks, and locked doors
	_populate_all_cell_props(rng)


func cell_to_world(coord: Vector2i) -> Vector3:
	return Vector3(
		(coord.x - spawn_cell.x) * CELL_SIZE,
		0.0,
		(coord.y - spawn_cell.y) * CELL_SIZE
	)


func world_to_cell(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(round(world_pos.x / CELL_SIZE)) + spawn_cell.x,
		int(round(world_pos.z / CELL_SIZE)) + spawn_cell.y
	)


func get_cell(coord: Vector2i) -> Dictionary:
	return cells.get(coord, {})


func is_in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.y >= 0 and coord.x < grid_size and coord.y < grid_size


func get_exit_world_position() -> Vector3:
	return cell_to_world(exit_cell) + Vector3(0.0, 1.5, -CELL_SIZE * 0.42)


func get_spawn_world_position() -> Vector3:
	return Vector3(0.0, 1.05, 0.0)


func _generate_voronoi_sites(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	var spacing := 3.6
	var count := maxi(3, int(ceil(float(grid_size) / spacing)))
	var max_dist := float(grid_size) * 0.65

	for gy in range(count):
		for gx in range(count):
			var px := clampf((gx + 0.5 + rng.randf_range(-0.38, 0.38)) * spacing, 0.5, grid_size - 0.5)
			var py := clampf((gy + 0.5 + rng.randf_range(-0.38, 0.38)) * spacing, 0.5, grid_size - 0.5)
			var pos := Vector2(px, py)
			var radial := clampf(pos.distance_to(Vector2(spawn_cell)) / maxf(max_dist, 1.0), 0.0, 1.0)
			var biome_id := _pick_biome_for_depth(radial, rng)
			sites.append({"pos": pos, "biome": biome_id})
	return sites


func _pick_biome_for_depth(radial: float, rng: RandomNumberGenerator) -> String:
	var candidates: Array[String] = []
	var weights: Array[float] = []
	var total := 0.0

	for bid in BiomeDB.get_all_biome_ids():
		var b := BiomeDB.get_biome(bid)
		var dmin: float = float(b.get("depth_min", 0.0))
		var dmax: float = float(b.get("depth_max", 1.0))
		if radial >= dmin and radial <= dmax:
			var w: float = float(b.get("weight", 1.0))
			if bid == "self_serve_warehouse" and radial > 0.62:
				w *= 2.4 # Deep store becomes dense warehouse
			candidates.append(bid)
			weights.append(w)
			total += w

	if candidates.is_empty():
		return "showroom_living"

	var roll := rng.randf() * total
	var acc := 0.0
	for i in range(candidates.size()):
		acc += weights[i]
		if roll <= acc:
			return candidates[i]
	return candidates[candidates.size() - 1]


func _assign_biomes(sites: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for y in range(grid_size):
		for x in range(grid_size):
			var coord := Vector2i(x, y)
			var p := Vector2(x + 0.5, y + 0.5)
			var best_dist := INF
			var best_biome := "showroom_living"
			for site in sites:
				var d := p.distance_squared_to(site["pos"])
				if d < best_dist:
					best_dist = d
					best_biome = str(site["biome"])

			# Keep Employee Only rooms compact (isolated 1-2 cell backrooms)
			if best_biome == "employee_only" and rng.randf() < 0.45:
				best_biome = "self_serve_warehouse" if p.distance_to(Vector2(spawn_cell)) > grid_size * 0.35 else "showroom_kitchen"

			cells[coord] = {
				"coord": coord,
				"biome": best_biome,
				"walls": [true, true, true, true], # N, E, S, W (true = solid wall)
				"locked_doors": [false, false, false, false],
				"arrow_dir": -1,
				"is_spawn": coord == spawn_cell,
				"is_exit": false,
				"aisle_label": "%s-%02d" % [char(65 + (x % 26)), y + 1],
				"props": [],
			}


func _enforce_key_departments(rng: RandomNumberGenerator) -> void:
	# Spawn cell and immediate southern reception area = Living Rooms
	cells[spawn_cell]["biome"] = "showroom_living"
	var spawn_offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]
	for offset in spawn_offsets:
		var n: Vector2i = spawn_cell + offset
		if is_in_bounds(n):
			cells[n]["biome"] = "showroom_living" if offset.y == 0 else "showroom_bedroom"

	# Guarantee a reachable Food Court 2-3 cells away so players can find food early
	var fc_coord := spawn_cell + Vector2i(rng.randi_range(-2, 2), rng.randi_range(2, 3))
	fc_coord.x = clampi(fc_coord.x, 1, grid_size - 2)
	fc_coord.y = clampi(fc_coord.y, 1, grid_size - 2)
	cells[fc_coord]["biome"] = "food_court"
	if is_in_bounds(fc_coord + Vector2i(1, 0)):
		cells[fc_coord + Vector2i(1, 0)]["biome"] = "food_court"

	# Guarantee at least one Lighting/Decor, Kitchen, and Employee Only backroom mid-range
	var guarantees := [
		{"biome": "showroom_kitchen", "offset": Vector2i(3, -1)},
		{"biome": "lighting_decor", "offset": Vector2i(-3, 1)},
		{"biome": "employee_only", "offset": Vector2i(2, -2)},
		{"biome": "employee_only", "offset": Vector2i(-3, -3)},
	]
	for g in guarantees:
		var c: Vector2i = spawn_cell + g["offset"]
		c.x = clampi(c.x, 1, grid_size - 2)
		c.y = clampi(c.y, 1, grid_size - 2)
		if c != spawn_cell and c != fc_coord:
			cells[c]["biome"] = g["biome"]

	# Tally biome distribution for telemetry & verification
	biome_counts.clear()
	for coord in cells:
		var bid: String = str(cells[coord]["biome"])
		biome_counts[bid] = int(biome_counts.get(bid, 0)) + 1


func _carve_aisles_and_walls(rng: RandomNumberGenerator) -> void:
	# Stage 2A: Randomized Prim spanning tree over public (non-employee_only) cells first,
	# so the entire main IKEA store is navigable without having to pass through locked rooms.
	var visited: Dictionary = {spawn_cell: true}
	var frontier: Array[Dictionary] = []

	for d in range(4):
		var nb := spawn_cell + DIR_OFFSETS[d]
		if is_in_bounds(nb) and str(cells[nb]["biome"]) != "employee_only":
			frontier.append({"from": spawn_cell, "to": nb, "dir": d})

	while not frontier.is_empty():
		var idx := rng.randi() % frontier.size()
		var edge: Dictionary = frontier[idx]
		frontier.remove_at(idx)
		var to_c: Vector2i = edge["to"]
		if visited.has(to_c):
			continue
		visited[to_c] = true
		var from_c: Vector2i = edge["from"]
		var d: int = int(edge["dir"])
		_open_passage(from_c, to_c, d)

		for nd in range(4):
			var next_c := to_c + DIR_OFFSETS[nd]
			if is_in_bounds(next_c) and not visited.has(next_c) and str(cells[next_c]["biome"]) != "employee_only":
				frontier.append({"from": to_c, "to": next_c, "dir": nd})

	# Stage 2B: Attach every Employee Only room as a locked leaf off a visited neighbor
	# (and reconnect any public pockets walled off by an employee_only barrier).
	var changed := true
	while changed:
		changed = false
		for coord in cells:
			if visited.has(coord):
				continue
			for d in range(4):
				var nb: Vector2i = coord + DIR_OFFSETS[d]
				if is_in_bounds(nb) and visited.has(nb):
					_open_passage(coord, nb, d)
					if str(cells[coord]["biome"]) == "employee_only" and str(cells[nb]["biome"]) != "employee_only":
						cells[coord]["locked_doors"][d] = true
						cells[nb]["locked_doors"][DIR_OPPOSITE[d]] = true
					visited[coord] = true
					changed = true
					break

	# Stage 2C: Braiding pass — open extra passages so IKEA feels spacious & interconnected
	for y in range(grid_size):
		for x in range(grid_size):
			var c := Vector2i(x, y)
			var b_here: String = str(cells[c]["biome"])
			if b_here == "employee_only":
				continue
			for d in [DIR_E, DIR_S]:
				var nb := c + DIR_OFFSETS[d]
				if not is_in_bounds(nb):
					continue
				var b_nb: String = str(cells[nb]["biome"])
				if b_nb == "employee_only":
					continue
				var open_chance := 0.56 if b_here == b_nb else 0.24
				if b_here == "self_serve_warehouse" and b_nb == "self_serve_warehouse":
					open_chance = 0.68 # Wide warehouse aisles!
				if b_here == "food_court" and b_nb == "food_court":
					open_chance = 0.85
				if rng.randf() < open_chance:
					_open_passage(c, nb, d)

	# Ensure spawn cell has an open southern and eastern exit so the player never feels boxed in
	for d in [DIR_S, DIR_E]:
		var nb := spawn_cell + DIR_OFFSETS[d]
		if is_in_bounds(nb) and str(cells[nb]["biome"]) != "employee_only":
			_open_passage(spawn_cell, nb, d)


func _open_passage(a: Vector2i, b: Vector2i, dir_ab: int) -> void:
	cells[a]["walls"][dir_ab] = false
	cells[b]["walls"][DIR_OPPOSITE[dir_ab]] = false


func _place_sealed_exit(rng: RandomNumberGenerator) -> void:
	var min_dist := maxf(4.0, float(grid_size) * 0.36)
	var candidates: Array[Vector2i] = []
	var fallback: Vector2i = Vector2i(grid_size - 2, grid_size - 2)
	var best_dist := 0.0

	for coord in cells:
		var dist := Vector2(coord).distance_to(Vector2(spawn_cell))
		if dist > best_dist and coord.x > 0 and coord.y > 0 and coord.x < grid_size - 1 and coord.y < grid_size - 1:
			best_dist = dist
			fallback = coord
		if dist >= min_dist and coord.x > 0 and coord.y > 0 and coord.x < grid_size - 1 and coord.y < grid_size - 1:
			if str(cells[coord]["biome"]) == "self_serve_warehouse":
				candidates.append(coord)

	if candidates.is_empty():
		exit_cell = fallback
	else:
		exit_cell = candidates[rng.randi() % candidates.size()]

	# Ensure Exit cell & its immediate ring are dark high-density Self-Serve Warehouse
	cells[exit_cell]["biome"] = "self_serve_warehouse"
	cells[exit_cell]["is_exit"] = true
	# Solid north wall where the Sealed Fire Exit / Loading Bay sits!
	cells[exit_cell]["walls"][DIR_N] = true
	cells[exit_cell]["locked_doors"][DIR_N] = false
	var north_nb := exit_cell + DIR_OFFSETS[DIR_N]
	if is_in_bounds(north_nb):
		cells[north_nb]["walls"][DIR_S] = true
		cells[north_nb]["locked_doors"][DIR_S] = false

	# Guarantee south, east, and west approaches are open for tactical defense & Staff waves
	for d in [DIR_S, DIR_E, DIR_W]:
		var nb := exit_cell + DIR_OFFSETS[d]
		if is_in_bounds(nb):
			if str(cells[nb]["biome"]) == "employee_only":
				cells[nb]["biome"] = "self_serve_warehouse"
				cells[nb]["locked_doors"] = [false, false, false, false]
			_open_passage(exit_cell, nb, d)
			cells[exit_cell]["locked_doors"][d] = false
			cells[nb]["locked_doors"][DIR_OPPOSITE[d]] = false

	# Post-pass invariant: guarantee 100% of cells remain reachable after placing Exit wall
	_ensure_full_connectivity()

	# Re-tally biome counts after Exit enforcement
	biome_counts.clear()
	for coord in cells:
		var bid: String = str(cells[coord]["biome"])
		biome_counts[bid] = int(biome_counts.get(bid, 0)) + 1


func _ensure_full_connectivity() -> void:
	while true:
		var visited: Dictionary = {spawn_cell: true}
		var queue: Array[Vector2i] = [spawn_cell]
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_front()
			var walls: Array = cells[cur]["walls"]
			for d in range(4):
				if not bool(walls[d]):
					var nb := cur + DIR_OFFSETS[d]
					if is_in_bounds(nb) and not visited.has(nb):
						visited[nb] = true
						queue.append(nb)

		if visited.size() >= cells.size():
			return

		var bridged := false
		for coord in cells:
			if visited.has(coord):
				continue
			for d in range(4):
				var nb: Vector2i = coord + DIR_OFFSETS[d]
				if not is_in_bounds(nb) or not visited.has(nb):
					continue
				# Preserve the solid north wall directly behind the Sealed Fire Exit
				if (coord == exit_cell and d == DIR_N) or (nb == exit_cell and DIR_OPPOSITE[d] == DIR_N):
					continue
				_open_passage(coord, nb, d)
				if str(cells[coord]["biome"]) == "employee_only" and str(cells[nb]["biome"]) != "employee_only":
					cells[coord]["locked_doors"][d] = true
					cells[nb]["locked_doors"][DIR_OPPOSITE[d]] = true
				bridged = true
				break
			if bridged:
				break
		if not bridged:
			return


func _mark_guiding_arrows() -> void:
	# Trace a winding showroom trail from spawn_cell so players see iconic yellow floor arrows
	var cur := spawn_cell
	var visited: Dictionary = {cur: true}
	for _step in range(mini(24, grid_size * 2)):
		var walls: Array = cells[cur]["walls"]
		var locked: Array = cells[cur]["locked_doors"]
		var next_dir := -1
		for d in [DIR_S, DIR_E, DIR_W, DIR_N]:
			if not bool(walls[d]) and not bool(locked[d]):
				var nb := cur + DIR_OFFSETS[d]
				if is_in_bounds(nb) and not visited.has(nb):
					next_dir = d
					break
		if next_dir == -1:
			break
		cells[cur]["arrow_dir"] = next_dir
		cur = cur + DIR_OFFSETS[next_dir]
		visited[cur] = true


func _populate_all_cell_props(rng: RandomNumberGenerator) -> void:
	# Candidate local prop slots kept neatly around room quadrants & solid wall alcoves
	# while preserving wide central walkways connecting every open doorway!
	var slot_positions: Array[Vector3] = [
		Vector3(-3.5, 0.0, -3.5),
		Vector3(3.5, 0.0, -3.5),
		Vector3(-3.5, 0.0, 3.5),
		Vector3(3.5, 0.0, 3.5),
		Vector3(-4.2, 0.0, 0.0),
		Vector3(4.2, 0.0, 0.0),
		Vector3(0.0, 0.0, -4.2),
		Vector3(0.0, 0.0, 4.2),
	]

	for coord in cells:
		var cell: Dictionary = cells[coord]
		var biome := BiomeDB.get_biome(str(cell["biome"]))
		var prop_table: Array = biome.get("props", [])
		if prop_table.is_empty():
			continue

		var is_spawn: bool = bool(cell["is_spawn"])
		var is_exit: bool = bool(cell["is_exit"])
		var prop_list: Array = []

		var count := 2 if is_exit else (5 if is_spawn else rng.randi_range(4, 6))
		var used_slots: Array[int] = []
		var walls: Array = cell["walls"]

		for i in range(count):
			var slot_idx := -1
			for _tries in range(12):
				var cand := rng.randi() % slot_positions.size()
				if used_slots.has(cand):
					continue
				# Keep front of Sealed Exit door clear for fortifications!
				if is_exit and (cand < 2 or cand == 6):
					continue
				# Keep open doorways completely unobstructed!
				if cand == 4 and not bool(walls[DIR_W]):
					continue
				if cand == 5 and not bool(walls[DIR_E]):
					continue
				if cand == 6 and (not bool(walls[DIR_N]) or is_spawn):
					continue
				if cand == 7 and not bool(walls[DIR_S]):
					continue
				slot_idx = cand
				break
			if slot_idx == -1:
				continue
			used_slots.append(slot_idx)

			var chosen_prop_id := _pick_weighted_prop(prop_table, rng)
			# Guarantee starter spawn cell has an Allen Wrench Parts Bin + Cardboard + Bookshelf + Sofa
			if is_spawn and i == 0:
				chosen_prop_id = "allen_drop_bin"
			elif is_spawn and i == 1:
				chosen_prop_id = "cardboard_stack"
			elif is_spawn and i == 2:
				chosen_prop_id = "bookshelf"
			elif is_spawn and i == 3:
				chosen_prop_id = "sofa"

			var jitter := Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
			var local_pos := slot_positions[slot_idx] + jitter
			var rot_y := float(rng.randi() % 4) * (PI * 0.5)
			var prop_uid := "p_%d_%d_%d" % [coord.x, coord.y, i]

			prop_list.append({
				"uid": prop_uid,
				"prop_id": chosen_prop_id,
				"local_pos": local_pos,
				"rot_y": rot_y,
			})

		cell["props"] = prop_list


func _pick_weighted_prop(table: Array, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for entry in table:
		total += float(entry["weight"])
	var roll := rng.randf() * total
	var acc := 0.0
	for entry in table:
		acc += float(entry["weight"])
		if roll <= acc:
			return str(entry["id"])
	return str(table[0]["id"])
