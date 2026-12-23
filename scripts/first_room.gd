class_name FirstRoom
extends RefCounted

## "Observation Room 04": the handcrafted initial safe house. The 8 x 12 m
## bunker shell is assembled from the original modular kit and dressed as a
## lived-in observation lounge: feature wallpaper, wood wainscot, a radio/CRT
## tableau, a work desk, a sofa reading nook, storage and practical lighting.

const PI_VAL := PI
const FLOOR_TOP := 0.0
const CEILING_BOTTOM := 2.895
const FLOOR_TILE_NATIVE := 4.04
const WALL_TILE_NATIVE := 4.06
const WALL_TILE_SPAN := 4.0
const SHELF_DECK_LOW := 0.3
const SHELF_DECK_MID := 1.3
const SHELF_DECK_HIGH := 2.2

## Interior wall faces used to seat wall-mounted decor exactly on the plane.
const WALL_FACE_FAR := 5.905
const WALL_FACE_NEAR := -5.935
const WALL_FACE_WEST := -3.935
const WALL_FACE_EAST := 3.935

var root: Node3D = null
var builder: WorldBuilder = null
var colliders: Array[StaticBody3D] = []
var spawn: Dictionary = {}
var radio_root: Node3D = null
var radio_body: StaticBody3D = null
var pickups: Array[Dictionary] = []
var medkits: Array[Dictionary] = []
var door: Dictionary = {}
var exit_button_root: Node3D = null
var exit_button_body: StaticBody3D = null
var anchors: Dictionary = {}
var lighting: FirstRoomLighting = null
var exit_outside: Dictionary = {"x": 0.0, "z": -6.72, "half_width": 0.95}
var exit_attach_z: float = -6.46
var exit_floor_edge_z: float = -6.02
var focal_table_top: float = 0.97
var lounge_side_table_top: float = 0.64
var right_table_top: float = 0.64

static func create(parent: Node3D) -> FirstRoom:
	var room := FirstRoom.new()
	room.root = Node3D.new()
	room.root.name = "FirstRoom"
	parent.add_child(room.root)
	room.builder = WorldBuilder.new(room.root)
	room.builder.root.name = "SafehouseBuilt"
	room.anchors = {
		"radio": Vector3(0.52, 1.08, 5.20),
		"lamp": Vector3(0, 2.54, 3.85),
		"ceiling": Vector3(0, 2.58, -0.55),
		"door": Vector3(0, 1.5, -5.72),
		"vent": Vector3(3.72, 2.35, -4.55),
		"far_corner": Vector3(3.35, 1.9, 5.55),
		"pipes": Vector3(-3.62, 1.55, 5.55),
	}
	room._build()
	room.colliders = room.builder.colliders
	room.pickups = room.builder.pickups.duplicate()
	room.medkits = room.builder.medkits.duplicate()
	room.spawn = {
		"x": float(GameConfig.SPAWN["x"]),
		"y": float(GameConfig.SPAWN["y"]),
		"z": float(GameConfig.SPAWN["z"]),
		"yaw": float(GameConfig.SPAWN["yaw"]),
	}
	room.lighting = FirstRoomLighting.new()
	room.lighting.name = "FirstRoomLighting"
	room.root.add_child(room.lighting)
	return room

func _build() -> void:
	_build_shell()
	_build_architecture_details()
	_build_rugs()
	_build_focal_area()
	_build_lounge()
	_build_desk()
	_build_right_wall()
	_build_storage()
	_build_dressing()
	_build_polish()
	_build_supplies()

func _place(model: String, x: float, y: float, z: float, yaw: float = 0.0, scale_v: Variant = 1.0, label: String = "", pitch: float = 0.0, roll: float = 0.0) -> Node3D:
	return AssetLibrary.instantiate_model(model, builder.prop_root, Vector3(x, y, z), yaw, scale_v, label, pitch, roll)

func _place_on_floor(model: String, x: float, z: float, yaw: float, label: String, cast_shadow: bool = true, scale_v: Variant = 1.0) -> Node3D:
	return builder.add_floor_prop(model, x, z, yaw, scale_v, label, true, cast_shadow)

func _place_on_top(model: String, x: float, top_y: float, z: float, yaw: float, label: String, cast_shadow: bool = true, scale_v: Variant = 1.0) -> Node3D:
	return builder.add_prop_on_top(model, x, top_y, z, yaw, scale_v, label, cast_shadow)

