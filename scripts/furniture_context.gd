class_name FurnitureContext
extends RefCounted

## Room-level placement helper. Keeps furniture inside the room, away from
## door/window clearances and previous solid pieces, and anchors tabletop items
## to the real world-space bounds of their support surface.

var builder: WorldBuilder
var room: Dictionary
var prefix: String
var wall_inset: float = 0.0
var occupied: Array[Rect2] = []
var reserved: Array[Rect2] = []
var tall_clearance: Array[Rect2] = []
var openings: Array[Dictionary] = []
var surface_items: Dictionary = {}
var wall_decor: Dictionary = {"north": [], "south": [], "west": [], "east": []}

func _init(world_builder: WorldBuilder, room_bounds: Dictionary, label_prefix: String, inset: float = 0.0) -> void:
	builder = world_builder
	room = room_bounds
	prefix = label_prefix
	wall_inset = inset

var center_x: float:
	get:
		return (float(room["x_min"]) + float(room["x_max"])) * 0.5
var center_z: float:
	get:
		return (float(room["z_min"]) + float(room["z_max"])) * 0.5
var width: float:
	get:
		return float(room["x_max"]) - float(room["x_min"])
var depth: float:
	get:
		return float(room["z_max"]) - float(room["z_min"])

func reserve(x: float, z: float, w: float, d: float) -> void:
	reserved.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))

func reserve_window(side: String, along: float) -> void:
	var half := 0.9
	var zone_depth := 0.5
	if side == "north":
		tall_clearance.append(Rect2(along - half, float(room["z_max"]) - zone_depth, half * 2.0, zone_depth))
	elif side == "south":
		tall_clearance.append(Rect2(along - half, float(room["z_min"]), half * 2.0, zone_depth))
	elif side == "west":
		tall_clearance.append(Rect2(float(room["x_min"]), along - half, zone_depth, half * 2.0))
	else:
		tall_clearance.append(Rect2(float(room["x_max"]) - zone_depth, along - half, zone_depth, half * 2.0))
	openings.append({"side": side, "along": along, "half_width": 1.15})

func reserve_door(side: String, along: float) -> void:
	var wall_offset := 0.75
	var strip_width := 1.35
	var min_dim := minf(width, depth)
	var toward_center := minf(2.1, maxf(1.4, min_dim * 0.32))
	if side == "north":
		reserve(along, float(room["z_max"]) - wall_offset, strip_width, 1.5)
		reserve(along, float(room["z_max"]) - wall_offset - toward_center, strip_width, toward_center)
	elif side == "south":
		reserve(along, float(room["z_min"]) + wall_offset, strip_width, 1.5)
		reserve(along, float(room["z_min"]) + wall_offset + toward_center, strip_width, toward_center)
	elif side == "west":
		reserve(float(room["x_min"]) + wall_offset, along, 1.5, strip_width)
		reserve(float(room["x_min"]) + wall_offset + toward_center, along, toward_center, strip_width)
	else:
		reserve(float(room["x_max"]) - wall_offset, along, 1.5, strip_width)
		reserve(float(room["x_max"]) - wall_offset - toward_center, along, toward_center, strip_width)
	openings.append({"side": side, "along": along, "half_width": 0.65})

func reserve_openings_and_path(doors: Array, windows: Array) -> void:
	for door in doors:
		reserve_door(str(door["side"]), float(door["along"]))
	for window in windows:
		reserve_window(str(window["side"]), float(window["along"]))

func _rects_overlap(a: Rect2, b: Rect2) -> bool:
	return a.position.x < b.end.x and a.end.x > b.position.x and a.position.y < b.end.y and a.end.y > b.position.y

func _is_rect_free(r: Rect2, edge_inset: float, check_occupied: bool = true) -> bool:
	if r.position.x < float(room["x_min"]) + edge_inset or r.end.x > float(room["x_max"]) - edge_inset:
		return false
	if r.position.y < float(room["z_min"]) + edge_inset or r.end.y > float(room["z_max"]) - edge_inset:
		return false
	for other in reserved:
		if _rects_overlap(r, other):
			return false
	if check_occupied:
		for other in occupied:
			if _rects_overlap(r, other):
				return false
	return true

func is_free(x: float, z: float, w: float, d: float, margin: float = 0.04) -> bool:
	var r := Rect2(x - w * 0.5 - margin, z - d * 0.5 - margin, w + margin * 2.0, d + margin * 2.0)
	return _is_rect_free(r, 0.015)

