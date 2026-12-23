class_name HouseLayout
extends RefCounted

## Deterministic residential floorplan: a central hallway with rooms on both
## sides, exterior windows and doors. Bounds use world X/Z (z_min < z_max).

var seed_value: int = 0
var origin_x: float = 0.0
var origin_z: float = 0.0
var width: float = 0.0
var depth: float = 0.0
var x_min: float = 0.0
var x_max: float = 0.0
var z_min: float = 0.0
var z_max: float = 0.0
var entry_x: float = 0.0
var entry_z: float = 0.0
var exit_x: float = 0.0
var exit_z: float = 0.0
var condition: String = "lived"
var lighting_mood: String = "warm"
var furniture_density: float = 0.85
var clutter_density: float = 0.75
var hallway: Dictionary = {}
var rooms: Array[Dictionary] = []
var spaces: Array[Dictionary] = []

static func generate(layout_origin_x: float, layout_origin_z: float, seed_value: int, cfg: GenerationConfig) -> HouseLayout:
	var layout := HouseLayout.new()
	layout.seed_value = seed_value
	layout.origin_x = layout_origin_x
	layout.origin_z = layout_origin_z
	var rng := SeededRandom.create(SeededRandom.stream_seed(seed_value, "layout"))
	layout.width = max(14.4, cfg.width)
	layout.depth = max(14.0, cfg.depth)
	var hall_width := clampf(cfg.hall_width, 1.85, 3.1)
	layout.x_min = layout_origin_x - layout.width * 0.5
	layout.x_max = layout_origin_x + layout.width * 0.5
	layout.z_min = layout_origin_z - layout.depth
	layout.z_max = layout_origin_z
	layout.entry_x = layout_origin_x
	layout.entry_z = layout.z_max
	layout.exit_x = layout_origin_x
	layout.exit_z = layout.z_min
	layout.condition = cfg.condition
	layout.lighting_mood = cfg.lighting_mood
	layout.furniture_density = cfg.furniture_density
	layout.clutter_density = cfg.clutter_density

	var hall_x_min := layout_origin_x - hall_width * 0.5
	var hall_x_max := layout_origin_x + hall_width * 0.5
	var total_rooms := clampi(cfg.room_count, 5, 7)
	var room_count := total_rooms - 1
	var left_split := 2
	var right_split := 2
	if room_count >= 5:
		left_split = 3
	if room_count >= 6:
		right_split = 3
	if rng.call() < 0.5 and room_count == 5:
		left_split = 2
		right_split = 3
	var left_strip := _split_strip("left", layout.x_min, hall_x_min, layout.z_min, layout.z_max, left_split, rng)
	var right_strip := _split_strip("right", hall_x_max, layout.x_max, layout.z_min, layout.z_max, right_split, rng)

	var hallway_bounds := _bounds(hall_x_min, hall_x_max, layout.z_min, layout.z_max)
	var drafts: Array[Dictionary] = []
	for strip in [left_strip, right_strip]:
		for seg in strip["segments"]:
			drafts.append({
				"bounds": _bounds(float(strip["x_min"]), float(strip["x_max"]), float(seg["z_min"]), float(seg["z_max"])),
				"strip": strip,
				"is_front": is_equal_approx(float(seg["z_max"]), layout.z_max),
				"archetype": "",
				"doors": [],
				"windows": [],
				"index": drafts.size(),
			})

	var front_rooms: Array[Dictionary] = []
	var back_rooms: Array[Dictionary] = []
	for d in drafts:
		if d["is_front"]:
			front_rooms.append(d)
		else:
			back_rooms.append(d)

	var living_first: bool = rng.call() < 0.5
	if front_rooms.size() >= 2:
		front_rooms[0]["archetype"] = "living" if living_first else "dining"
		front_rooms[1]["archetype"] = "dining" if living_first else "living"
	elif front_rooms.size() == 1:
		front_rooms[0]["archetype"] = "living"
	for i in range(2, front_rooms.size()):
		front_rooms[i]["archetype"] = "study"

	var sorted_back := back_rooms.duplicate()
	sorted_back.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _area(b["bounds"]) > _area(a["bounds"])
	)
	var extras: Array = []
	for candidate in ["study", "dining", "storage"]:
		var used := false
		for d in drafts:
			if d["archetype"] == candidate:
				used = true
				break
		if not used:
			extras.append(candidate)
	if extras.is_empty():
		extras = ["study", "storage"]
	var extra_order := SeededRandom.shuffled(rng, extras)
	for i in range(sorted_back.size()):
		if i == 0:
			sorted_back[i]["archetype"] = "bedroom"
		else:
			sorted_back[i]["archetype"] = str(extra_order[(i - 1) % extra_order.size()])

	if not cfg.forced_archetypes.is_empty():
		var ordered := drafts.duplicate()
		ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a["is_front"] != b["is_front"]:
				return bool(a["is_front"])
			return float(b["bounds"]["z_max"]) > float(a["bounds"]["z_max"])
		)
		for i in range(ordered.size()):
			ordered[i]["archetype"] = cfg.forced_archetypes[i % cfg.forced_archetypes.size()]
	for d in drafts:
		if str(d["archetype"]).is_empty():
			d["archetype"] = "storage"

	var hallway_doors: Array[Dictionary] = [
		{"side": "north", "along": layout_origin_x},
		{"side": "south", "along": layout_origin_x},
	]

	for draft in drafts:
		var b: Dictionary = draft["bounds"]
		var center_z := (float(b["z_min"]) + float(b["z_max"])) * 0.5
		var room_depth := float(b["z_max"]) - float(b["z_min"])
		var hall_side := "east" if str(draft["strip"]["side"]) == "left" else "west"
		var jitter_max := minf(1.2, maxf(0.0, room_depth * 0.5 - 1.45))
		var jitter: float = (rng.call() - 0.5) * jitter_max
		var door_along := clampf(center_z + jitter, float(b["z_min"]) + 0.85, float(b["z_max"]) - 0.85)
		draft["doors"].append({"side": hall_side, "along": door_along})
		hallway_doors.append({"side": "west" if str(draft["strip"]["side"]) == "left" else "east", "along": door_along})

		var exterior_side := "west" if str(draft["strip"]["side"]) == "left" else "east"
		var window_jitter_max := minf(1.0, maxf(0.0, room_depth * 0.5 - 1.6))
		var window_along: float = center_z + (rng.call() - 0.5) * window_jitter_max
		draft["windows"].append({"side": exterior_side, "along": window_along})
		if is_equal_approx(float(b["z_max"]), layout.z_max) and float(b["x_max"]) - float(b["x_min"]) >= 4.6:
			draft["windows"].append({
				"side": "north",
				"along": (float(b["x_min"]) + float(b["x_max"])) * 0.5 + (rng.call() - 0.5) * 1.0,
			})
		if is_equal_approx(float(b["z_min"]), layout.z_min) and float(b["x_max"]) - float(b["x_min"]) >= 4.6:
			draft["windows"].append({
				"side": "south",
				"along": (float(b["x_min"]) + float(b["x_max"])) * 0.5 + (rng.call() - 0.5) * 1.0,
			})

	if rng.call() < 0.55:
		var strip = left_strip if rng.call() < 0.5 else right_strip
		var strip_drafts: Array[Dictionary] = []
		for d in drafts:
			if d["strip"] == strip:
				strip_drafts.append(d)
		strip_drafts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["bounds"]["z_min"]) < float(b["bounds"]["z_min"])
		)
		if strip_drafts.size() >= 2:
			var pair_index := int(rng.call() * (strip_drafts.size() - 1))
			var lower: Dictionary = strip_drafts[pair_index]
			var upper: Dictionary = strip_drafts[pair_index + 1]
			var along_x := (float(strip["x_min"]) + float(strip["x_max"])) * 0.5
			var door_free := func(room: Dictionary, side: String) -> bool:
				for d in room["doors"]:
					if d["side"] == side:
						return false
				return absf(along_x - float(room["bounds"]["x_min"])) > 1.2 and absf(float(room["bounds"]["x_max"]) - along_x) > 1.2
			if door_free.call(lower, "north") and door_free.call(upper, "south"):
				lower["doors"].append({"side": "north", "along": along_x})
				upper["doors"].append({"side": "south", "along": along_x})

	for draft in drafts:
		var archetype := str(draft["archetype"])
		var mats := _material_choices(archetype, cfg.condition, cfg.style, rng)
		layout.rooms.append({
			"id": "%s_%d" % [archetype, int(draft["index"]) + 1],
			"archetype": archetype,
			"bounds": draft["bounds"],
			"doors": draft["doors"],
			"windows": draft["windows"],
			"wall_texture": mats["wall_texture"],
			"floor_texture": mats["floor_texture"],
			"ceiling_texture": mats["ceiling_texture"],
			"wall_tint": mats["wall_tint"],
			"floor_tint": mats["floor_tint"],
			"is_hallway": false,
		})

	var hall_mats := _material_choices("hallway", cfg.condition, cfg.style, rng)
	layout.hallway = {
		"id": "hallway",
		"archetype": "hallway",
		"bounds": hallway_bounds,
		"doors": hallway_doors,
		"windows": [],
		"wall_texture": hall_mats["wall_texture"],
		"floor_texture": hall_mats["floor_texture"],
		"ceiling_texture": hall_mats["ceiling_texture"],
		"wall_tint": hall_mats["wall_tint"],
		"floor_tint": hall_mats["floor_tint"],
		"is_hallway": true,
	}
	layout.spaces = [layout.hallway]
	layout.spaces.append_array(layout.rooms)
	return layout