func _wall_face(side: String) -> float:
	match side:
		"north":
			return WALL_FACE_FAR
		"south":
			return WALL_FACE_NEAR
		"west":
			return WALL_FACE_WEST
		"east":
			return WALL_FACE_EAST
	return WALL_FACE_FAR

func _upright_wall_yaw(side: String) -> float:
	match side:
		"north":
			return PI
		"south":
			return 0.0
		"west":
			return PI * 0.5
		"east":
			return -PI * 0.5
	return PI

func _place_wall(model: String, side: String, along: float, y: float, scale_v: Variant = 1.0, label: String = "", face_up: bool = false, face_override: Variant = null) -> Node3D:
	# face_up models (masks) are authored lying flat with their face on +Y.
	# Rotating them onto the wall plane keeps their front facing the room.
	var yaw := _upright_wall_yaw(side)
	var pitch := 0.0
	if face_up:
		match side:
			"north":
				yaw = 0.0
				pitch = -PI * 0.5
			"south":
				yaw = 0.0
				pitch = PI * 0.5
			"west":
				yaw = -PI * 0.5
				pitch = -PI * 0.5
			"east":
				yaw = PI * 0.5
				pitch = -PI * 0.5
	var node := AssetLibrary.instantiate_model(model, builder.prop_root, Vector3.ZERO, yaw, scale_v, label, pitch, 0.0)
	if node == null:
		return null
	var b := builder.bounds_of(node)
	var face := float(face_override) if face_override != null else _wall_face(side)
	var pos := Vector3.ZERO
	pos.y = y - b.get_center().y
	match side:
		"north":
			pos.x = along - b.get_center().x
			pos.z = face - b.end.z
		"south":
			pos.x = along - b.get_center().x
			pos.z = face - b.position.z
		"west":
			pos.z = along - b.get_center().z
			pos.x = face - b.position.x
		"east":
			pos.z = along - b.get_center().z
			pos.x = face - b.end.x
	node.position = pos
	node.force_update_transform()
	for child in node.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _build_shell() -> void:
	var floor_scale := WALL_TILE_SPAN / FLOOR_TILE_NATIVE
	for x in [-2.0, 2.0]:
		for z in [-4.0, 0.0, 4.0]:
			_place("floor_1", x, -0.01, z, 0.0, Vector3(floor_scale, 1.0, floor_scale))
	# Eight 1.5 m ceiling bays centered -5.25 .. +5.25 cover the full 12 m room.
	for x in [-3.0, 0.0, 3.0]:
		for row in range(8):
			_place("ceiling_peace_1", x, 2.995, -5.25 + row * 1.5)
	var wall_scale := WALL_TILE_SPAN / WALL_TILE_NATIVE
	for z in [-4.0, 0.0, 4.0]:
		_place("wall_1_plain", -4.0, 0.0, z, -PI_VAL * 0.5, Vector3(wall_scale, 1.0, 1.0))
		_place("wall_1_plain", 4.0, 0.0, z, PI_VAL * 0.5, Vector3(wall_scale, 1.0, 1.0))
	for x in [-2.0, 2.0]:
		_place("wall_1_plain", x, 0.0, 6.0, 0.0, Vector3(wall_scale, 1.0, 1.0))
	var entrance_door := _place("doorway_2_plain", 0.0, 0.0, -6.0, PI_VAL, 1.0, "entranceDoor")
	var doorway_half := WALL_TILE_NATIVE * 0.5
	if entrance_door != null:
		var db := builder.bounds_of(entrance_door)
		doorway_half = maxf(absf(db.position.x), absf(db.end.x))
	var flank_length := 4.0 - doorway_half
	if flank_length > 0.02:
		var flank_scale := flank_length / WALL_TILE_NATIVE
		var flank_center := doorway_half + flank_length * 0.5
		_place("wall_1_plain", -flank_center, 0.0, -6.0, PI_VAL, Vector3(flank_scale, 1.0, 1.0))
		_place("wall_1_plain", flank_center, 0.0, -6.0, PI_VAL, Vector3(flank_scale, 1.0, 1.0))
	if entrance_door != null:
		for node in entrance_door.find_children("*", "Node3D", true, false):
			if node.name.contains("door_7") or node.name.contains("door_handle_2"):
				(node as Node3D).visible = false
	var leaf := _place("door_mp_1_loose", 0.5, 0.0, -6.02, 0.0, 1.0, "safehouse_door_leaf")
	var leaf_body := builder.add_box_collider("safehouse_door", Vector3(-0.56, 0.0, -6.2), Vector3(0.56, 2.1, -5.84), false)
	door = {"leaf": leaf, "body": leaf_body, "open_angle": 1.48, "open": false, "progress": 0.0}
	exit_button_root = _place("keypad_1", -1.15, 1.25, -5.945, 0.0, 1.35, "safehouse_door_button")
	if exit_button_root != null:
		exit_button_body = builder.add_interaction_body(exit_button_root, "safehouse_door_button", 0.07)

	# One continuous floor collider and shell walls.
	builder.add_box_collider("shell_floor", Vector3(-4.35, -0.25, -6.35), Vector3(4.35, 0.0, 6.35), true)
	builder.add_box_collider("shell_ceiling", Vector3(-4.35, 2.95, -6.35), Vector3(4.35, 3.2, 6.35), true)
	builder.add_box_collider("shell_left", Vector3(-4.35, 0.0, -6.4), Vector3(-3.94, 3.0, 6.4), true)
	builder.add_box_collider("shell_right", Vector3(3.94, 0.0, -6.4), Vector3(4.35, 3.0, 6.4), true)
	builder.add_box_collider("shell_back", Vector3(-4.35, 0.0, 5.94), Vector3(4.35, 3.0, 6.35), true)
	builder.add_box_collider("shell_front_left", Vector3(-4.35, 0.0, -6.35), Vector3(-0.56, 3.0, -5.94), true)
	builder.add_box_collider("shell_front_right", Vector3(0.56, 0.0, -6.35), Vector3(4.35, 3.0, -5.94), true)

	for x in [-2.55, 2.55]:
		var pillar := _place("pillar_11", x, 0.0, -0.2)
		if pillar != null:
			_add_collider_from_root(pillar, "pillar", 0.02)
	var pipe_left := _place("pipe_1", -3.78, 0.0, 5.75)
	if pipe_left != null:
		_add_collider_from_root(pipe_left, "pipe_left", 0.02)
	var pipe_right := _place("pipe_2", 3.8, 0.0, 5.72)
	if pipe_right != null:
		_add_collider_from_root(pipe_right, "pipe_right", 0.02)

	_place_floor_decal("drain_cover_2", 0.85, 0.95, 0.35)
	_place_floor_decal("drain_cover_2", -1.35, -1.5, -0.2)
	_place_floor_decal("trash_3", -1.85, -3.55, 0.6, 1.05)
	_place_floor_decal("trash_5", 1.25, -4.25, 2.1, 0.85)
	_place_floor_decal("trash_2", 1.55, 1.55, 1.3, 0.9)
	_place_floor_decal("trash_4", 0.55, -2.65, 4.2, 0.75)
	_place_floor_decal("trash_6", -1.15, 5.25, 2.7, 0.95)

