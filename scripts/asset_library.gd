class_name AssetLibrary
extends RefCounted

## Central model/texture/audio catalog and reusable placement helpers.
## GLB files are imported once by the Godot editor and instanced cheaply.

const MODEL_FOOTPRINTS := {
	"armchair_1": {"width": 1.49, "depth": 0.99, "height": 1.07},
	"sofa_1": {"width": 2.6, "depth": 1.0, "height": 1.16},
	"sofa_3": {"width": 2.12, "depth": 0.93, "height": 0.98},
	"sofa_4": {"width": 2.2, "depth": 0.93, "height": 1.03},
	"bed_1": {"width": 2.7, "depth": 1.4, "height": 1.27},
	"bed_4": {"width": 2.74, "depth": 2.29, "height": 0.96},
	"bed_5": {"width": 2.74, "depth": 1.49, "height": 0.96},
	"bedside_table_1": {"width": 0.56, "depth": 0.52, "height": 0.64},
	"wardrobe_mp_1": {"width": 1.34, "depth": 0.64, "height": 2.1},
	"display_cabinet_mp_1": {"width": 0.74, "depth": 0.54, "height": 2.1},
	"display_cabinet_mp_2": {"width": 1.34, "depth": 0.64, "height": 2.1},
	"dinner_table_1": {"width": 1.7, "depth": 1.1, "height": 0.86},
	"coffee_table_1": {"width": 1.62, "depth": 0.62, "height": 0.66},
	"tv_table_1": {"width": 1.64, "depth": 0.54, "height": 0.74},
	"tv_table_4": {"width": 1.54, "depth": 0.84, "height": 0.97},
	"tv_mp_1": {"width": 0.51, "depth": 0.42, "height": 0.79},
	"shelf_mp_2": {"width": 0.74, "depth": 0.44, "height": 1.4},
	"metal_shelf_1": {"width": 3.42, "depth": 1.02, "height": 2.4},
	"table_large_2": {"width": 1.7, "depth": 0.9, "height": 0.96},
	"table_large_3": {"width": 1.7, "depth": 0.9, "height": 0.97},
	"chair_mp_1": {"width": 0.47, "depth": 0.47, "height": 0.59},
	"chair_mp_2": {"width": 0.46, "depth": 0.46, "height": 0.59},
	"chair_mp_3": {"width": 0.48, "depth": 0.51, "height": 1.0},
	"chair_mp_4": {"width": 0.48, "depth": 0.52, "height": 1.01},
	"chair_wooden_1": {"width": 0.54, "depth": 0.68, "height": 1.23},
	"computer_1": {"width": 0.59, "depth": 0.82, "height": 0.78},
	"monitoring_screen_mp_1": {"width": 0.53, "depth": 0.5, "height": 0.37},
	"military_radio_1": {"width": 0.49, "depth": 0.43, "height": 0.18},
	"cardboard_box_1": {"width": 0.53, "depth": 0.33, "height": 0.33},
	"cardboard_box_2": {"width": 0.4, "depth": 0.25, "height": 0.13},
	"wooden_crate_8": {"width": 1.1, "depth": 1.1, "height": 1.11},
	"wooden_crate_9": {"width": 1.1, "depth": 1.1, "height": 1.11},
	"generator_1": {"width": 3.4, "depth": 1.0, "height": 1.8},
	"carpet_mp_1": {"width": 3.23, "depth": 2.04, "height": 0.01},
	"toolbox_mx_1": {"width": 0.6, "depth": 0.34, "height": 0.45},
	"water_barrel_1": {"width": 0.73, "depth": 0.73, "height": 1.12},
	"bench_mx_1": {"width": 1.86, "depth": 0.44, "height": 0.63},
	"stool_mx_1": {"width": 0.67, "depth": 0.32, "height": 0.33},
	"first_aid_kit_hr_1": {"width": 0.4, "depth": 0.22, "height": 0.08},
	"battery_mp_1": {"width": 0.1, "depth": 0.03, "height": 0.04},
	"glass_bottle_1": {"width": 0.1, "depth": 0.1, "height": 0.35},
	"glass_bottle_2": {"width": 0.1, "depth": 0.1, "height": 0.35},
	"canned_food_3": {"width": 0.11, "depth": 0.11, "height": 0.04},
	"canned_food_4": {"width": 0.11, "depth": 0.11, "height": 0.08},
	"canned_food_5": {"width": 0.11, "depth": 0.11, "height": 0.05},
	"plate_mp_1": {"width": 0.33, "depth": 0.33, "height": 0.02},
	"spoon_mp_1": {"width": 0.06, "depth": 0.27, "height": 0.02},
	"fork_mp_1": {"width": 0.04, "depth": 0.27, "height": 0.01},
	"open_book_mp_1": {"width": 0.42, "depth": 0.27, "height": 0.05},
	"notebook_1": {"width": 0.15, "depth": 0.21, "height": 0.03},
	"vhs_tape_1": {"width": 0.17, "depth": 0.3, "height": 0.05},
	"floppy_disc_2": {"width": 0.19, "depth": 0.2, "height": 0.01},
	"mre_1": {"width": 0.17, "depth": 0.28, "height": 0.06},
	"pillow_mp_1": {"width": 0.55, "depth": 0.81, "height": 0.16},
	"pillow_mp_2": {"width": 0.55, "depth": 0.81, "height": 0.16},
	"book_mp_1": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_2": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_3": {"width": 0.18, "depth": 0.27, "height": 0.07},
	"book_mp_4": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_5": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_6": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_7": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_8": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"book_mp_9": {"width": 0.18, "depth": 0.27, "height": 0.03},
	"book_mp_10": {"width": 0.18, "depth": 0.27, "height": 0.05},
	"key_mp_2": {"width": 0.06, "depth": 0.14, "height": 0.03},
	"lamp_0": {"width": 0.27, "depth": 0.18, "height": 0.206},
	"photo_frame_mp_1": {"width": 0.19, "depth": 0.12, "height": 0.25},
	"photo_frame_mp_2": {"width": 0.25, "depth": 0.12, "height": 0.18},
	"keypad_1": {"width": 0.29, "depth": 0.03, "height": 0.25},
	"floor_1": {"width": 4.04, "depth": 4.04, "height": 0.02},
	"wall_1_plain": {"width": 4.06, "depth": 0.12, "height": 3.0},
	"ceiling_peace_1": {"width": 3.0, "depth": 1.5, "height": 0.09},
	"doorway_2_plain": {"width": 4.06, "depth": 0.194, "height": 3.0},
	"door_mp_1_loose": {"width": 1.0, "depth": 0.18, "height": 2.1},
	"door_1_loose": {"width": 1.0, "depth": 0.18, "height": 2.1},
	"door_2_loose": {"width": 1.0, "depth": 0.18, "height": 2.1},
	"door_3_loose": {"width": 1.0, "depth": 0.18, "height": 2.1},
	"wood_pallet_1": {"width": 1.44, "depth": 1.31, "height": 0.2},
	"lamp_1_on": {"width": 0.75, "depth": 0.13, "height": 0.34},
	"lamp_2_on": {"width": 0.75, "depth": 0.13, "height": 0.34},
	"lamp_3_on": {"width": 0.75, "depth": 0.13, "height": 0.34},
	"ceiling_lamp_1_on": {"width": 1.05, "depth": 1.04, "height": 0.16},
	"ceiling_lamp_2_on": {"width": 1.05, "depth": 1.04, "height": 0.16},
	"ceiling_lamp_4_1_b_on": {"width": 1.05, "depth": 1.04, "height": 0.16},
}

