class_name HouseBuilder
extends RefCounted

## Builds a seeded residential house: shell, real door/window openings, open
## door leaves, furnished room archetypes, practical lighting and pickups.

const DOOR_MODELS := ["door_1_loose", "door_2_loose", "door_3_loose"]

static func build(parent: Node3D, seed_value: int, origin_x: float, origin_z: float, config: GenerationConfig, bridges: Dictionary = {}) -> Dictionary:
	var layout := HouseLayout.generate(origin_x, origin_z, seed_value, config)
	var builder := WorldBuilder.new(parent)
	builder.root.name = "House_%d" % seed_value
	var actual_bridges := bridges if not bridges.is_empty() else {"north": 0.44, "south": 0.22}
	_build_shell(builder, layout, actual_bridges)
	var lights: Array[Dictionary] = []
	var contexts: Array[FurnitureContext] = []
	for i in range(layout.spaces.size()):
		var space: Dictionary = layout.spaces[i]
		var ctx := FurnitureContext.new(builder, space["bounds"], str(space["id"]), 0.0)
		contexts.append(ctx)
		var rng := SeededRandom.create(SeededRandom.stream_seed(seed_value, "furnish:%s:%d" % [str(space["id"]), i]))
		var spec := {
			"archetype": str(space["archetype"]),
			"bounds": space["bounds"],
			"doors": space["doors"],
			"windows": space["windows"],
			"rng": rng,
			"condition": layout.condition,
			"furniture_density": layout.furniture_density,
			"clutter_density": layout.clutter_density,
		}
		var room_lights := RoomArchetypes.furnish_room(ctx, spec)
		for light in room_lights:
			light["room_id"] = str(space["id"])
			lights.append(light)

	var key_room: Dictionary = {}
	for room in layout.rooms:
		if str(room["archetype"]) == "study":
			key_room = room
			break
	if key_room.is_empty():
		for room in layout.rooms:
			if str(room["archetype"]) == "bedroom":
				key_room = room
				break
	if key_room.is_empty() and not layout.rooms.is_empty():
		key_room = layout.rooms[layout.rooms.size() - 1]
	if not key_room.is_empty():
		var idx := layout.spaces.find(key_room)
		if idx >= 0:
			_place_pickup(builder, contexts[idx], "key_mp_2", "key", "level_key_%d" % seed_value, 1.8)
	var battery_room: Dictionary = {}
	for room in layout.rooms:
		if str(room["archetype"]) == "living":
			battery_room = room
			break
	if battery_room.is_empty():
		for room in layout.rooms:
			if str(room["archetype"]) == "study":
				battery_room = room
				break
	if battery_room.is_empty() and not layout.rooms.is_empty():
		battery_room = layout.rooms[0]
	if not battery_room.is_empty():
		var idx2 := layout.spaces.find(battery_room)
		if idx2 >= 0:
			_place_pickup(builder, contexts[idx2], "battery_mp_1", "battery", "level_battery_%d" % seed_value, 1.8)

	return {
		"layout": layout,
		"builder": builder,
		"lights": lights,
		"pickups": builder.pickups.duplicate(),
	}

static func _window_opening(along: float, start: float) -> Dictionary:
	return {"offset": along - start, "width": 1.45, "bottom": 0.95, "top": 2.25, "kind": "window"}

static func _door_opening(along: float, start: float, width: float = 1.08) -> Dictionary:
	return {"offset": along - start, "width": width, "bottom": 0.0, "top": 2.1, "kind": "door"}