func reserve_footprint(x: float, z: float, w: float, d: float) -> void:
	occupied.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))

func place_floor(model: String, x: float, z: float, yaw: float, scale: Variant = 1.0, options: Dictionary = {}) -> Node3D:
	var solid := bool(options.get("solid", true))
	var clearance := bool(options.get("clearance", solid))
	var fp := AssetLibrary.footprint(model, yaw, scale)
	if clearance and solid and not is_free(x, z, fp.x, fp.y):
		return null
	var label := str(options.get("label_prefix", prefix))
	var root := builder.add_floor_prop(model, x, z, yaw, scale, builder.next_prop_label(label), solid, bool(options.get("cast_shadow", true)))
	if root == null:
		return null
	if solid:
		var b := builder.bounds_of(root)
		var actual := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		var catalog: Dictionary = AssetLibrary.MODEL_FOOTPRINTS.get(model, {"height": 0.6})
		var scale_y := float(scale.y) if scale is Vector3 else float(scale)
		var is_tall := float(catalog.get("height", 0.6)) * scale_y > 0.85
		var tall_blocked := false
		if is_tall:
			for zone in tall_clearance:
				if _rects_overlap(actual, zone):
					tall_blocked = true
					break
		if tall_blocked or not _is_rect_free(actual, 0.004):
			builder.remove_instance(root)
			return null
		occupied.append(actual)
	return root

func place_floor_any(model: String, spots: Array, scale: Variant = 1.0, options: Dictionary = {}) -> Node3D:
	for spot in spots:
		var root := place_floor(model, float(spot["x"]), float(spot["z"]), float(spot["yaw"]), scale, options)
		if root != null:
			return root
	return null

func place_rug(model: String, x: float, z: float, yaw: float, scale: Variant = 1.0, options: Dictionary = {}) -> Node3D:
	var label := str(options.get("label_prefix", "%s_rug" % prefix))
	var root := builder.add_floor_prop(model, x, z, yaw, scale, builder.next_prop_label(label), false, false)
	if root == null:
		return null
	var b := builder.bounds_of(root)
	var margin := float(options.get("margin", 0.02))
	var dx := 0.0
	var dz := 0.0
	if b.position.x < float(room["x_min"]) + margin:
		dx = float(room["x_min"]) + margin - b.position.x
	elif b.end.x > float(room["x_max"]) - margin:
		dx = float(room["x_max"]) - margin - b.end.x
	if b.position.z < float(room["z_min"]) + margin:
		dz = float(room["z_min"]) + margin - b.position.z
	elif b.end.z > float(room["z_max"]) - margin:
		dz = float(room["z_max"]) - margin - b.end.z
	if dx != 0.0 or dz != 0.0:
		root.position.x += dx
		root.position.z += dz
		root.force_update_transform()
	return root

func top_of(root: Node3D) -> float:
	return builder.bounds_of(root).end.y

func bounds_of(root: Node3D) -> AABB:
	return builder.bounds_of(root)

func place_on_surface(surface: Node3D, model: String, x: float, z: float, yaw: float = 0.0, scale: Variant = 1.0, y_offset: float = 0.0, options: Dictionary = {}) -> Node3D:
	if surface == null:
		return null
	var sb := builder.bounds_of(surface)
	if sb.size.x <= 0.02 or sb.size.z <= 0.02:
		return null
	var margin := minf(float(options.get("margin", 0.035)), maxf(0.004, minf(sb.size.x, sb.size.z) * 0.12))
	var surface_rect := Rect2(sb.position.x + margin, sb.position.z + margin, sb.size.x - margin * 2.0, sb.size.z - margin * 2.0)
	var fp := AssetLibrary.footprint(model, yaw, scale)
	if fp.x > surface_rect.size.x + 0.005 or fp.y > surface_rect.size.y + 0.005:
		return null
	var item_key := surface.get_instance_id()
	if not surface_items.has(item_key):
		surface_items[item_key] = []
	var items: Array = surface_items[item_key]
	var offsets := [Vector2.ZERO, Vector2(0.22, 0.0), Vector2(-0.22, 0.0), Vector2(0.0, 0.16), Vector2(0.0, -0.16), Vector2(0.34, 0.14), Vector2(-0.34, -0.14)]
	for off in offsets:
		var cx := clampf(x + off.x, surface_rect.position.x + fp.x * 0.5, surface_rect.end.x - fp.x * 0.5)
		var cz := clampf(z + off.y, surface_rect.position.y + fp.y * 0.5, surface_rect.end.y - fp.y * 0.5)
		var rect := Rect2(cx - fp.x * 0.5, cz - fp.y * 0.5, fp.x, fp.y)
		var blocked := false
		for other in items:
			if _rects_overlap(rect, other):
				blocked = true
				break
		if blocked:
			continue
		var root := builder.add_prop_on_top(model, cx, sb.end.y + y_offset, cz, yaw, scale, builder.next_prop_label("%s_item" % prefix), false)
		if root == null:
			continue
		var actual_b := builder.bounds_of(root)
		var actual_rect := Rect2(actual_b.position.x, actual_b.position.z, actual_b.size.x, actual_b.size.z)
		if actual_b.end.x > sb.end.x + 0.04 or actual_b.position.x < sb.position.x - 0.04 or actual_b.end.z > sb.end.z + 0.04 or actual_b.position.z < sb.position.z - 0.04:
			builder.remove_instance(root)
			continue
		items.append(actual_rect)
		return root
	return null