func _build_architecture_details() -> void:
	# Focal feature wall: patterned upper wallpaper with integrated wainscot.
	var feature_mat := AssetLibrary.make_texture_material("wallpaper_wall_pt_1", Color(1.0, 0.93, 0.84), Vector2(3.4, 1.0), 1.0)
	builder.add_visual_box(Vector3(7.86, 2.88, 0.02), Vector3(0.0, 1.44, 5.925), feature_mat, "feature_wallpaper", false)
	# Dark wood board behind the desk for clocks, photos and pinned notes.
	var board_mat := AssetLibrary.make_texture_material("wood_5", Color(0.72, 0.58, 0.44), Vector2(1.4, 0.65), 1.0)
	builder.add_visual_box(Vector3(0.02, 1.05, 1.95), Vector3(-3.932, 1.74, 1.42), board_mat, "desk_board", false)

	# Wood wainscot on the concrete side walls and front wall flanks.
	var wainscot_side := AssetLibrary.make_texture_material("wood_1", Color(0.92, 0.84, 0.72), Vector2(6.3, 1.0), 1.0)
	builder.add_visual_box(Vector3(0.025, 1.02, 11.86), Vector3(-3.927, 0.51, 0.0), wainscot_side, "wainscot_west", false)
	builder.add_visual_box(Vector3(0.025, 1.02, 11.86), Vector3(3.927, 0.51, 0.0), wainscot_side, "wainscot_east", false)
	var wainscot_front := AssetLibrary.make_texture_material("wood_1", Color(0.92, 0.84, 0.72), Vector2(1.85, 1.0), 1.0)
	for side_sign in [-1.0, 1.0]:
		builder.add_visual_box(Vector3(3.32, 1.02, 0.025), Vector3(side_sign * 2.28, 0.51, -5.927), wainscot_front, "wainscot_front_%s" % ("l" if side_sign < 0.0 else "r"), false)

	# Baseboards and chair rails.
	var base_mat := AssetLibrary.make_color_material(Color(0.145, 0.102, 0.072), false, 0.9)
	var rail_mat := AssetLibrary.make_color_material(Color(0.19, 0.135, 0.092), false, 0.85)
	builder.add_visual_box(Vector3(0.06, 0.16, 11.86), Vector3(-3.90, 0.08, 0.0), base_mat, "base_west", false)
	builder.add_visual_box(Vector3(0.06, 0.16, 11.86), Vector3(3.90, 0.08, 0.0), base_mat, "base_east", false)
	builder.add_visual_box(Vector3(7.86, 0.16, 0.06), Vector3(0.0, 0.08, 5.90), base_mat, "base_back", false)
	for side_sign in [-1.0, 1.0]:
		builder.add_visual_box(Vector3(3.35, 0.16, 0.06), Vector3(side_sign * 2.28, 0.08, -5.90), base_mat, "base_front_%s" % ("l" if side_sign < 0.0 else "r"), false)
		builder.add_visual_box(Vector3(3.35, 0.07, 0.065), Vector3(side_sign * 2.28, 1.045, -5.90), rail_mat, "rail_front_%s" % ("l" if side_sign < 0.0 else "r"), false)
	builder.add_visual_box(Vector3(0.065, 0.07, 11.86), Vector3(-3.895, 1.045, 0.0), rail_mat, "rail_west", false)
	builder.add_visual_box(Vector3(0.065, 0.07, 11.86), Vector3(3.895, 1.045, 0.0), rail_mat, "rail_east", false)

