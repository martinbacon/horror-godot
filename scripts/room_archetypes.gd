class_name RoomArchetypes
extends RefCounted

## Reusable residential room archetype library. Each archetype defines its
## material palette AND a coherent, collision-aware furniture composition
## with practical lighting anchored to the placed fixtures.

const MATERIAL_DEFS := {
	"living": {
		"wall_textures": ["old_wallpaper_wall_pt_1", "wallpaper_wall_pt_1", "old_wallpaper_wall_pt_2"],
		"floor_textures": ["wood_5", "wood_1", "hl_office_complex_style_carpet_floor_1"],
		"ceiling_texture": "old_wallpaper_wall_pt_1_plain",
		"neutral_wall_tint": [0.92, 0.86, 0.77],
	},
	"bedroom": {
		"wall_textures": ["old_wallpaper_wall_pt_2", "wallpaper_wall_pt_1", "old_wallpaper_wall_pt_1"],
		"floor_textures": ["carpet_pt_1", "wood_5", "carpet_pt_1_1"],
		"ceiling_texture": "old_wallpaper_wall_pt_1_plain",
		"neutral_wall_tint": [0.82, 0.75, 0.7],
	},
	"study": {
		"wall_textures": ["old_wallpaper_wall_pt_1_plain", "old_wallpaper_wall_pt_1", "wallpaper_wall_pt_2"],
		"floor_textures": ["wood_1", "wood_5", "carpet_pt_1_2"],
		"ceiling_texture": "old_wallpaper_wall_pt_1_plain",
		"neutral_wall_tint": [0.84, 0.78, 0.68],
	},
	"dining": {
		"wall_textures": ["wallpaper_wall_pt_1", "old_wallpaper_wall_pt_1", "old_wallpaper_wall_pt_2"],
		"floor_textures": ["wood_1", "wood_5", "carpet_pt_1_1"],
		"ceiling_texture": "old_wallpaper_wall_pt_1_plain",
		"neutral_wall_tint": [0.92, 0.84, 0.74],
	},
	"storage": {
		"wall_textures": ["old_wallpaper_wall_pt_1_plain", "old_wallpaper_wall_pt_1"],
		"floor_textures": ["tiles_floor_2", "wood_5", "tiles_floor_2"],
		"ceiling_texture": "old_wallpaper_wall_pt_1_plain",
		"neutral_wall_tint": [0.72, 0.72, 0.68],
	},
	"hallway": {
		"wall_textures": ["old_wallpaper_wall_pt_1", "wallpaper_wall_pt_1", "old_wallpaper_wall_pt_2"],
		"floor_textures": ["wood_5", "wood_1", "tiles_floor_2"],
		"ceiling_texture": "old_wallpaper_wall_pt_1_plain",
		"neutral_wall_tint": [0.88, 0.8, 0.7],
	},
}

static func material_def(archetype: String) -> Dictionary:
	return MATERIAL_DEFS.get(archetype, MATERIAL_DEFS["living"])