static func _build_shell(builder: WorldBuilder, layout: HouseLayout, bridges: Dictionary) -> void:
	var hall: Dictionary = layout.hallway
	for space in layout.spaces:
		var b: Dictionary = space["bounds"]
		var cx := (float(b["x_min"]) + float(b["x_max"])) * 0.5
		var cz := (float(b["z_min"]) + float(b["z_max"])) * 0.5
		var w := float(b["x_max"]) - float(b["x_min"])
		var d := float(b["z_max"]) - float(b["z_min"])
		builder.add_floor_surface(cx, cz, w, d, str(space["floor_texture"]), "%s_floor" % str(space["id"]), GameConfig.ENVIRONMENT_FLOOR_Y, _tint(space["floor_tint"]), true)
		var wall_tint: Array = space["wall_tint"]
		var ceil_tint := Color(clampf(float(wall_tint[0]) * 0.72 + 0.08, 0.0, 1.0), clampf(float(wall_tint[1]) * 0.72 + 0.08, 0.0, 1.0), clampf(float(wall_tint[2]) * 0.72 + 0.08, 0.0, 1.0))
		builder.add_ceiling_surface(cx, cz, w, d, str(space["ceiling_texture"]), "%s_ceiling" % str(space["id"]), 2.995, ceil_tint)

	var north_bridge := maxf(0.0, float(bridges.get("north", 0.0)))
	var south_bridge := maxf(0.0, float(bridges.get("south", 0.0)))
	if north_bridge > 0.02:
		builder.add_floor_surface(layout.origin_x, layout.z_max + north_bridge * 0.5, 1.16, north_bridge, str(hall["floor_texture"]), "north_threshold", GameConfig.ENVIRONMENT_FLOOR_Y, _tint(hall["floor_tint"]), true)
	if south_bridge > 0.02:
		builder.add_floor_surface(layout.origin_x, layout.z_min - south_bridge * 0.5, 1.16, south_bridge, str(hall["floor_texture"]), "south_threshold", GameConfig.ENVIRONMENT_FLOOR_Y, _tint(hall["floor_tint"]), true)

	# Exterior walls, segmented per space so each room shows its own wallpaper.
	for space in layout.spaces:
		var b: Dictionary = space["bounds"]
		if is_equal_approx(float(b["z_max"]), layout.z_max):
			var openings: Array = []
			if bool(space["is_hallway"]):
				openings.append(_door_opening(layout.origin_x, float(b["x_min"]), 1.16))
			for win in space["windows"]:
				if str(win["side"]) == "north":
					openings.append(_window_opening(float(win["along"]), float(b["x_min"])))
			builder.add_wall_run("x", layout.z_max, float(b["x_min"]), float(b["x_max"]), str(space["wall_texture"]), "%s_north" % str(space["id"]), openings, _tint(space["wall_tint"]))
		if is_equal_approx(float(b["z_min"]), layout.z_min):
			var openings: Array = []
			if bool(space["is_hallway"]):
				openings.append(_door_opening(layout.origin_x, float(b["x_min"]), 1.16))
			for win in space["windows"]:
				if str(win["side"]) == "south":
					openings.append(_window_opening(float(win["along"]), float(b["x_min"])))
			builder.add_wall_run("x", layout.z_min, float(b["x_min"]), float(b["x_max"]), str(space["wall_texture"]), "%s_south" % str(space["id"]), openings, _tint(space["wall_tint"]))
		if is_equal_approx(float(b["x_min"]), layout.x_min):
			if float(b["x_max"]) - float(b["x_min"]) >= 0.2:
				var openings: Array = []
				for win in space["windows"]:
					if str(win["side"]) == "west":
						openings.append(_window_opening(float(win["along"]), float(b["z_min"])))
				builder.add_wall_run("z", layout.x_min, float(b["z_min"]), float(b["z_max"]), str(space["wall_texture"]), "%s_west" % str(space["id"]), openings, _tint(space["wall_tint"]))
		if is_equal_approx(float(b["x_max"]), layout.x_max):
			if float(b["x_max"]) - float(b["x_min"]) >= 0.2:
				var openings: Array = []
				for win in space["windows"]:
					if str(win["side"]) == "east":
						openings.append(_window_opening(float(win["along"]), float(b["z_min"])))
				builder.add_wall_run("z", layout.x_max, float(b["z_min"]), float(b["z_max"]), str(space["wall_texture"]), "%s_east" % str(space["id"]), openings, _tint(space["wall_tint"]))

	var hall_bounds: Dictionary = hall["bounds"]
	var left_rooms: Array[Dictionary] = []
	var right_rooms: Array[Dictionary] = []
	for room in layout.rooms:
		var rb: Dictionary = room["bounds"]
		if is_equal_approx(float(rb["x_max"]), float(hall_bounds["x_min"])):
			left_rooms.append(room)
		elif is_equal_approx(float(rb["x_min"]), float(hall_bounds["x_max"])):
			right_rooms.append(room)

	_build_hall_wall_side(builder, layout, hall, left_rooms, float(hall_bounds["x_min"]), "east", "hall_west_wall", -0.006)
	_build_hall_wall_side(builder, layout, hall, right_rooms, float(hall_bounds["x_max"]), "west", "hall_east_wall", 0.006)
	_add_open_door_leaves(builder, layout, hall, left_rooms, right_rooms)

	var strips := [
		{"rooms": left_rooms, "start": layout.x_min, "end": float(hall_bounds["x_min"])},
		{"rooms": right_rooms, "start": float(hall_bounds["x_max"]), "end": layout.x_max},
	]
	for strip in strips:
		var sorted_rooms: Array[Dictionary] = []
		for room_item in strip["rooms"]:
			sorted_rooms.append(room_item)
		sorted_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["bounds"]["z_min"]) < float(b["bounds"]["z_min"]))
		for i in range(sorted_rooms.size() - 1):
			var lower: Dictionary = sorted_rooms[i]
			var upper: Dictionary = sorted_rooms[i + 1]
			var boundary_z := float(lower["bounds"]["z_max"])
			var openings: Array = []
			var seen := {}
			for door in lower["doors"]:
				if str(door["side"]) == "north":
					var off := float(door["along"]) - float(strip["start"])
					var key := int(round(off * 100.0))
					if not seen.has(key):
						seen[key] = true
						openings.append(_door_opening(float(door["along"]), float(strip["start"]), 0.98))
			for door in upper["doors"]:
				if str(door["side"]) == "south":
					var off2 := float(door["along"]) - float(strip["start"])
					var key2 := int(round(off2 * 100.0))
					if not seen.has(key2):
						seen[key2] = true
						openings.append(_door_opening(float(door["along"]), float(strip["start"]), 0.98))
			openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["offset"]) < float(b["offset"]))
			builder.add_wall_run("x", boundary_z, float(strip["start"]), float(strip["end"]), str(lower["wall_texture"]), "partition_%s_%s" % [str(lower["id"]), str(upper["id"])], openings, _tint(lower["wall_tint"]), {
				"texture": str(upper["wall_texture"]),
				"tint": _tint(upper["wall_tint"]),
				"offset_z": 0.006,
			})

