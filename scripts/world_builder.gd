class_name WorldBuilder
extends RefCounted

## Shared shell/prop builder for the safe house and procedural residential
## levels. Architecture is assembled from textured boxes with matching simple
## collision; detailed furniture is instanced from the original GLB pack.

var root: Node3D
var prop_root: Node3D
var collider_root: Node3D
var colliders: Array[StaticBody3D] = []
var pickups: Array[Dictionary] = []
var medkits: Array[Dictionary] = []
var prop_count: int = 0
var is_structural: bool = true

const WALL_THICKNESS := 0.12
const WALL_HEIGHT := 3.0

func _init(parent: Node3D) -> void:
	root = Node3D.new()
	root.name = "BuiltWorld"
	parent.add_child(root)
	prop_root = Node3D.new()
	prop_root.name = "Props"
	root.add_child(prop_root)
	collider_root = Node3D.new()
	collider_root.name = "Collision"
	root.add_child(collider_root)

func next_prop_label(prefix: String) -> String:
	prop_count += 1
	return "%s_%d" % [prefix, prop_count]

func add_visual_box(size: Vector3, pos: Vector3, mat: Material, label: String, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

func add_box_collider(label: String, min_v: Vector3, max_v: Vector3, structural: bool = true, parent: Node = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "col_%s" % label
	body.collision_layer = GameConfig.WORLD_LAYER
	body.collision_mask = 0
	body.set_meta("collider_label", label)
	body.set_meta("structural", structural)
	var center := (min_v + max_v) * 0.5
	var size := max_v - min_v
	body.position = center
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(0.01, size.x), maxf(0.01, size.y), maxf(0.01, size.z))
	shape_node.shape = shape
	body.add_child(shape_node)
	(parent if parent != null else collider_root).add_child(body)
	colliders.append(body)
	return body

func add_interaction_body(owner_root: Node3D, id: String, pad: float = 0.06) -> StaticBody3D:
	var b := AssetLibrary.model_bounds_world(owner_root)
	var min_v := b.position - Vector3(pad, 0.0, pad)
	var max_v := b.end + Vector3(pad, pad, pad)
	var body := StaticBody3D.new()
	body.name = "interact_%s" % id
	body.collision_layer = GameConfig.INTERACTION_LAYER
	body.collision_mask = 0
	body.set_meta("interactable_id", id)
	body.position = (min_v + max_v) * 0.5
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(0.04, b.size.x + pad * 2.0), maxf(0.04, b.size.y + pad), maxf(0.04, b.size.z + pad * 2.0))
	shape_node.shape = shape
	body.add_child(shape_node)
	root.add_child(body)
	if owner_root != null:
		owner_root.set_meta("interaction_body", body)
	return body

func add_floor_surface(center_x: float, center_z: float, width: float, depth: float, texture_name: String, label: String, y: float = GameConfig.ENVIRONMENT_FLOOR_Y, tint: Color = Color.WHITE, collision: bool = true) -> void:
	var mat := AssetLibrary.make_texture_material(texture_name, tint, Vector2(maxf(width, 0.5) / 1.9, maxf(depth, 0.5) / 1.9), 1.0)
	add_visual_box(Vector3(width, 0.1, depth), Vector3(center_x, y - 0.05, center_z), mat, label, false)
	if collision:
		add_box_collider(label, Vector3(center_x - width * 0.5, y - 0.25, center_z - depth * 0.5), Vector3(center_x + width * 0.5, y, center_z + depth * 0.5), true)

func add_ceiling_surface(center_x: float, center_z: float, width: float, depth: float, texture_name: String, label: String, y: float = 2.995, tint: Color = Color.WHITE) -> void:
	var mat := AssetLibrary.make_texture_material(texture_name, tint, Vector2(maxf(width, 0.5) / 2.2, maxf(depth, 0.5) / 2.2), 1.0)
	add_visual_box(Vector3(width, 0.05, depth), Vector3(center_x, y + 0.025, center_z), mat, label, false)

func add_floor(x: float, z: float, size: float, label: String) -> void:
	add_floor_surface(x, z, size, size, "tiles_floor_2", label)

