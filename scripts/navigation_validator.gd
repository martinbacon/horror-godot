class_name NavigationValidator
extends RefCounted

## Grid reachability QA for generated houses. Checks that the player's
## capsule footprint can travel from the entry hallway to the exit and enter
## every room through a real doorway without a collider blocking it.

const STEP := 0.4
const RADIUS := 0.28

static func validate(level: ProceduralLevel) -> Dictionary:
	var issues: Array[Dictionary] = []
	if level == null or level.layout == null:
		return {"ok": false, "issues": [{"severity": "critical", "category": "missing_level"}], "reachable": 0, "rooms_checked": 0}
	var layout := level.layout
	var x0 := layout.x_min
	var z0 := layout.z_min
	var nx := int(ceil((layout.x_max - layout.x_min) / STEP)) + 1
	var nz := int(ceil((layout.z_max - layout.z_min) / STEP)) + 1
	var boxes: Array[Rect2] = []
	for body in level.colliders:
		if not is_instance_valid(body):
			continue
		if body.collision_layer == 0:
			continue
		var shape_node := body.get_child(0) as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			continue
		var size := (shape_node.shape as BoxShape3D).size
		var center := body.global_position
		var min_y := center.y - size.y * 0.5
		var max_y := center.y + size.y * 0.5
		if max_y <= 0.12 or min_y >= 1.62:
			continue
		var half_x := size.x * 0.5 + RADIUS
		var half_z := size.z * 0.5 + RADIUS
		boxes.append(Rect2(center.x - half_x, center.z - half_z, half_x * 2.0, half_z * 2.0))
	var blocked: Array[bool] = []
	blocked.resize(nx * nz)
	for iz in range(nz):
		for ix in range(nx):
			var x := x0 + ix * STEP
			var z := z0 + iz * STEP
			var b := false
			if x < layout.x_min + RADIUS or x > layout.x_max - RADIUS or z < layout.z_min + RADIUS or z > layout.z_max - RADIUS:
				b = true
			else:
				for rect in boxes:
					if x > rect.position.x and x < rect.end.x and z > rect.position.y and z < rect.end.y:
						b = true
						break
			blocked[iz * nx + ix] = b
	var start := _nearest_free(blocked, nx, nz, x0, z0, layout.entry_x, layout.entry_z - 1.3)
	var goal := _nearest_free(blocked, nx, nz, x0, z0, layout.exit_x, layout.exit_z + 1.0)
	if start.x < 0:
		issues.append({"severity": "critical", "category": "entry_blocked"})
		return {"ok": false, "issues": issues, "reachable": 0, "rooms_checked": 0}
	if goal.x < 0:
		issues.append({"severity": "critical", "category": "exit_blocked"})
		return {"ok": false, "issues": issues, "reachable": 0, "rooms_checked": 0}
	var visited: Array[bool] = []
	visited.resize(nx * nz)
	var queue: Array[int] = []
	var start_idx := start.y * nx + start.x
	queue.append(start_idx)
	visited[start_idx] = true
	var reachable_count := 0
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		reachable_count += 1
		var cx := current % nx
		var cz := current / nx
		for d_v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var d: Vector2i = d_v
			var nx2: int = cx + d.x
			var nz2: int = cz + d.y
			if nx2 < 0 or nz2 < 0 or nx2 >= nx or nz2 >= nz:
				continue
			var ni: int = nz2 * nx + nx2
			if visited[ni] or blocked[ni]:
				continue
			visited[ni] = true
			queue.append(ni)
	var goal_idx := goal.y * nx + goal.x
	if not visited[goal_idx]:
		issues.append({"severity": "critical", "category": "exit_unreachable"})
	var rooms_checked := 0
	for room in layout.rooms:
		rooms_checked += 1
		var b: Dictionary = room["bounds"]
		var min_ix := maxi(0, int(floor((float(b["x_min"]) + 0.4 - x0) / STEP)))
		var max_ix := mini(nx - 1, int(ceil((float(b["x_max"]) - 0.4 - x0) / STEP)))
		var min_iz := maxi(0, int(floor((float(b["z_min"]) + 0.4 - z0) / STEP)))
		var max_iz := mini(nz - 1, int(ceil((float(b["z_max"]) - 0.4 - z0) / STEP)))
		var room_reached := false
		var room_free := false
		for iz in range(min_iz, max_iz + 1):
			for ix in range(min_ix, max_ix + 1):
				var idx := iz * nx + ix
				if not blocked[idx]:
					room_free = true
				if visited[idx]:
					room_reached = true
					break
			if room_reached:
				break
		if not room_free:
			issues.append({"severity": "high", "category": "room_fully_blocked", "room": str(room["id"])})
		elif not room_reached:
			issues.append({"severity": "high", "category": "room_unreachable", "room": str(room["id"])})
	return {
		"ok": issues.is_empty(),
		"issues": issues,
		"reachable": reachable_count,
		"rooms_checked": rooms_checked,
		"grid": Vector2i(nx, nz),
	}

static func _nearest_free(blocked: Array[bool], nx: int, nz: int, x0: float, z0: float, target_x: float, target_z: float) -> Vector2i:
	var tx := clampi(int(round((target_x - x0) / STEP)), 0, nx - 1)
	var tz := clampi(int(round((target_z - z0) / STEP)), 0, nz - 1)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for iz in range(nz):
		for ix in range(nx):
			if blocked[iz * nx + ix]:
				continue
			var d := Vector2(float(ix * STEP + x0) - target_x, float(iz * STEP + z0) - target_z).length_squared()
			if d < best_d:
				best_d = d
				best = Vector2i(ix, iz)
	return best