static func _build_hall_wall_side(builder: WorldBuilder, layout: HouseLayout, hall: Dictionary, rooms: Array[Dictionary], wall_x: float, door_side: String, label: String, offset_x: float) -> void:
	var sorted: Array[Dictionary] = []
	for room_item in rooms:
		sorted.append(room_item)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["bounds"]["z_min"]) < float(b["bounds"]["z_min"]))
	for room in sorted:
		var rb: Dictionary = room["bounds"]
		var openings: Array = []
		for d in room["doors"]:
			if str(d["side"]) == door_side:
				openings.append(_door_opening(float(d["along"]), float(rb["z_min"]), 1.08))
		openings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["offset"]) < float(b["offset"]))
		builder.add_wall_run("z", wall_x, float(rb["z_min"]), float(rb["z_max"]), str(hall["wall_texture"]), "%s_%s" % [label, str(room["id"])], openings, _tint(hall["wall_tint"]), {
			"texture": str(room["wall_texture"]),
			"tint": _tint(room["wall_tint"]),
			"offset_x": offset_x,
		})

static func _add_open_door_leaves(builder: WorldBuilder, layout: HouseLayout, hall: Dictionary, left_rooms: Array[Dictionary], right_rooms: Array[Dictionary]) -> void:
	var door_rng := SeededRandom.create(SeededRandom.stream_seed(layout.seed_value, "door-leaves"))
	var hall_bounds: Dictionary = hall["bounds"]
	var li := 0
	for room in left_rooms:
		for door in room["doors"]:
			if str(door["side"]) != "east":
				continue
			var model := str(DOOR_MODELS[int(door_rng.call() * DOOR_MODELS.size()) % DOOR_MODELS.size()])
			_add_open_leaf(builder, model, float(hall_bounds["x_min"]), float(door["along"]) - 0.52, 0.0, "left_door_leaf_%d_%s" % [li, str(room["id"])], float(door["along"]) - 0.63)
		li += 1
	var ri := 0
	for room in right_rooms:
		for door in room["doors"]:
			if str(door["side"]) != "west":
				continue
			var model2 := str(DOOR_MODELS[int(door_rng.call() * DOOR_MODELS.size()) % DOOR_MODELS.size()])
			_add_open_leaf(builder, model2, float(hall_bounds["x_max"]), float(door["along"]) + 0.52, PI, "right_door_leaf_%d_%s" % [ri, str(room["id"])], float(door["along"]) + 0.63)
		ri += 1