func wall_plane(side: String) -> float:
	if side == "north":
		return float(room["z_max"]) - 0.065
	if side == "south":
		return float(room["z_min"]) + 0.065
	if side == "west":
		return float(room["x_min"]) + 0.065
	return float(room["x_max"]) - 0.065

func place_wall_decor(model: String, side: String, along: float, y: float, scale: Variant = 1.0, options: Dictionary = {}) -> Node3D:
	var yaw := 0.0
	if side == "north":
		yaw = PI
	elif side == "west":
		yaw = PI * 0.5
	elif side == "east":
		yaw = -PI * 0.5
	var root := builder.add_instance(model, 0.0, 0.0, 0.0, yaw, scale, builder.next_prop_label("%s_wall" % prefix))
	if root == null:
		return null
	var b := builder.bounds_of(root)
	var target_y := y - b.get_center().y
	var target_x := 0.0
	var target_z := 0.0
	if side == "north":
		target_z = wall_plane(side) - b.end.z
		target_x = along - b.get_center().x
	elif side == "south":
		target_z = wall_plane(side) - b.position.z
		target_x = along - b.get_center().x
	elif side == "west":
		target_x = wall_plane(side) - b.position.x
		target_z = along - b.get_center().z
	else:
		target_x = wall_plane(side) - b.end.x
		target_z = along - b.get_center().z
	root.position += Vector3(target_x, target_y, target_z)
	root.force_update_transform()
	var pb := builder.bounds_of(root)
	var along_min := pb.position.x if side in ["north", "south"] else pb.position.z
	var along_max := pb.end.x if side in ["north", "south"] else pb.end.z
	for opening in openings:
		if str(opening["side"]) != side:
			continue
		var half_w := float(opening["half_width"])
		var open_along := float(opening["along"])
		if along_max > open_along - half_w - 0.12 and along_min < open_along + half_w + 0.12:
			builder.remove_instance(root)
			return null
	var decor_rect := Rect2(along_min - 0.05, pb.position.y, along_max - along_min + 0.1, pb.size.y)
	for existing in wall_decor[side]:
		if _rects_overlap(decor_rect, existing):
			builder.remove_instance(root)
			return null
	wall_decor[side].append(decor_rect)
	for child in root.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

func place_wall_fixture(model: String, side: String, along: float, y: float, scale: Variant = 1.0) -> Node3D:
	return place_wall_decor(model, side, along, y, scale, {"fixture": true})

func wall_pose(side: String, along: float, model: String, scale: Variant = 1.0, inset: float = 0.06) -> Dictionary:
	var base: Dictionary = AssetLibrary.MODEL_FOOTPRINTS.get(model, {"width": 0.7, "depth": 0.7, "height": 0.6})
	var sx := float(scale.x) if scale is Vector3 else float(scale)
	var sz := float(scale.z) if scale is Vector3 else float(scale)
	var depth_m := float(base["depth"]) * sz
	var along_extent := float(base["width"]) * sx
	if side == "north":
		return {"x": along, "z": float(room["z_max"]) - depth_m * 0.5 - inset, "yaw": PI, "along_extent": along_extent, "depth": depth_m}
	if side == "south":
		return {"x": along, "z": float(room["z_min"]) + depth_m * 0.5 + inset, "yaw": 0.0, "along_extent": along_extent, "depth": depth_m}
	if side == "west":
		return {"x": float(room["x_min"]) + depth_m * 0.5 + inset, "z": along, "yaw": PI * 0.5, "along_extent": along_extent, "depth": depth_m}
	return {"x": float(room["x_max"]) - depth_m * 0.5 - inset, "z": along, "yaw": -PI * 0.5, "along_extent": along_extent, "depth": depth_m}