func _build_rugs() -> void:
	builder.add_floor_prop("carpet_mp_1", 0.15, 2.95, 0.0, Vector3(1.10, 1.0, 1.02), "focal_rug", false, false)
	builder.add_floor_prop("carpet_mp_1", -2.69, 3.90, PI_VAL * 0.5, Vector3(1.0, 1.0, 1.0), "lounge_rug", false, false)
	builder.add_floor_prop("carpet_mp_1", 0.0, -2.95, 0.0, Vector3(0.62, 1.0, 1.15), "entrance_runner", false, false)

func _build_focal_area() -> void:
	var table := _place_on_floor("table_large_3", 0.0, 5.35, 0.0, "focal_table")
	var table_top := 0.97
	if table != null:
		table_top = builder.bounds_of(table).end.y
		focal_table_top = table_top
	_place_on_top("tv_mp_1", -0.50, table_top, 5.34, PI_VAL, "focal_tv")
	radio_root = _place_on_top("military_radio_1", 0.52, table_top, 5.18, PI_VAL, "focal_radio")
	if radio_root != null:
		var rb := builder.bounds_of(radio_root)
		anchors["radio"] = rb.get_center()
		radio_body = builder.add_interaction_body(radio_root, "radio", 0.08)
	_place_on_top("vhs_tape_1", -0.02, table_top, 5.06, 0.35, "focal_vhs", false)
	_place_on_top("photo_frame_mp_1", -0.73, table_top, 5.64, 0.3, "focal_photo", false)
	var battery := _place_on_top("battery_mp_1", -0.72, table_top, 4.98, 0.35, "pickup_battery", false, 1.8)
	if battery != null:
		builder.add_pickup(battery, "focal_battery", "battery")

	# Angled reading chair facing the radio/CRT.
	_place_on_floor("armchair_1", 1.45, 3.35, -0.55, "focal_armchair", true, 0.92)

	# Focal light fixture.
	_place("ceiling_lamp_4_1_b_on", 0.0, CEILING_BOTTOM, 3.85, 0.0, 1.0, "focal_lamp")
	_place("ceiling_lamp_2_on", 0.0, CEILING_BOTTOM, -0.55, 0.0, 1.0, "center_lamp")