func add_ceiling(x: float, z: float, size: float, label: String) -> void:
	add_ceiling_surface(x, z, size, size, "old_wallpaper_wall_pt_1_plain", label)

func _segment_box(axis: String, fixed: float, start_pos: float, end_pos: float, y0: float, y1: float, thickness: float, mat: Material, label: String, visual_only: bool = false, cast_shadow: bool = true) -> void:
	if end_pos - start_pos <= 0.005 or y1 - y0 <= 0.005:
		return
	var length := end_pos - start_pos
	var center := (start_pos + end_pos) * 0.5
	var y_center := (y0 + y1) * 0.5
	var height := y1 - y0
	if axis == "x":
		add_visual_box(Vector3(length, height, thickness), Vector3(center, y_center, fixed), mat, label, cast_shadow)
		if not visual_only:
			add_box_collider(label, Vector3(start_pos, y0, fixed - thickness * 0.5), Vector3(end_pos, y1, fixed + thickness * 0.5), true)
	else:
		add_visual_box(Vector3(thickness, height, length), Vector3(fixed, y_center, center), mat, label, cast_shadow)
		if not visual_only:
			add_box_collider(label, Vector3(fixed - thickness * 0.5, y0, start_pos), Vector3(fixed + thickness * 0.5, y1, end_pos), true)

func add_wall_run(axis: String, fixed: float, start_pos: float, end_pos: float, texture_name: String, label: String, openings: Array = [], tint: Color = Color.WHITE, opposite_face: Dictionary = {}, collision: bool = true) -> void:
	var mat := AssetLibrary.make_texture_material(texture_name, tint, Vector2(maxf(end_pos - start_pos, 0.5) / 2.0, WALL_HEIGHT / 1.5), 1.0)
	_add_wall_segments(axis, fixed, start_pos, end_pos, mat, label, openings, WALL_THICKNESS, collision, true)
	if not opposite_face.is_empty():
		var opp_mat := AssetLibrary.make_texture_material(str(opposite_face.get("texture", texture_name)), opposite_face.get("tint", tint), Vector2(maxf(end_pos - start_pos, 0.5) / 2.0, WALL_HEIGHT / 1.5), 1.0)
		var offset_x := float(opposite_face.get("offset_x", 0.0))
		var offset_z := float(opposite_face.get("offset_z", 0.0))
		var sign_v := 1.0 if (offset_x + offset_z) >= 0.0 else -1.0
		var panel_fixed := fixed + sign_v * (WALL_THICKNESS * 0.5 + 0.012)
		_add_wall_segments(axis, panel_fixed, start_pos, end_pos, opp_mat, "%s_opposite" % label, openings, 0.02, false, false)
	for opening in openings:
		_add_opening_trim(axis, fixed, start_pos, opening, label)

func _add_wall_segments(axis: String, fixed: float, start_pos: float, end_pos: float, mat: Material, label: String, openings: Array, thickness: float, collision: bool, cast_shadow: bool) -> void:
	var sorted := openings.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("offset", 0.0)) < float(b.get("offset", 0.0)))
	var cursor := 0.0
	var total := end_pos - start_pos
	var idx := 0
	for opening in sorted:
		var off := float(opening.get("offset", 0.0))
		var width := float(opening.get("width", 1.0))
		var bottom := float(opening.get("bottom", 0.0))
		var top := float(opening.get("top", 2.1))
		var open_a := clampf(off - width * 0.5, 0.0, total)
		var open_b := clampf(off + width * 0.5, 0.0, total)
		if open_a > cursor + 0.01:
			_segment_box(axis, fixed, start_pos + cursor, start_pos + open_a, 0.0, WALL_HEIGHT, thickness, mat, "%s_%d" % [label, idx], not collision, cast_shadow)
			idx += 1
		if bottom > 0.01 and open_b - open_a > 0.01:
			_segment_box(axis, fixed, start_pos + open_a, start_pos + open_b, 0.0, bottom, thickness, mat, "%s_%d_sill" % [label, idx], not collision, cast_shadow)
		if top < WALL_HEIGHT - 0.01 and open_b - open_a > 0.01:
			_segment_box(axis, fixed, start_pos + open_a, start_pos + open_b, top, WALL_HEIGHT, thickness, mat, "%s_%d_lintel" % [label, idx], not collision, cast_shadow)
		cursor = maxf(cursor, open_b)
		idx += 1
	if cursor < total - 0.01:
		_segment_box(axis, fixed, start_pos + cursor, end_pos, 0.0, WALL_HEIGHT, thickness, mat, "%s_tail" % label, not collision, cast_shadow)