const BOOK_MODELS := [
	"book_mp_1", "book_mp_2", "book_mp_3", "book_mp_4", "book_mp_5",
	"book_mp_6", "book_mp_7", "book_mp_8", "book_mp_9", "book_mp_10",
]

const WALL_DECOR_MODELS := [
	"painting_1", "photo_frame_mp_2", "clock_1", "clock_2", "poster_cx_5", "poster_cx_15",
]

static var _scene_cache: Dictionary = {}
static var _failed_models: Dictionary = {}
static var _material_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}

static func load_scene(model: String) -> PackedScene:
	if _scene_cache.has(model):
		return _scene_cache[model]
	if _failed_models.has(model):
		return null
	var path := "res://assets/models/%s.glb" % model
	if not ResourceLoader.exists(path):
		_failed_models[model] = true
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		_failed_models[model] = true
		return null
	_scene_cache[model] = scene
	return scene

static func instantiate_model(model: String, parent: Node, pos: Vector3 = Vector3.ZERO, yaw: float = 0.0, scale: Variant = 1.0, name_hint: String = "", pitch: float = 0.0, roll: float = 0.0) -> Node3D:
	var packed := load_scene(model)
	if packed == null:
		return null
	var root := Node3D.new()
	root.name = name_hint if not name_hint.is_empty() else model
	var instance := packed.instantiate() as Node3D
	if instance == null:
		root.free()
		return null
	root.add_child(instance)
	root.position = pos
	root.rotation = Vector3(pitch, yaw, roll)
	if scale is Vector3:
		root.scale = scale
	else:
		root.scale = Vector3.ONE * float(scale)
	parent.add_child(root)
	_apply_psx_materials(root)
	root.set_meta("model", model)
	return root