func _build_lounge() -> void:
	var sofa := _place_on_floor("sofa_4", -3.475, 3.96, PI_VAL * 0.5, "lounge_sofa")
	if sofa != null:
		var sb := builder.bounds_of(sofa)
		# Two cushions resting on the seat, kept inside the sofa footprint.
		var seat_top := maxf(0.42, sb.position.y + sb.size.y * 0.43)
		var cx := (sb.position.x + sb.end.x) * 0.5 - 0.04
		var cz := (sb.position.z + sb.end.z) * 0.5
		_place_on_top("pillow_mp_1", cx, seat_top, cz - 0.58, 0.18, "lounge_pillow_a", false, 0.9)
		_place_on_top("pillow_mp_2", cx, seat_top, cz + 0.58, -0.22, "lounge_pillow_b", false, 0.9)

	var side_table := _place_on_floor("bedside_table_1", -3.675, 2.56, PI_VAL * 0.5, "lounge_side_table")
	if side_table != null:
		lounge_side_table_top = builder.bounds_of(side_table).end.y
		_place_on_top("lamp_0", -3.675, lounge_side_table_top, 2.43, 0.0, "lounge_lamp", false, 1.25)
		_place_on_top("book_mp_2", -3.675, lounge_side_table_top, 2.70, 0.45, "lounge_side_book", false, 0.85)

	var coffee := _place_on_floor("coffee_table_1", -2.15, 3.90, PI_VAL * 0.5, "lounge_coffee_table")
	if coffee != null:
		var cb := builder.bounds_of(coffee)
		var top := cb.end.y
		_place_on_top("open_book_mp_1", -2.15, top, 3.86, 0.35, "coffee_book", false, 1.0)
		_place_on_top("glass_bottle_1", -2.14, top, 4.36, 0.2, "coffee_bottle", false, 0.95)
		_place_on_top("plate_mp_1", -2.22, top, 3.30, 0.4, "coffee_plate", false, 0.85)
		_place_on_top("canned_food_4", -2.12, top, 4.55, 0.6, "coffee_can", false, 0.9)

func _build_desk() -> void:
	var desk := _place_on_floor("table_large_3", -3.455, 1.42, PI_VAL * 0.5, "desk")
	var desk_top := 0.97
	if desk != null:
		desk_top = builder.bounds_of(desk).end.y
	_place_on_top("computer_1", -3.455, desk_top, 1.25, PI_VAL * 0.5, "desk_computer")
	_place_on_top("lamp_0", -3.77, desk_top, 2.05, -PI_VAL * 0.5, "desk_lamp", false, 1.35)
	_place_on_top("notebook_1", -3.68, desk_top, 0.78, 0.7, "desk_notebook", false, 1.25)
	_place_on_top("floppy_disc_2", -3.25, desk_top + 0.002, 0.78, 1.1, "desk_floppy", false)
	_place_on_top("mre_1", -3.70, desk_top, 1.72, -1.2, "desk_mre", false)
	_place_on_top("open_book_mp_1", -3.22, desk_top, 2.05, 0.2, "desk_book", false, 0.9)
	_place_on_top("photo_frame_mp_1", -3.12, desk_top, 1.80, 0.55, "desk_photo", false, 0.75)
	_place_on_floor("chair_mp_4", -2.56, 1.42, -PI_VAL * 0.5, "desk_chair")