static func _bounds(x_min: float, x_max: float, z_min: float, z_max: float) -> Dictionary:
	return {"x_min": x_min, "x_max": x_max, "z_min": z_min, "z_max": z_max}

static func _area(b: Dictionary) -> float:
	return (float(b["x_max"]) - float(b["x_min"])) * (float(b["z_max"]) - float(b["z_min"]))

static func _split_strip(side: String, x_min: float, x_max: float, z_min: float, z_max: float, count: int, rng: Callable) -> Dictionary:
	var strip_depth := z_max - z_min
	var cuts: Array[float] = []
	if count == 2:
		cuts.append(z_min + strip_depth * (0.43 + rng.call() * 0.14))
	else:
		cuts.append(z_min + strip_depth * (0.31 + rng.call() * 0.06))
		cuts.append(z_min + strip_depth * (0.64 + rng.call() * 0.06))
	var edges: Array[float] = [z_min]
	edges.append_array(cuts)
	edges.append(z_max)
	var segments: Array[Dictionary] = []
	for i in range(edges.size() - 1):
		segments.append({"z_min": edges[i], "z_max": edges[i + 1]})
	return {"side": side, "x_min": x_min, "x_max": x_max, "segments": segments}

static func _condition_tint(condition: String) -> Array[float]:
	if condition == "preserved":
		return [1.02, 1.0, 0.96]
	if condition == "lived":
		return [0.95, 0.91, 0.84]
	if condition == "neglected":
		return [0.8, 0.78, 0.72]
	return [0.64, 0.64, 0.6]