static func furnish_room(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	ctx.reserve_openings_and_path(spec["doors"], spec["windows"])
	var archetype := str(spec["archetype"])
	match archetype:
		"living":
			return _furnish_living(ctx, spec)
		"bedroom":
			return _furnish_bedroom(ctx, spec)
		"study":
			return _furnish_study(ctx, spec)
		"dining":
			return _furnish_dining(ctx, spec)
		"storage":
			return _furnish_storage(ctx, spec)
		"hallway":
			return _furnish_hallway(ctx, spec)
	return []

static func _pick(rng: Callable, values: Array) -> Variant:
	return SeededRandom.pick(rng, values)

static func _sides(rng: Callable) -> Array[String]:
	var arr: Array[String] = ["north", "south", "west", "east"]
	var out: Array[String] = []
	for item in SeededRandom.shuffled(rng, arr):
		out.append(str(item))
	return out

static func wall_yaw(side: String) -> float:
	if side == "north":
		return PI
	if side == "south":
		return 0.0
	if side == "west":
		return PI * 0.5
	return -PI * 0.5

static func _along_is_x(side: String) -> bool:
	return side == "north" or side == "south"

static func _inward(side: String) -> Vector3:
	if side == "north":
		return Vector3(0, 0, -1)
	if side == "south":
		return Vector3(0, 0, 1)
	if side == "west":
		return Vector3(1, 0, 0)
	return Vector3(-1, 0, 0)

static func _opposite(side: String) -> String:
	if side == "north":
		return "south"
	if side == "south":
		return "north"
	if side == "west":
		return "east"
	return "west"

static func _bc(root: Node3D, ctx: FurnitureContext) -> Vector2:
	var b := ctx.bounds_of(root)
	return Vector2((b.position.x + b.end.x) * 0.5, (b.position.z + b.end.z) * 0.5)

static func _furn_density(spec: Dictionary) -> float:
	return float(spec.get("furniture_density", 0.85))

static func _clutter_count(spec: Dictionary, count: int) -> int:
	return maxi(1, int(round(float(count) * float(spec.get("clutter_density", 0.75)))))

static func _opening_list(spec: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in spec["doors"]:
		out.append({"side": str(d["side"]), "along": float(d["along"]), "half_width": 0.65})
	for w in spec["windows"]:
		out.append({"side": str(w["side"]), "along": float(w["along"]), "half_width": 1.15})
	return out

static func _wall_spot_free(spec: Dictionary, side: String, along: float, half_width: float) -> bool:
	for opening in _opening_list(spec):
		if str(opening["side"]) == side and absf(float(opening["along"]) - along) < float(opening["half_width"]) + half_width + 0.12:
			return false
	return true

static func _add_wall_decor_set(ctx: FurnitureContext, spec: Dictionary, preferred: Array, count: int) -> void:
	var rng: Callable = spec["rng"]
	var sides := ["north", "south", "west", "east"]
	var target := maxi(1, int(round(float(count) * float(spec.get("clutter_density", 0.75)))))
	var placed := 0
	var used: Array[String] = []
	for _attempt in range(40):
		if placed >= target:
			break
		var side := str(_pick(rng, sides))
		var along_is_x := _along_is_x(side)
		var min_a := (float(ctx.room["x_min"]) if along_is_x else float(ctx.room["z_min"])) + 0.8
		var max_a := (float(ctx.room["x_max"]) if along_is_x else float(ctx.room["z_max"])) - 0.8
		if max_a <= min_a:
			continue
		var along: float = min_a + rng.call() * (max_a - min_a)
		if not _wall_spot_free(spec, side, along, 0.45):
			continue
		var unused: Array = []
		for candidate in preferred:
			if not used.has(str(candidate)):
				unused.append(candidate)
		var model := str(_pick(rng, unused if not unused.is_empty() else preferred))
		var y := 2.35 if model == "vent_3" else (1.9 if model in ["clock_1", "clock_2"] else 1.72)
		var scale_v := 0.85 if model.begins_with("poster") else (0.95 if model == "painting_1" else 1.0)
		var root := ctx.place_wall_decor(model, side, along, y, scale_v)
		if root != null:
			placed += 1
			used.append(model)

static func _clutter_on_table(ctx: FurnitureContext, surface: Node3D, rng: Callable, count: int, y_offset: float = 0.0) -> void:
	if surface == null:
		return
	var sb := ctx.bounds_of(surface)
	if sb.size.x <= 0.08 or sb.size.z <= 0.08:
		return
	var models := ["glass_bottle_1", "glass_bottle_2", "canned_food_3", "canned_food_4", "plate_mp_1", "open_book_mp_1", "notebook_1", "book_mp_1", "book_mp_2", "book_mp_3", "book_mp_4"]
	var placed := 0
	for _attempt in range(count * 3):
		if placed >= count:
			break
		var model := str(_pick(rng, models))
		var x: float = sb.position.x + sb.size.x * (0.18 + rng.call() * 0.64)
		var z: float = sb.position.z + sb.size.z * (0.18 + rng.call() * 0.64)
		var yaw: float = rng.call() * PI * 2.0
		var scale_v := 0.85 if model == "plate_mp_1" else (1.0 if model.begins_with("book") else 0.95)
		var offset := y_offset + (0.0 if model.begins_with("glass_bottle") or model.begins_with("canned") else 0.006)
		if ctx.place_on_surface(surface, model, x, z, yaw, scale_v, offset, {"margin": 0.02}) != null:
			placed += 1

static func _ceiling_key_spec(archetype: String, anchor: Dictionary, flicker: String) -> Dictionary:
	var key: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING[archetype]["key"]
	return {
		"x": float(anchor["x"]),
		"y": clampf(float(anchor["bottom_y"]) - 0.05, 2.2, 2.86),
		"z": float(anchor["z"]),
		"color": key["color"],
		"intensity": float(key["intensity"]),
		"range": float(key["range"]),
		"kind": "spot",
		"dir": Vector3(0, -1, 0),
		"angle": float(key["angle"]),
		"exponent": float(key["exponent"]),
		"role": "key",
		"source": "%s_ceiling" % archetype,
		"flicker": flicker,
		"shadow": true,
	}

static func _fixture_lamp_spec(ctx: FurnitureContext, lamp_root: Node3D, tuning: Dictionary, source: String) -> Dictionary:
	var b := ctx.bounds_of(lamp_root)
	return {
		"x": (b.position.x + b.end.x) * 0.5,
		"y": clampf(b.end.y - 0.05, 0.5, 1.9),
		"z": (b.position.z + b.end.z) * 0.5,
		"color": tuning["color"],
		"intensity": float(tuning["intensity"]),
		"range": float(tuning["range"]),
		"kind": "point",
		"role": "practical",
		"source": source,
		"flicker": "none",
	}

static func _screen_glow_spec(ctx: FurnitureContext, screen_root: Node3D, tuning: Dictionary, inward: Vector3) -> Dictionary:
	var b := ctx.bounds_of(screen_root)
	return {
		"x": (b.position.x + b.end.x) * 0.5 + inward.x * 0.34,
		"y": clampf((b.position.y + b.end.y) * 0.5, 0.6, 1.7),
		"z": (b.position.z + b.end.z) * 0.5 + inward.z * 0.34,
		"color": tuning["color"],
		"intensity": float(tuning["intensity"]),
		"range": float(tuning["range"]),
		"kind": "point",
		"role": "screen",
		"source": "crt_screen",
		"flicker": "none",
	}

static func _window_spill_specs(spec: Dictionary, archetype: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING[archetype]
	if not profile.has("window") or spec["windows"].is_empty():
		return out
	var tuning: Dictionary = profile["window"]
	var openings: Array = spec["windows"].slice(0, 2)
	var gain := 0.74 if openings.size() > 1 else 1.0
	var room: Dictionary = spec["bounds"]
	for index in range(openings.size()):
		var opening: Dictionary = openings[index]
		var side := str(opening["side"])
		var inward := _inward(side)
		var x := float(opening["along"])
		var z := float(opening["along"])
		if side in ["west", "east"]:
			x = (float(room["x_min"]) if side == "west" else float(room["x_max"])) + inward.x * 0.4
		if side in ["north", "south"]:
			z = (float(room["z_max"]) if side == "north" else float(room["z_min"])) + inward.z * 0.4
		out.append({
			"x": x, "y": 1.6, "z": z,
			"color": tuning["color"],
			"intensity": float(tuning["intensity"]) * gain,
			"range": float(tuning["range"]),
			"kind": "point", "role": "window",
			"source": "exterior_window_%d" % index,
			"flicker": "none",
		})
	return out

static func _place_ceiling_light(ctx: FurnitureContext, archetype: String, model: String, x: float, z: float, scale_v: float, condition: String, rng: Callable, flicker_override: String = "") -> Dictionary:
	var anchor := ctx.add_ceiling_fixture(model, x, z, scale_v)
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING[archetype]
	var flicker := flicker_override
	if flicker.is_empty():
		flicker = LightingProfiles.roll_flicker(rng, float(profile["key"]["flicker_chance"]), condition)
	return _ceiling_key_spec(archetype, anchor, flicker)

# ---------------------------------------------------------------------------
# Living room
# ---------------------------------------------------------------------------

static func _furnish_living(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	var rng: Callable = spec["rng"]
	var order := _sides(rng)
	var scale_v := 0.94
	var sofa: Node3D = null
	var sofa_side := "north"
	var sofa_model := str(_pick(rng, ["sofa_1", "sofa_4", "sofa_3"]))
	for side in order:
		var along: float = ctx.center_x + (rng.call() - 0.5) * maxf(0.0, ctx.width - 3.2) if _along_is_x(side) else ctx.center_z + (rng.call() - 0.5) * maxf(0.0, ctx.depth - 3.2)
		sofa = ctx.place_against_wall(sofa_model, side, along, scale_v, {"cast_shadow": true})
		if sofa != null:
			sofa_side = side
			break
	if sofa == null:
		sofa = ctx.place_against_wall("sofa_3", order[0], ctx.center_x if _along_is_x(order[0]) else ctx.center_z, 0.9, {"cast_shadow": true})
		sofa_side = order[0]

	var front_dir := -1.0 if sofa_side == "north" else (1.0 if sofa_side == "south" else 0.0)
	var front_dir_x := 1.0 if sofa_side == "west" else (-1.0 if sofa_side == "east" else 0.0)
	var coffee_table: Node3D = null
	if sofa != null:
		var sofa_c := _bc(sofa, ctx)
		var lateral_x := 1.0 if front_dir != 0.0 else 0.0
		var lateral_z := 1.0 if front_dir_x != 0.0 else 0.0
		for distance in [1.08, 1.22, 1.36]:
			if coffee_table != null:
				break
			for slide in [0.0, 0.45, -0.45, 0.9, -0.9]:
				if coffee_table != null:
					break
				for table_scale in [0.9, 0.8]:
					var cx: float = sofa_c.x + front_dir_x * float(distance) + lateral_x * float(slide)
					var cz: float = sofa_c.y + front_dir * float(distance) + lateral_z * float(slide)
					coffee_table = ctx.place_floor("coffee_table_1", cx, cz, wall_yaw(sofa_side), table_scale, {"cast_shadow": true})
					if coffee_table != null:
						break
		if coffee_table != null:
			_clutter_on_table(ctx, coffee_table, rng, _clutter_count(spec, 4))

	var rug_x := ctx.center_x
	var rug_z := ctx.center_z
	if coffee_table != null:
		var cb := _bc(coffee_table, ctx)
		rug_x = cb.x
		rug_z = cb.y
	elif sofa != null:
		var sb := _bc(sofa, ctx)
		rug_x = sb.x + front_dir_x * 1.12
		rug_z = sb.y + front_dir * 1.12
	ctx.place_rug("carpet_mp_1", rug_x, rug_z, 0.0 if _along_is_x(sofa_side) else PI * 0.5, 0.95, {"label_prefix": "living_rug"})

	var opposite_side := _opposite(sofa_side)
	var sofa_mid_along := ctx.center_x
	if sofa != null:
		var sb2 := _bc(sofa, ctx)
		sofa_mid_along = sb2.x if _along_is_x(sofa_side) else sb2.y
	var tv_console: Node3D = ctx.place_against_wall("tv_table_1", opposite_side, sofa_mid_along, 0.96, {"cast_shadow": true})
	if tv_console == null:
		tv_console = ctx.place_against_wall("tv_table_4", opposite_side, sofa_mid_along, 0.88, {"cast_shadow": true})
	var tv_root: Node3D = null
	if tv_console != null:
		var tc := _bc(tv_console, ctx)
		var console_along_x := _along_is_x(opposite_side)
		tv_root = ctx.place_on_surface(tv_console, "tv_mp_1", tc.x, tc.y, wall_yaw(opposite_side), 0.96)
		ctx.place_on_surface(tv_console, "vhs_tape_1", tc.x + (0.38 if console_along_x else 0.0), tc.y + (0.08 if console_along_x else 0.38), rng.call() * PI, 1.0)
		var top_book_yaw: float = rng.call() * 0.5
		var top_book := ctx.place_on_surface(tv_console, "book_mp_4", tc.x - (0.4 if console_along_x else 0.0), tc.y - (0.0 if console_along_x else 0.4), top_book_yaw, 1.0)
		if top_book != null:
			var bb := ctx.bounds_of(top_book)
			var console_top := ctx.bounds_of(tv_console).end.y
			var next_book := str(_pick(rng, AssetLibrary.BOOK_MODELS))
			ctx.place_on_surface(tv_console, next_book, (bb.position.x + bb.end.x) * 0.5, (bb.position.z + bb.end.z) * 0.5, top_book_yaw + (rng.call() - 0.5) * 0.16, 0.68, bb.end.y - console_top + 0.001)

	var armchair: Node3D = null
	if _furn_density(spec) > 0.55:
		var table_c := Vector2(ctx.center_x, ctx.center_z)
		if coffee_table != null:
			table_c = _bc(coffee_table, ctx)
		elif sofa != null:
			var sb3 := _bc(sofa, ctx)
			table_c = Vector2(sb3.x + front_dir_x * 1.08, sb3.y + front_dir * 1.08)
		var side_axis_z := front_dir_x != 0.0
		var table_bounds := ctx.bounds_of(coffee_table) if coffee_table != null else AABB()
		var table_half := 0.31
		if coffee_table != null:
			table_half = (table_bounds.size.z if side_axis_z else table_bounds.size.x) * 0.5
		var base_offset := table_half + 0.99 * 0.9 * 0.5 + 0.14
		var axial := Vector2(0, 1) if side_axis_z else Vector2(1, 0)
		var lateral := Vector2(1, 0) if side_axis_z else Vector2(0, 1)
		for sign_v in [1.0, -1.0]:
			if armchair != null:
				break
			for extra in [0.0, 0.2, 0.4, 0.6, 0.85]:
				if armchair != null:
					break
				for slide in [0.0, -0.45, 0.45, -0.8, 0.8]:
					if armchair != null:
						break
					var ax: float = table_c.x + axial.x * float(sign_v) * (base_offset + float(extra)) + lateral.x * float(slide)
					var az: float = table_c.y + axial.y * float(sign_v) * (base_offset + float(extra)) + lateral.y * float(slide)
					var ayaw := atan2(table_c.x - ax, table_c.y - az)
					armchair = ctx.place_floor("armchair_1", ax, az, ayaw, 0.9, {"cast_shadow": true})
		if armchair == null:
			var wall_sides := ["north", "south"] if side_axis_z else ["west", "east"]
			var along := table_c.x if side_axis_z else table_c.y
			for side in wall_sides:
				armchair = ctx.place_against_wall("armchair_1", str(side), along, 0.9, {"cast_shadow": true})
				if armchair != null:
					break

	var storage_side := "east" if sofa_side == "north" else ("west" if sofa_side == "south" else ("north" if sofa_side == "west" else "south"))
	var cabinet: Node3D = null
	if _furn_density(spec) > 0.5:
		var cab_along := ctx.center_x - 0.7 if _along_is_x(storage_side) else ctx.center_z - 0.7
		cabinet = ctx.place_against_wall("display_cabinet_mp_1", storage_side, cab_along, 1.0, {"cast_shadow": true})
		if cabinet == null:
			var cab_along2 := ctx.center_x + 0.7 if _along_is_x(storage_side) else ctx.center_z + 0.7
			cabinet = ctx.place_against_wall("shelf_mp_2", storage_side, cab_along2, 1.0, {"cast_shadow": true})
	if cabinet != null:
		var cb2 := _bc(cabinet, ctx)
		var cab_along_x := _along_is_x(storage_side)
		ctx.place_on_surface(cabinet, "photo_frame_mp_1", cb2.x + (0.12 if cab_along_x else 0.02), cb2.y + (0.0 if cab_along_x else 0.12), wall_yaw(storage_side) + (rng.call() - 0.5) * 0.3, 0.85)
		ctx.place_on_surface(cabinet, "glass_bottle_1", cb2.x - (0.16 if cab_along_x else 0.02), cb2.y - (0.0 if cab_along_x else 0.16), 0.0, 0.9)

	var side_table_side := "west"
	for candidate in order:
		if candidate != sofa_side and candidate != opposite_side:
			side_table_side = candidate
			break
	var side_lamp: Node3D = null
	if _furn_density(spec) > 0.6:
		var side_along := ctx.center_x + 1.8 if _along_is_x(side_table_side) else ctx.center_z + 1.8
		var side_table := ctx.place_against_wall("bedside_table_1", side_table_side, side_along, 1.0, {"cast_shadow": true})
		if side_table != null:
			var sc := _bc(side_table, ctx)
			side_lamp = ctx.place_on_surface(side_table, "lamp_0", sc.x, sc.y, wall_yaw(side_table_side), 1.2)
			ctx.place_on_surface(side_table, "photo_frame_mp_2", sc.x + (0.14 if _along_is_x(side_table_side) else 0.0), sc.y + (0.0 if _along_is_x(side_table_side) else 0.14), wall_yaw(side_table_side) + 0.2, 0.85)

	_add_wall_decor_set(ctx, spec, ["painting_1", "clock_1", "photo_frame_mp_2", "poster_cx_5"], 3)
	var door0: Dictionary = spec["doors"][0] if not spec["doors"].is_empty() else {"side": "north", "along": ctx.center_x}
	ctx.place_wall_fixture("light_switch_1", str(door0["side"]), float(door0["along"]) + 0.72, 1.25)
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING["living"]
	var lights: Array[Dictionary] = [
		_place_ceiling_light(ctx, "living", str(_pick(rng, ["ceiling_lamp_1_on", "ceiling_lamp_2_on"])), ctx.center_x, ctx.center_z, 1.0, str(spec["condition"]), rng),
	]
	if side_lamp != null and profile.has("lamp"):
		lights.append(_fixture_lamp_spec(ctx, side_lamp, profile["lamp"], "living_table_lamp"))
	if tv_root != null and profile.has("screen"):
		lights.append(_screen_glow_spec(ctx, tv_root, profile["screen"], _inward(opposite_side)))
	lights.append_array(_window_spill_specs(spec, "living"))
	return lights

# ---------------------------------------------------------------------------
# Bedroom
# ---------------------------------------------------------------------------

static func _furnish_bedroom(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	var rng: Callable = spec["rng"]
	var order := _sides(rng)
	var bed_model := str(_pick(rng, ["bed_5", "bed_4", "bed_1", "bed_4"]))
	var bed: Node3D = null
	var bed_side := "north"
	for side in order:
		var along := ctx.center_x if _along_is_x(side) else ctx.center_z
		bed = ctx.place_bed_against_wall(bed_model, side, along, 0.9, {"cast_shadow": true})
		if bed != null:
			bed_side = side
			break
	var lamp_roots: Array[Node3D] = []
	if bed != null:
		var bb := ctx.bounds_of(bed)
		var bed_c := Vector2((bb.position.x + bb.end.x) * 0.5, (bb.position.z + bb.end.z) * 0.5)
		var along_x := _along_is_x(bed_side)
		var head_x := 1.0 if bed_side == "east" else (-1.0 if bed_side == "west" else 0.0)
		var head_z := 1.0 if bed_side == "north" else (-1.0 if bed_side == "south" else 0.0)
		var bed_w := bb.size.x
		var bed_d := bb.size.z
		var length_half := (bed_w if head_x != 0.0 else bed_d) * 0.5
		var across_half := (bed_d if head_x != 0.0 else bed_w) * 0.5
		var lateral_x := 1.0 if head_z != 0.0 else 0.0
		var lateral_z := 1.0 if head_x != 0.0 else 0.0
		var pillow_scale := 0.82 if across_half >= 0.78 else 0.62
		var pillow_half_across := 0.81 * pillow_scale * 0.5
		var pillow_half_depth := 0.55 * pillow_scale * 0.5
		var pillow_spread := pillow_half_across + 0.08
		var two_pillows := across_half >= pillow_spread + pillow_half_across + 0.02
		var pillow_yaw := bed.rotation.y
		var pillow_head := maxf(0.0, length_half - 0.08 - (pillow_half_depth if two_pillows else 0.2255))
		if two_pillows:
			var idx := 0
			for lateral_v in [-1.0, 1.0]:
				var px: float = bed_c.x + head_x * pillow_head + lateral_x * pillow_spread * float(lateral_v)
				var pz: float = bed_c.y + head_z * pillow_head + lateral_z * pillow_spread * float(lateral_v)
				ctx.place_on_surface(bed, "pillow_mp_1" if idx == 0 else "pillow_mp_2", px, pz, pillow_yaw, pillow_scale)
				idx += 1
		else:
			ctx.place_on_surface(bed, "pillow_mp_1", bed_c.x + head_x * pillow_head, bed_c.y + head_z * pillow_head, pillow_yaw, 0.82)
		if _furn_density(spec) > 0.45:
			var foot := maxf(0.0, length_half - 0.38)
			ctx.place_on_surface(bed, str(_pick(rng, ["open_book_mp_1", "book_mp_4", "notebook_1"])), bed_c.x - head_x * foot, bed_c.y - head_z * foot, rng.call() * PI, 0.8)
		for lateral_v in [-1.0, 1.0]:
			var table_along: float = (bed_c.x if along_x else bed_c.y) + float(lateral_v) * (across_half + 0.35)
			var table := ctx.place_against_wall("bedside_table_1", bed_side, table_along, 0.95, {"cast_shadow": true})
			if table == null:
				continue
			var tc := _bc(table, ctx)
			var lamp := ctx.place_on_surface(table, "lamp_0", tc.x + head_x * 0.06, tc.y + head_z * 0.06, wall_yaw(bed_side), 1.2)
			if lamp != null:
				lamp_roots.append(lamp)
			var clutter_x := tc.x - head_x * 0.12
			var clutter_z := tc.y - head_z * 0.12
			if lateral_v < 0.0:
				ctx.place_on_surface(table, str(_pick(rng, AssetLibrary.BOOK_MODELS)), clutter_x, clutter_z, wall_yaw(bed_side) + PI * 0.5 + (rng.call() - 0.5) * 0.2, 0.8)
			else:
				ctx.place_on_surface(table, "photo_frame_mp_2", clutter_x, clutter_z, wall_yaw(bed_side), 0.8)
		ctx.place_rug("carpet_mp_1", bed_c.x - head_x * 0.2, bed_c.y - head_z * 0.2, PI * 0.5 if bed_side in ["north", "south"] else 0.0, 0.9, {"label_prefix": "bedroom_rug"})
		var head_wall_along := bed_c.x if _along_is_x(bed_side) else bed_c.y
		if _wall_spot_free(spec, bed_side, head_wall_along, 0.75):
			ctx.place_wall_decor(str(_pick(rng, ["painting_1", "photo_frame_mp_2"])), bed_side, head_wall_along, 1.9, 0.95)
		var other: Array[String] = []
		for s in order:
			if s != bed_side:
				other.append(s)
		if other.size() > 0:
			var wardrobe_side := other[0]
			var wardrobe := ctx.place_against_wall("wardrobe_mp_1", wardrobe_side, ctx.center_x if _along_is_x(wardrobe_side) else ctx.center_z, 1.0, {"cast_shadow": true})
			if wardrobe != null:
				var wc := _bc(wardrobe, ctx)
				ctx.place_on_surface(wardrobe, str(_pick(rng, ["cardboard_box_2", "book_mp_8"])), wc.x, wc.y, 0.1, 0.6)
		if other.size() > 1 and _furn_density(spec) > 0.5:
			var dresser_side := other[1]
			var dresser := ctx.place_against_wall("tv_table_4", dresser_side, ctx.center_x if _along_is_x(dresser_side) else ctx.center_z, 0.9, {"cast_shadow": true})
			if dresser == null:
				dresser = ctx.place_against_wall("shelf_mp_2", dresser_side, ctx.center_x if _along_is_x(dresser_side) else ctx.center_z, 1.0, {"cast_shadow": true})
			if dresser != null:
				var dc := _bc(dresser, ctx)
				var dx_axis := _along_is_x(dresser_side)
				var items := [
					{"model": "photo_frame_mp_2", "offset": -0.36, "yaw": wall_yaw(dresser_side) + 0.15, "scale": 0.9},
					{"model": "glass_bottle_2", "offset": 0.05, "yaw": 0.0, "scale": 0.85},
					{"model": str(_pick(rng, AssetLibrary.BOOK_MODELS)), "offset": 0.34, "yaw": wall_yaw(dresser_side) + 0.4, "scale": 0.9},
				]
				for item in items:
					ctx.place_on_surface(dresser, str(item["model"]), dc.x + (float(item["offset"]) if dx_axis else 0.0), dc.y + (0.0 if dx_axis else float(item["offset"])), float(item["yaw"]), float(item["scale"]))
	_add_wall_decor_set(ctx, spec, ["photo_frame_mp_2", "clock_2", "painting_1", "poster_cx_15"], 2)
	var door0: Dictionary = spec["doors"][0] if not spec["doors"].is_empty() else {"side": "north", "along": ctx.center_x}
	ctx.place_wall_fixture("light_switch_1", str(door0["side"]), float(door0["along"]) + 0.72, 1.25)
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING["bedroom"]
	var lights: Array[Dictionary] = [
		_place_ceiling_light(ctx, "bedroom", "ceiling_lamp_2_on", ctx.center_x, ctx.center_z, 0.9, str(spec["condition"]), rng),
	]
	if profile.has("lamp"):
		for lamp in lamp_roots:
			lights.append(_fixture_lamp_spec(ctx, lamp, profile["lamp"], "bedside_lamp"))
	lights.append_array(_window_spill_specs(spec, "bedroom"))
	return lights

# ---------------------------------------------------------------------------
# Study
# ---------------------------------------------------------------------------

static func _furnish_study(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	var rng: Callable = spec["rng"]
	var order := _sides(rng)
	var desk: Node3D = null
	var desk_side := "north"
	for side in order:
		var along := ctx.center_x if _along_is_x(side) else ctx.center_z
		desk = ctx.place_against_wall(str(_pick(rng, ["table_large_2", "table_large_3"])), side, along, 0.92, {"cast_shadow": true})
		if desk != null:
			desk_side = side
			break
	var desk_lamp: Node3D = null
	if desk != null:
		var dc := _bc(desk, ctx)
		var yaw := wall_yaw(desk_side)
		var along_vec := Vector2(1, 0) if _along_is_x(desk_side) else Vector2(0, 1)
		var inward2 := Vector2(_inward(desk_side).x, _inward(desk_side).z)
		var point := func(along_off: float, in_off: float) -> Vector2:
			return dc + along_vec * along_off + inward2 * in_off
		var monitor: Vector2 = point.call(0.0, 0.0)
		ctx.place_on_surface(desk, "computer_1", monitor.x, monitor.y, yaw, 0.85)
		var lamp_p: Vector2 = point.call(0.55, 0.06)
		desk_lamp = ctx.place_on_surface(desk, "lamp_0", lamp_p.x, lamp_p.y, yaw, 1.2)
		var note_p: Vector2 = point.call(-0.54, 0.18)
		ctx.place_on_surface(desk, "notebook_1", note_p.x, note_p.y, yaw + 0.22, 0.9)
		var book_p: Vector2 = point.call(-0.54, -0.16)
		ctx.place_on_surface(desk, "open_book_mp_1", book_p.x, book_p.y, yaw + 0.08, 0.8)
		for pull_out in [0.92, 0.82, 0.72]:
			var chair := ctx.place_floor(str(_pick(rng, ["chair_mp_3", "chair_mp_4"])), dc.x + inward2.x * pull_out, dc.y + inward2.y * pull_out, yaw + PI, 0.95)
			if chair != null:
				break
	var other: Array[String] = []
	for s in order:
		if s != desk_side:
			other.append(s)
	if other.size() > 0:
		var shelf_side := other[0]
		var shelf := ctx.place_against_wall("shelf_mp_2", shelf_side, ctx.center_x if _along_is_x(shelf_side) else ctx.center_z, 1.0, {"cast_shadow": true})
		if shelf != null:
			var sc := _bc(shelf, ctx)
			var sax := _along_is_x(shelf_side)
			ctx.place_on_surface(shelf, str(_pick(rng, AssetLibrary.BOOK_MODELS)), sc.x - (0.17 if sax else 0.0), sc.y - (0.0 if sax else 0.17), 0.2, 0.95)
			ctx.place_on_surface(shelf, "cardboard_box_1", sc.x + (0.16 if sax else 0.0), sc.y + (0.0 if sax else 0.16), -0.2, 0.55)
			ctx.place_on_surface(shelf, "notebook_1", sc.x - (0.15 if sax else 0.0), sc.y - (0.0 if sax else 0.15), rng.call(), 0.85)
	if other.size() > 1 and _furn_density(spec) > 0.5:
		var cabinet_side := other[1]
		var cab_along := ctx.center_x + 0.8 if _along_is_x(cabinet_side) else ctx.center_z + 0.8
		var cabinet := ctx.place_against_wall("display_cabinet_mp_1", cabinet_side, cab_along, 0.95, {"cast_shadow": true})
		if cabinet != null:
			var cc := _bc(cabinet, ctx)
			ctx.place_wall_decor("clock_2", cabinet_side, cc.x if _along_is_x(cabinet_side) else cc.y, 2.45, 1.0)
			ctx.place_on_surface(cabinet, str(_pick(rng, AssetLibrary.BOOK_MODELS)), cc.x, cc.y, wall_yaw(cabinet_side) + 0.3, 0.9)
	_add_wall_decor_set(ctx, spec, ["painting_1", "clock_1", "poster_cx_5", "photo_frame_mp_2"], 3)
	var door0: Dictionary = spec["doors"][0] if not spec["doors"].is_empty() else {"side": "north", "along": ctx.center_x}
	ctx.place_wall_fixture("light_switch_1", str(door0["side"]), float(door0["along"]) + 0.72, 1.25)
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING["study"]
	var lights: Array[Dictionary] = [
		_place_ceiling_light(ctx, "study", "ceiling_lamp_1_on", ctx.center_x, ctx.center_z, 0.9, str(spec["condition"]), rng),
	]
	if desk_lamp != null and profile.has("lamp"):
		lights.append(_fixture_lamp_spec(ctx, desk_lamp, profile["lamp"], "study_desk_lamp"))
	lights.append_array(_window_spill_specs(spec, "study"))
	return lights

# ---------------------------------------------------------------------------
# Dining
# ---------------------------------------------------------------------------

static func _furnish_dining(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	var rng: Callable = spec["rng"]
	var order := _sides(rng)
	var base_yaw := 0.0 if rng.call() < 0.5 else PI * 0.5
	var table: Node3D = null
	var table_center := Vector2(ctx.center_x, ctx.center_z)
	var base: Dictionary = AssetLibrary.MODEL_FOOTPRINTS["dinner_table_1"]
	var offsets: Array[Vector2] = [
		Vector2(0, 0), Vector2(-0.7, 0), Vector2(0.7, 0), Vector2(0, -0.7), Vector2(0, 0.7),
		Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(0, -1.4), Vector2(0, 1.4),
		Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7),
	]
	var chair_span := 0.5
	for scale_v in [0.95, 0.86, 0.78]:
		if table != null:
			break
		var table_w: float = (float(base["width"]) if is_equal_approx(base_yaw, 0.0) else float(base["depth"])) * float(scale_v)
		var table_d: float = (float(base["depth"]) if is_equal_approx(base_yaw, 0.0) else float(base["width"])) * float(scale_v)
		for off in offsets:
			if table != null:
				break
			var cx: float = ctx.center_x + off.x
			var cz: float = ctx.center_z + off.y
			if not ctx.is_free(cx, cz, table_w, table_d, 0.03):
				continue
			var chair_spots := [
				Vector2(cx - table_w * 0.5 - 0.4, cz), Vector2(cx + table_w * 0.5 + 0.4, cz),
				Vector2(cx, cz - table_d * 0.5 - 0.42), Vector2(cx, cz + table_d * 0.5 + 0.42),
			]
			var all_free := true
			for spot in chair_spots:
				if not ctx.is_free(spot.x, spot.y, chair_span, chair_span, 0.02):
					all_free = false
					break
			if not all_free:
				continue
			table = ctx.place_floor("dinner_table_1", cx, cz, base_yaw, scale_v, {"cast_shadow": true, "clearance": true})
	if table != null:
		var tb := ctx.bounds_of(table)
		var tc := Vector2((tb.position.x + tb.end.x) * 0.5, (tb.position.z + tb.end.z) * 0.5)
		table_center = tc
		var hw := tb.size.x * 0.5
		var hd := tb.size.z * 0.5
		var chairs := [
			{"x": tc.x - hw - 0.4, "z": tc.y, "yaw": PI * 0.5},
			{"x": tc.x + hw + 0.4, "z": tc.y, "yaw": -PI * 0.5},
			{"x": tc.x, "z": tc.y - hd - 0.42, "yaw": 0.0},
			{"x": tc.x, "z": tc.y + hd + 0.42, "yaw": PI},
		]
		for chair in chairs:
			ctx.place_floor(str(_pick(rng, ["chair_mp_3", "chair_mp_4"])), float(chair["x"]), float(chair["z"]), float(chair["yaw"]), 0.95)
		var dining_clutter := _clutter_count(spec, 6)
		var placed_clutter := 0
		for _attempt in range(dining_clutter * 3):
			if placed_clutter >= dining_clutter:
				break
			var x: float = tc.x + (rng.call() - 0.5) * hw * 1.3
			var z: float = tc.y + (rng.call() - 0.5) * hd * 1.1
			var model := str(_pick(rng, ["plate_mp_1", "plate_mp_1", "spoon_mp_1", "fork_mp_1", "glass_bottle_1", "glass_bottle_2"]))
			if ctx.place_on_surface(table, model, x, z, rng.call() * PI * 2.0, 0.8 if model == "plate_mp_1" else 0.9, 0.006, {"margin": 0.02}) != null:
				placed_clutter += 1
	ctx.place_against_wall("display_cabinet_mp_2", order[0], ctx.center_x if _along_is_x(order[0]) else ctx.center_z, 0.95, {"cast_shadow": true})
	if _furn_density(spec) > 0.5:
		var sideboard := ctx.place_against_wall("tv_table_1", order[1], ctx.center_x if _along_is_x(order[1]) else ctx.center_z, 0.95, {"cast_shadow": true})
		if sideboard != null:
			_clutter_on_table(ctx, sideboard, rng, 4)
	ctx.place_rug("carpet_mp_1", table_center.x, table_center.y, base_yaw, 0.95, {"label_prefix": "dining_rug"})
	_add_wall_decor_set(ctx, spec, ["painting_1", "clock_1", "photo_frame_mp_2", "poster_cx_15"], 3)
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING["dining"]
	var lights: Array[Dictionary] = [
		_place_ceiling_light(ctx, "dining", "ceiling_lamp_1_on", table_center.x, table_center.y, 0.95, str(spec["condition"]), rng),
	]
	lights.append_array(_window_spill_specs(spec, "dining"))
	return lights

# ---------------------------------------------------------------------------
# Storage
# ---------------------------------------------------------------------------

static func _furnish_storage(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	var rng: Callable = spec["rng"]
	var order := _sides(rng)
	ctx.place_against_wall("metal_shelf_1", order[0], ctx.center_x if _along_is_x(order[0]) else ctx.center_z, 0.62, {"cast_shadow": true})
	ctx.place_against_wall("shelf_mp_2", order[1], (ctx.center_x - 0.6) if _along_is_x(order[1]) else (ctx.center_z - 0.6), 1.0, {"cast_shadow": true})
	ctx.place_against_wall("wardrobe_mp_1", order[1], (ctx.center_x + 0.8) if _along_is_x(order[1]) else (ctx.center_z + 0.8), 0.95, {"cast_shadow": true})
	var box_models := ["wooden_crate_8", "cardboard_box_1", "cardboard_box_2", "wooden_crate_9"]
	var box_count := 2 + int(round(2.0 * _furn_density(spec)))
	for i in range(box_count):
		var side := order[(2 + i) % 4]
		var along := (ctx.center_x if _along_is_x(side) else ctx.center_z) + (-0.9 if i % 2 == 0 else 0.9)
		ctx.place_against_wall(str(_pick(rng, box_models)), side, along, 0.85 + rng.call() * 0.15)
	var utility_spots := func(base_x: float, base_z: float) -> Array:
		return [
			{"x": base_x, "z": base_z, "yaw": rng.call() * PI},
			{"x": base_x + 0.9, "z": base_z, "yaw": rng.call() * PI},
			{"x": base_x - 0.9, "z": base_z, "yaw": rng.call() * PI},
			{"x": base_x, "z": base_z + 0.8, "yaw": rng.call() * PI},
			{"x": base_x, "z": base_z - 0.8, "yaw": rng.call() * PI},
			{"x": ctx.center_x, "z": ctx.center_z + 1.3, "yaw": rng.call() * PI},
			{"x": ctx.center_x, "z": ctx.center_z - 1.3, "yaw": rng.call() * PI},
		]
	ctx.place_floor_any("toolbox_mx_1", utility_spots.call(ctx.center_x - 0.9, ctx.center_z + 0.4), 1.0, {"cast_shadow": true})
	ctx.place_floor_any("water_barrel_1", utility_spots.call(ctx.center_x + 1.2, ctx.center_z - 0.5), 0.78, {"cast_shadow": true})
	_add_wall_decor_set(ctx, spec, ["poster_cx_5", "clock_1", "vent_3"], 2)
	return [_place_ceiling_light(ctx, "storage", "ceiling_lamp_2_on", ctx.center_x, ctx.center_z, 0.85, str(spec["condition"]), rng)]

# ---------------------------------------------------------------------------
# Hallway
# ---------------------------------------------------------------------------

static func _furnish_hallway(ctx: FurnitureContext, spec: Dictionary) -> Array[Dictionary]:
	var rng: Callable = spec["rng"]
	var long_along_x := ctx.width >= ctx.depth
	var length := ctx.width if long_along_x else ctx.depth
	var lights: Array[Dictionary] = []
	var lamp_count := clampi(int(round(length / 4.2)), 1, 3)
	for i in range(lamp_count):
		var t := (float(i) + 0.5) / float(lamp_count)
		var lx := float(ctx.room["x_min"]) + t * ctx.width if long_along_x else ctx.center_x
		var lz := ctx.center_z if long_along_x else float(ctx.room["z_min"]) + t * ctx.depth
		lights.append(_place_ceiling_light(ctx, "hallway", "ceiling_lamp_2_on", lx, lz, 0.8, str(spec["condition"]), rng, "none"))
	var runner_len := maxf(1.8, minf(length - 2.2, 5.0))
	ctx.place_rug("carpet_mp_1", ctx.center_x, ctx.center_z, 0.0 if long_along_x else PI * 0.5, Vector3(runner_len / 3.23, 1.0, 0.62), {"label_prefix": "hall_runner"})
	var long_sides: Array[String] = []
	if long_along_x:
		long_sides.append("north")
		long_sides.append("south")
	else:
		long_sides.append("west")
		long_sides.append("east")
	var console_side := str(_pick(rng, long_sides))
	var console_sides: Array[String] = []
	console_sides.append(console_side)
	for s in long_sides:
		if s != console_side:
			console_sides.append(s)
	var console_table: Node3D = null
	var console_lamp: Node3D = null
	if _furn_density(spec) > 0.4:
		var console_center := ctx.center_x if long_along_x else ctx.center_z
		for side in console_sides:
			if console_table != null:
				break
			for offset in [0.0, -1.7, 1.7, -2.9, 2.9, -4.1, 4.1]:
				console_table = ctx.place_against_wall("tv_table_1", side, console_center + offset, 0.78, {"cast_shadow": true})
				if console_table != null:
					break
	if console_table != null:
		var cc := _bc(console_table, ctx)
		var point := func(offset: float) -> Vector2:
			return Vector2(cc.x + (offset if long_along_x else 0.0), cc.y + (0.0 if long_along_x else offset))
		var lamp_p: Vector2 = point.call(-0.42)
		console_lamp = ctx.place_on_surface(console_table, "lamp_0", lamp_p.x, lamp_p.y, wall_yaw(console_side), 1.1)
		var frame_p: Vector2 = point.call(0.42)
		ctx.place_on_surface(console_table, "photo_frame_mp_2", frame_p.x, frame_p.y, wall_yaw(console_side) + 0.15, 0.85)
		var book_p: Vector2 = point.call(0.1)
		ctx.place_on_surface(console_table, str(_pick(rng, AssetLibrary.BOOK_MODELS)), book_p.x, book_p.y, wall_yaw(console_side) + PI * 0.5, 0.85)
	if _furn_density(spec) > 0.55 and ctx.width >= 2.45 and console_sides.size() > 1:
		ctx.place_against_wall("display_cabinet_mp_1", console_sides[1], ctx.center_x if long_along_x else ctx.center_z, 0.85, {"cast_shadow": true})
	_add_wall_decor_set(ctx, spec, ["photo_frame_mp_2", "painting_1", "clock_2", "poster_cx_15"], 4)
	var outlet_base := (ctx.center_x if long_along_x else ctx.center_z) + 1.2
	for delta in [0.0, -0.8, 0.8, -1.6, 1.6, -2.4, 2.4, -3.2, 3.2]:
		var candidate: float = outlet_base + float(delta)
		if _wall_spot_free(spec, long_sides[0], candidate, 0.12):
			ctx.place_wall_fixture("electrical_outlet_1", long_sides[0], candidate, 0.35)
			break
	var door0: Dictionary = spec["doors"][0] if not spec["doors"].is_empty() else {"side": "north", "along": ctx.center_x}
	ctx.place_wall_fixture("light_switch_1", str(door0["side"]), float(door0["along"]) + 0.75, 1.25)
	var profile: Dictionary = LightingProfiles.ARCHETYPE_LIGHTING["hallway"]
	if not lights.is_empty():
		var flicker := LightingProfiles.roll_flicker(rng, float(profile["key"]["flicker_chance"]), str(spec["condition"]))
		if flicker != "none":
			var target := int(rng.call() * lights.size()) % lights.size()
			lights[target]["flicker"] = flicker
	if console_lamp != null and profile.has("lamp"):
		lights.append(_fixture_lamp_spec(ctx, console_lamp, profile["lamp"], "hall_console_lamp"))
	return lights