func _build_right_wall() -> void:
	_place_on_floor("generator_1", 3.46, -2.9, -PI_VAL * 0.5, "generator")
	_place_on_floor("display_cabinet_mp_2", 3.60, -0.05, -PI_VAL * 0.5, "display_cabinet")
	var right_table := _place_on_floor("bedside_table_1", 3.675, 1.06, -PI_VAL * 0.5, "right_side_table")
	if right_table != null:
		right_table_top = builder.bounds_of(right_table).end.y
		_place_on_top("lamp_0", 3.675, right_table_top, 0.92, PI_VAL, "right_table_lamp", false, 1.2)
		_place_on_top("book_mp_5", 3.675, right_table_top, 1.20, 0.3, "right_table_book", false, 0.85)

	var shelf := _place_on_floor("metal_shelf_1", 3.44, 3.15, PI_VAL * 0.5, "shelf")
	if shelf != null:
		_place_on_top("cardboard_box_1", 3.44, SHELF_DECK_LOW, 2.05, 0.15, "shelf_box_a", false, 1.2)
		_place_on_top("cardboard_box_2", 3.44, SHELF_DECK_LOW, 3.45, -0.35, "shelf_box_b", false, 1.25)
		_place_on_top("toolbox_mx_1", 3.44, SHELF_DECK_LOW, 4.25, PI_VAL * 0.5, "shelf_toolbox", false)
		_place_on_top("cardboard_box_2", 3.44, SHELF_DECK_MID, 2.15, 0.2, "shelf_box_c", false, 1.5)
		_place_on_top("canned_food_3", 3.44, SHELF_DECK_MID, 2.62, 0.2, "shelf_can_a", false)
		_place_on_top("canned_food_4", 3.44, SHELF_DECK_MID, 2.85, -0.4, "shelf_can_b", false)
		_place_on_top("canned_food_5", 3.44, SHELF_DECK_MID, 3.08, 0.8, "shelf_can_c", false)
		_place_on_top("wooden_crate_8", 3.44, SHELF_DECK_MID, 4.44, 0.25, "shelf_crate", false, 0.58)
		_place_on_top("cardboard_box_1", 3.44, SHELF_DECK_HIGH, 3.40, -0.2, "shelf_box_d", false, 1.25)
		_place_on_top("cardboard_box_2", 3.44, SHELF_DECK_HIGH, 2.35, 0.4, "shelf_box_e", false, 1.35)

func _build_storage() -> void:
	var pallet := _place_on_floor("wood_pallet_1", -3.05, -3.30, 0.0, "pallet")
	var pallet_top := 0.2
	if pallet != null:
		pallet_top = builder.bounds_of(pallet).end.y
	var barrel_a := _place_on_top("water_barrel_1", -3.42, pallet_top, -3.30, 0.0, "barrel_a", true, 0.92)
	if barrel_a != null:
		_add_collider_from_root(barrel_a, "barrel_a", 0.03)
	var barrel_b := _place_on_top("water_barrel_1", -2.68, pallet_top, -3.30, 0.0, "barrel_b", true, 0.92)
	if barrel_b != null:
		_add_collider_from_root(barrel_b, "barrel_b", 0.03)
	var crate_a := _place_on_floor("wooden_crate_9", -3.12, -1.50, 0.12, "crate_a")
	if crate_a != null:
		var top := builder.bounds_of(crate_a).end.y
		var box := _place_on_top("cardboard_box_2", -3.12, top, -1.50, 0.42, "crate_a_box", true, 1.45)
		if box != null:
			_add_collider_from_root(box, "crate_a_box", 0.02)
	var crate_b := _place_on_floor("wooden_crate_8", -3.22, -5.12, 0.18, "crate_b")
	if crate_b != null:
		var top2 := builder.bounds_of(crate_b).end.y
		var box2 := _place_on_top("cardboard_box_1", -3.22, top2, -5.12, -0.1, "crate_b_box", true, 1.25)
		if box2 != null:
			_add_collider_from_root(box2, "crate_b_box", 0.02)