func _add_opening_trim(axis: String, fixed: float, start_pos: float, opening: Dictionary, label: String) -> void:
	var kind := str(opening.get("kind", "door"))
	var off := float(opening.get("offset", 0.0))
	var width := float(opening.get("width", 1.0))
	var bottom := float(opening.get("bottom", 0.0))
	var top := float(opening.get("top", 2.1))
	var along := start_pos + off
	var wood := AssetLibrary.make_color_material(Color(0.16, 0.105, 0.07), false, 0.85)
	var trim := AssetLibrary.make_color_material(Color(0.24, 0.18, 0.13), false, 0.85)
	var frame_depth := WALL_THICKNESS + 0.07
	if kind == "door":
		_add_trim_piece(axis, fixed, along - width * 0.5 + 0.045, top, 0.09, frame_depth, wood, "%s_door_jamb_l" % label)
		_add_trim_piece(axis, fixed, along + width * 0.5 - 0.045, top, 0.09, frame_depth, wood, "%s_door_jamb_r" % label)
		_add_header_piece(axis, fixed, along, top + 0.045, width + 0.16, 0.09, frame_depth, wood, "%s_door_header" % label)
	else:
		_add_trim_piece(axis, fixed, along - width * 0.5 + 0.045, top, 0.09, frame_depth, wood, "%s_win_jamb_l" % label)
		_add_trim_piece(axis, fixed, along + width * 0.5 - 0.045, top, 0.09, frame_depth, wood, "%s_win_jamb_r" % label)
		_add_header_piece(axis, fixed, along, top + 0.045, width + 0.14, 0.09, frame_depth, wood, "%s_win_header" % label)
		_add_header_piece(axis, fixed, along, bottom - 0.035, width + 0.22, 0.07, frame_depth + 0.1, trim, "%s_win_sill" % label)
		var glass := AssetLibrary.make_glass_material()
		var glass_h := maxf(0.1, top - bottom - 0.14)
		_add_header_piece(axis, fixed, along, bottom + glass_h * 0.5 + 0.04, width - 0.14, glass_h, 0.025, glass, "%s_win_glass" % label, false)
		_add_trim_piece(axis, fixed, along, glass_h, 0.045, 0.06, wood, "%s_win_mullion_v" % label, bottom + 0.04)
		_add_header_piece(axis, fixed, along, (bottom + top) * 0.5, width - 0.14, 0.045, 0.055, wood, "%s_win_mullion_h" % label, false)

func _add_trim_piece(axis: String, fixed: float, along: float, height: float, thickness_along: float, depth: float, mat: Material, label: String, y_offset: float = 0.0) -> void:
	var y_center := height * 0.5 + y_offset
	if axis == "x":
		add_visual_box(Vector3(thickness_along, height, depth), Vector3(along, y_center, fixed), mat, label, false)
	else:
		add_visual_box(Vector3(depth, height, thickness_along), Vector3(fixed, y_center, along), mat, label, false)

func _add_header_piece(axis: String, fixed: float, along: float, y: float, width_along: float, thickness_y: float, depth: float, mat: Material, label: String, cast_shadow: bool = false) -> void:
	if axis == "x":
		add_visual_box(Vector3(width_along, thickness_y, depth), Vector3(along, y, fixed), mat, label, cast_shadow)
	else:
		add_visual_box(Vector3(depth, thickness_y, width_along), Vector3(fixed, y, along), mat, label, cast_shadow)

func add_wall_horizontal(z: float, x0: float, x1: float, texture_name: String, label: String, y: float = 0.0, openings: Array = []) -> void:
	add_wall_run("x", z, x0, x1, texture_name, label, openings)