static func _apply_psx_materials(root: Node) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var mat := mesh.get_active_material(i)
			if mat == null:
				mat = mesh.mesh.surface_get_material(i)
			if mat is StandardMaterial3D:
				var std := mat as StandardMaterial3D
				std.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				std.metallic = 0.0
				std.roughness = 1.0
				var mat_name := std.resource_name.to_lower()
				var allow_emission := mat_name.contains("lamp") or mat_name.contains("screen") or mat_name.contains("crt") or mat_name.contains("display") or mat_name.contains("bulb")
				if not allow_emission:
					std.emission_enabled = false
					std.emission_texture = null
					std.emission = Color.BLACK
				elif std.albedo_texture != null and (mat_name.contains("screen") or mat_name.contains("display")) and not std.emission_enabled:
					std.emission_enabled = true
					std.emission = Color(0.32, 0.38, 0.45)
					std.emission_texture = std.albedo_texture
			elif mat is Material:
				pass

static func model_bounds_world(root: Node3D) -> AABB:
	if root == null or not root.is_inside_tree():
		return AABB(root.position if root != null else Vector3.ZERO, Vector3.ZERO)
	root.force_update_transform()
	var min_v := Vector3(1e9, 1e9, 1e9)
	var max_v := Vector3(-1e9, -1e9, -1e9)
	var found := false
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		mesh.force_update_transform()
		var box := mesh.get_aabb()
		var xf := mesh.global_transform
		for i in range(8):
			var p := xf * box.get_endpoint(i)
			min_v = min_v.min(p)
			max_v = max_v.max(p)
			found = true
	if not found:
		return AABB(root.global_position, Vector3.ZERO)
	return AABB(min_v, max_v - min_v)

static func model_top(root: Node3D) -> float:
	return model_bounds_world(root).end.y

static func center_of(root: Node3D) -> Vector3:
	return model_bounds_world(root).get_center()

static func footprint(model: String, yaw: float, scale: Variant) -> Vector2:
	var base: Dictionary = MODEL_FOOTPRINTS.get(model, {"width": 0.7, "depth": 0.7, "height": 0.6})
	var sx := 1.0
	var sz := 1.0
	if scale is Vector3:
		sx = scale.x
		sz = scale.z
	else:
		sx = float(scale)
		sz = float(scale)
	var w := float(base["width"]) * sx
	var d := float(base["depth"]) * sz
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	return Vector2(c * w + s * d, s * w + c * d)

static func make_texture_material(texture_name: String, tint: Color = Color.WHITE, uv_scale: Vector2 = Vector2.ONE, roughness: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [texture_name, tint.to_html(true), uv_scale, roughness]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.resource_name = "psx_%s" % texture_name
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	var texture_path := "res://assets/textures/%s.png" % texture_name
	if ResourceLoader.exists(texture_path):
		mat.albedo_texture = load(texture_path)
	_material_cache[key] = mat
	return mat

static func make_color_material(color: Color, emission: bool = false, roughness: float = 1.0) -> StandardMaterial3D:
	var key := "color|%s|%s" % [color.to_html(true), emission]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = 0.0
	if emission:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_cache[key] = mat
	return mat

static func make_glass_material() -> StandardMaterial3D:
	if _material_cache.has("glass"):
		return _material_cache["glass"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.34, 0.52, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.15
	mat.metallic = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache["glass"] = mat
	return mat

static func load_audio(file_name: String) -> AudioStream:
	if _audio_cache.has(file_name):
		return _audio_cache[file_name]
	var path := "res://assets/audio/%s" % file_name
	if not ResourceLoader.exists(path):
		_audio_cache[file_name] = null
		return null
	var stream := load(path) as AudioStream
	_audio_cache[file_name] = stream
	return stream

static func clear_cache() -> void:
	_scene_cache.clear()
	_failed_models.clear()
	_material_cache.clear()
	_audio_cache.clear()