func _build_dressing() -> void:
	# Wall mounted decor uses real transformed bounds so it sits flush.
	_place_wall("poster_cx_5", "south", -2.78, 1.72, 0.92, "poster_front")
	_place_wall("poster_cx_15", "west", -1.65, 1.74, 1.0, "poster_left")
	_place_wall("sign_3", "south", 1.28, 1.95, 1.0, "sign_keep_out")
	_place_wall("vent_3", "south", 2.85, 2.35, 1.0, "vent_front")
	_place_wall("painting_1", "west", 3.96, 2.04, 1.12, "lounge_painting")
	_place_wall("clock_1", "west", 0.78, 2.10, 0.95, "desk_wall_clock", false, -3.905)
	_place_wall("photo_frame_mp_2", "west", 1.38, 1.90, 1.05, "desk_wall_photo", false, -3.905)
	_place_wall("wall_box_1", "west", 2.72, 2.20, 1.0, "wall_box_left")
	_place_wall("clock_2", "east", -0.05, 2.28, 1.15, "cabinet_clock")
	_place_wall("vent_4", "east", -4.55, 2.35, 1.0, "wall_vent")
	_place_wall("wall_box_3", "east", -2.25, 2.35, 1.0, "wall_box_right")
	_place_wall("sign_4", "east", -3.50, 1.95, 1.35, "sign_radiation")
	_place_wall("light_switch_1", "south", 0.85, 1.27, 1.0, "light_switch")
	_place_wall("electrical_outlet_1", "east", -1.55, 0.35, 1.0, "outlet_east", false, 3.900)
	_place_wall("electrical_outlet_1", "west", 2.62, 1.20, 1.0, "outlet_west")

	# Wall masks above the focal table.
	_place_wall("mask_mx_1", "north", -1.62, 2.26, 1.55, "mask_mx_1_wall", true)
	_place_wall("mask_mx_2", "north", -0.56, 2.42, 1.55, "mask_mx_2_wall", true)
	_place_wall("mask_mx_4", "north", 0.54, 2.38, 1.55, "mask_mx_4_wall", true)
	_place_wall("mask_mx_5", "north", 1.62, 2.20, 1.55, "mask_mx_5_wall", true)

	# Entrance practical: wall fitting above the door.
	_place("lamp_3_on", 0.0, 2.55, -5.935, 0.0, 1.0, "entrance_lamp")

func _build_polish() -> void:
	_place_on_top("glass_bottle_1", 0.77, focal_table_top, 5.62, 0.4, "focal_bottle", false, 0.95)
	_place_on_top("book_mp_1", 0.10, focal_table_top, 5.58, 0.35, "focal_book", false, 1.05)
	_place_on_top("photo_frame_mp_2", 0.55, focal_table_top, 5.66, 0.2, "focal_photo_b", false, 0.9)
	_place_on_floor("glass_bottle_2", -1.05, 5.20, 0.6, "floor_bottle")
	_place_on_top("book_mp_4", 3.44, SHELF_DECK_MID, 3.45, 0.18, "shelf_book_a", false, 1.15)
	_place_on_top("book_mp_5", 3.44, SHELF_DECK_MID, 3.82, -0.14, "shelf_book_b", false, 1.1)
	_place_on_top("book_mp_3", 3.44, SHELF_DECK_HIGH, 4.15, 0.3, "shelf_book_c", false, 1.2)

func _build_supplies() -> void:
	var crate := _place_on_floor("wooden_crate_8", 2.90, -5.15, 0.0, "med_crate")
	if crate == null:
		return
	var top := builder.bounds_of(crate).end.y
	var med_a := _place_on_top("first_aid_kit_hr_1", 2.58, top, -5.15, 0.08, "medkit_a", false, 0.85)
	var med_b := _place_on_top("first_aid_kit_hr_1", 3.22, top, -5.15, -0.12, "medkit_b", false, 0.85)
	if med_a != null:
		builder.add_medkit(med_a, "safehouse_medkit_a")
	if med_b != null:
		builder.add_medkit(med_b, "safehouse_medkit_b")

func _place_floor_decal(model: String, x: float, z: float, yaw: float, scale_v: float = 1.0) -> Node3D:
	var root_node := _place(model, x, 0.0, z, yaw, scale_v)
	if root_node == null:
		return null
	var b := builder.bounds_of(root_node)
	root_node.position.x += x - (b.position.x + b.end.x) * 0.5
	root_node.position.y += 0.002 - b.position.y
	root_node.position.z += z - (b.position.z + b.end.z) * 0.5
	root_node.force_update_transform()
	return root_node

func _add_collider_from_root(root_node: Node3D, label: String, shrink: float = 0.02) -> void:
	var b := builder.bounds_of(root_node)
	var pad := maxf(0.0, shrink)
	builder.add_box_collider(label, Vector3(b.position.x + pad, b.position.y, b.position.z + pad), Vector3(b.end.x - pad, b.end.y, b.end.z - pad), false)

func dispose() -> void:
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	builder = null
	lights_cleanup()
	pickups.clear()
	medkits.clear()
	colliders.clear()

func lights_cleanup() -> void:
	lighting = null