static func _material_choices(archetype: String, condition: String, style: String, rng: Callable) -> Dictionary:
	var def := RoomArchetypes.material_def(archetype)
	var base: Array = def["neutral_wall_tint"]
	var cond := _condition_tint(condition)
	var jitter: float = 0.94 + rng.call() * 0.12
	var walls: Array = def["wall_textures"]
	var filtered: Array = []
	if style == "oldtown":
		for t in walls:
			if str(t).begins_with("old_") or str(t).begins_with("wallpaper"):
				filtered.append(t)
	elif style == "suburban":
		for t in walls:
			if str(t).begins_with("wallpaper") or not str(t).begins_with("old_"):
				filtered.append(t)
	else:
		filtered = walls.duplicate()
	if filtered.is_empty():
		filtered = walls
	var style_tint := [1.0, 1.0, 1.0]
	if style == "oldtown":
		style_tint = [0.95, 0.9, 0.8]
	elif style == "neglected":
		style_tint = [0.86, 0.85, 0.8]
	elif style == "preserved":
		style_tint = [1.04, 1.02, 0.98]
	var wall_tint := [
		float(base[0]) * float(cond[0]) * jitter * float(style_tint[0]),
		float(base[1]) * float(cond[1]) * jitter * float(style_tint[1]),
		float(base[2]) * float(cond[2]) * jitter * float(style_tint[2]),
	]
	var floor_tint := [
		float(cond[0]) * (0.88 + rng.call() * 0.16),
		float(cond[1]) * (0.88 + rng.call() * 0.16),
		float(cond[2]) * (0.88 + rng.call() * 0.16),
	]
	return {
		"wall_texture": str(SeededRandom.pick(rng, filtered)),
		"floor_texture": str(SeededRandom.pick(rng, def["floor_textures"])),
		"ceiling_texture": str(def["ceiling_texture"]),
		"wall_tint": wall_tint,
		"floor_tint": floor_tint,
	}