func add_wall_vertical(x: float, z0: float, z1: float, texture_name: String, label: String) -> void:
	add_wall_run("z", x, z0, z1, texture_name, label)

func add_lintel(x: float, z: float, width: float, bottom_y: float, label: String, mat: Material = null) -> void:
	var m := mat if mat != null else AssetLibrary.make_color_material(Color(0.42, 0.4, 0.37))
	add_visual_box(Vector3(width, WALL_HEIGHT - bottom_y, WALL_THICKNESS), Vector3(x, (bottom_y + WALL_HEIGHT) * 0.5, z), m, label, true)
	add_box_collider(label, Vector3(x - width * 0.5, bottom_y, z - WALL_THICKNESS * 0.5), Vector3(x + width * 0.5, WALL_HEIGHT, z + WALL_THICKNESS * 0.5), true)

func add_instance(model: String, x: float, y: float, z: float, yaw: float, scale: Variant = 1.0, label: String = "", parent: Node3D = null) -> Node3D:
	var p := parent if parent != null else prop_root
	return AssetLibrary.instantiate_model(model, p, Vector3(x, y, z), yaw, scale, label)

func add_floor_prop(model: String, x: float, z: float, yaw: float, scale: Variant = 1.0, label: String = "", solid: bool = true, cast_shadow: bool = true) -> Node3D:
	var root_node := add_instance(model, x, 0.0, z, yaw, scale, label)
	if root_node == null:
		return null
	var b := AssetLibrary.model_bounds_world(root_node)
	root_node.position.x += x - b.get_center().x
	root_node.position.y += GameConfig.FLOOR_Y - b.position.y
	root_node.position.z += z - b.get_center().z
	root_node.force_update_transform()
	b = AssetLibrary.model_bounds_world(root_node)
	if solid:
		var pad := 0.02
		var body := add_box_collider(label, Vector3(b.position.x + pad, b.position.y, b.position.z + pad), Vector3(b.end.x - pad, b.end.y, b.end.z - pad), false)
		root_node.set_meta("collider_bodies", [body])
	if not cast_shadow:
		for child in root_node.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root_node

func add_prop_on_top(model: String, x: float, top_y: float, z: float, yaw: float = 0.0, scale: Variant = 1.0, label: String = "", cast_shadow: bool = false) -> Node3D:
	var root_node := add_instance(model, x, 0.0, z, yaw, scale, label)
	if root_node == null:
		return null
	var b := AssetLibrary.model_bounds_world(root_node)
	root_node.position.x += x - b.get_center().x
	root_node.position.y += top_y - b.position.y
	root_node.position.z += z - b.get_center().z
	root_node.force_update_transform()
	if not cast_shadow:
		for child in root_node.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root_node

func remove_instance(root_node: Node3D) -> void:
	if root_node == null:
		return
	if root_node.has_meta("collider_bodies"):
		for body in root_node.get_meta("collider_bodies"):
			if is_instance_valid(body):
				(body as StaticBody3D).collision_layer = 0
				body.queue_free()
	root_node.queue_free()

func bounds_of(root_node: Node3D) -> AABB:
	return AssetLibrary.model_bounds_world(root_node)

func add_pickup(root_node: Node3D, id: String, item_id: String) -> void:
	if root_node == null:
		return
	var body := add_interaction_body(root_node, id, 0.08)
	pickups.append({"id": id, "item_id": item_id, "root": root_node, "body": body})

func add_medkit(root_node: Node3D, id: String) -> void:
	if root_node == null:
		return
	var body := add_interaction_body(root_node, id, 0.08)
	medkits.append({"id": id, "root": root_node, "body": body})

func toggle_collider(body: StaticBody3D, enabled: bool) -> void:
	if is_instance_valid(body):
		body.collision_layer = GameConfig.WORLD_LAYER if enabled else 0
		body.set_meta("enabled", enabled)

func free_root() -> void:
	if is_instance_valid(root):
		root.queue_free()
	colliders.clear()
	pickups.clear()
	medkits.clear()