static func _add_open_leaf(builder: WorldBuilder, model: String, hinge_x: float, hinge_z: float, yaw: float, label: String, clear_edge_z: float) -> void:
	var leaf := builder.add_instance(model, hinge_x, 0.0, hinge_z, yaw, Vector3(1.04, 1.0, 1.0), label)
	if leaf == null:
		return
	var b := builder.bounds_of(leaf)
	# Park the open slab flush against the outside of the frame jamb so it
	# never eats into the usable doorway width.
	if clear_edge_z < hinge_z:
		leaf.position.z += clear_edge_z - b.end.z
	else:
		leaf.position.z += clear_edge_z - b.position.z
	leaf.force_update_transform()
	var b2 := builder.bounds_of(leaf)
	builder.add_box_collider(label, b2.position, b2.end, false)

static func _tint(arr: Variant) -> Color:
	if arr is Color:
		return arr
	var list: Array = arr
	return Color(clampf(float(list[0]), 0.0, 1.5), clampf(float(list[1]), 0.0, 1.5), clampf(float(list[2]), 0.0, 1.5))

static func _place_pickup(builder: WorldBuilder, ctx: FurnitureContext, model: String, item_id: String, id: String, scale_v: float) -> bool:
	var b: Dictionary = ctx.room
	var center_x := (float(b["x_min"]) + float(b["x_max"])) * 0.5
	var center_z := (float(b["z_min"]) + float(b["z_max"])) * 0.5
	var spots: Array[Dictionary] = [
		{"x": center_x, "z": center_z},
		{"x": center_x + 0.95, "z": center_z}, {"x": center_x - 0.95, "z": center_z},
		{"x": center_x, "z": center_z + 0.95}, {"x": center_x, "z": center_z - 0.95},
		{"x": center_x + 1.25, "z": center_z + 1.05}, {"x": center_x - 1.25, "z": center_z - 1.05},
		{"x": float(b["x_min"]) + 0.65, "z": float(b["z_min"]) + 0.65},
		{"x": float(b["x_max"]) - 0.65, "z": float(b["z_min"]) + 0.65},
		{"x": float(b["x_min"]) + 0.65, "z": float(b["z_max"]) - 0.65},
		{"x": float(b["x_max"]) - 0.65, "z": float(b["z_max"]) - 0.65},
	]
	var grid: Array[Dictionary] = []
	var step := 0.45
	var x := float(b["x_min"]) + 0.5
	while x <= float(b["x_max"]) - 0.5 + 0.001:
		var z := float(b["z_min"]) + 0.5
		while z <= float(b["z_max"]) - 0.5 + 0.001:
			grid.append({"x": x, "z": z})
			z += step
		x += step
	grid.sort_custom(func(a: Dictionary, c: Dictionary) -> bool:
		var da := Vector2(float(a["x"]) - center_x, float(a["z"]) - center_z).length()
		var dc := Vector2(float(c["x"]) - center_x, float(c["z"]) - center_z).length()
		return da < dc
	)
	spots.append_array(grid)
	for clearance in [0.8, 0.62]:
		for spot in spots:
			if not ctx.is_free(float(spot["x"]), float(spot["z"]), clearance, clearance, 0.05):
				continue
			var root := builder.add_floor_prop(model, float(spot["x"]), float(spot["z"]), 0.4, scale_v, builder.next_prop_label("pickup_%s" % id), false, false)
			if root == null:
				continue
			builder.add_pickup(root, id, item_id)
			ctx.reserve_footprint(float(spot["x"]), float(spot["z"]), 0.75, 0.75)
			return true
	return false