func place_against_wall(model: String, side: String, along: float, scale: Variant = 1.0, options: Dictionary = {}, inset: float = 0.06) -> Node3D:
	var base: Dictionary = AssetLibrary.MODEL_FOOTPRINTS.get(model, {"width": 0.7, "depth": 0.7, "height": 0.6})
	var sx := float(scale.x) if scale is Vector3 else float(scale)
	var along_extent := float(base["width"]) * sx
	var along_is_x := side in ["north", "south"]
	var min_along := (float(room["x_min"]) if along_is_x else float(room["z_min"])) + along_extent * 0.5 + 0.12
	var max_along := (float(room["x_max"]) if along_is_x else float(room["z_max"])) - along_extent * 0.5 - 0.12
	if min_along > max_along + 0.001:
		return null
	var mid := (min_along + max_along) * 0.5
	var candidates := [clampf(along, min_along, max_along), min_along, max_along, mid]
	for candidate in candidates:
		var pose := wall_pose(side, float(candidate), model, scale, inset)
		var root := place_floor(model, float(pose["x"]), float(pose["z"]), float(pose["yaw"]), scale, options)
		if root != null:
			return root
	return null

func place_bed_against_wall(model: String, side: String, along: float, scale: Variant = 1.0, options: Dictionary = {}, inset: float = 0.06) -> Node3D:
	var base: Dictionary = AssetLibrary.MODEL_FOOTPRINTS.get(model, {"width": 2.2, "depth": 1.4, "height": 0.9})
	var sx := float(scale.x) if scale is Vector3 else float(scale)
	var sz := float(scale.z) if scale is Vector3 else float(scale)
	var length := float(base["width"]) * sx
	var bed_width := float(base["depth"]) * sz
	var yaw := PI * 0.5 if side == "north" else (-PI * 0.5 if side == "south" else (0.0 if side == "west" else PI))
	var along_is_x := side in ["north", "south"]
	var min_along := (float(room["x_min"]) if along_is_x else float(room["z_min"])) + bed_width * 0.5 + 0.12
	var max_along := (float(room["x_max"]) if along_is_x else float(room["z_max"])) - bed_width * 0.5 - 0.12
	if min_along > max_along + 0.001:
		return null
	var mid := (min_along + max_along) * 0.5
	var candidates := [clampf(along, min_along, max_along), clampf(along - 1.1, min_along, max_along), clampf(along + 1.1, min_along, max_along), min_along, max_along, mid]
	var seen := {}
	for candidate in candidates:
		var key := snappedf(float(candidate), 0.001)
		if seen.has(key):
			continue
		seen[key] = true
		var px := float(candidate)
		var pz := float(candidate)
		if side == "north":
			px = float(candidate)
			pz = float(room["z_max"]) - length * 0.5 - inset
		elif side == "south":
			px = float(candidate)
			pz = float(room["z_min"]) + length * 0.5 + inset
		elif side == "west":
			px = float(room["x_min"]) + length * 0.5 + inset
			pz = float(candidate)
		else:
			px = float(room["x_max"]) - length * 0.5 - inset
			pz = float(candidate)
		var root := place_floor(model, px, pz, yaw, scale, options)
		if root != null:
			return root
	return null

func add_ceiling_fixture(model: String, x: float, z: float, scale: float = 1.0) -> Dictionary:
	var root := builder.add_instance(model, x, GameConfig.ENVIRONMENT_CEILING_Y - 0.002, z, 0.0, scale, builder.next_prop_label("%s_ceiling" % prefix))
	if root == null:
		return {"x": x, "z": z, "bottom_y": GameConfig.ENVIRONMENT_CEILING_Y - 0.15}
	var b := builder.bounds_of(root)
	return {
		"x": (b.position.x + b.end.x) * 0.5,
		"z": (b.position.z + b.end.z) * 0.5,
		"bottom_y": b.position.y,
	}