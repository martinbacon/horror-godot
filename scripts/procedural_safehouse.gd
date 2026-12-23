class_name ProceduralSafehouse
extends RefCounted

## Generated resting apartment. Uses the same residential builder with a
## smaller, warmer, steadier house configuration plus entry/exit doors, exit
## keypad, medkit console and battery pickup.

var id: String = ""
var config: Dictionary = {}
var root: Node3D = null
var builder: WorldBuilder = null
var layout: HouseLayout = null
var colliders: Array[StaticBody3D] = []
var spawn: Dictionary = {}
var exit_door: Dictionary = {}
var entry_door: Dictionary = {}
var exit_button_root: Node3D = null
var exit_button_body: StaticBody3D = null
var medkits: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var entry_inside: Dictionary = {}
var exit_outside: Dictionary = {}
var exit_attach_z: float = 0.0
var exit_floor_edge_z: float = 0.0
var light_rig: RoomLightRig = null
var light_specs: Array[Dictionary] = []

static func create(parent: Node3D, safehouse_config: Dictionary) -> ProceduralSafehouse:
	var sh := ProceduralSafehouse.new()
	sh.config = safehouse_config.duplicate(true)
	sh.id = "%s_%d_%d" % [str(sh.config.get("kind", "generated")), int(sh.config.get("number", 1)), int(sh.config.get("seed", 0))]
	var seed_v := int(sh.config.get("seed", 0)) & 0xffffffff
	var gen := GenerationConfig.resolve(seed_v, {
		"width": 14.4, "depth": 14.0, "room_count": 5, "hall_width": 2.1,
		"style": "suburban", "condition": "preserved", "lighting_mood": "warm",
		"furniture_density": 0.9, "clutter_density": 0.8,
	})
	gen.condition = "lived" if seed_v % 4 == 0 else "preserved"
	gen.lighting_mood = "warm"
	sh.root = Node3D.new()
	sh.root.name = "Safehouse_%s" % sh.id
	parent.add_child(sh.root)
	var entry_x := float(sh.config.get("entry_x", 0.0))
	var entry_z := float(sh.config.get("entry_z", 0.0))
	var built := HouseBuilder.build(sh.root, seed_v, entry_x, entry_z, gen, {
		"north": float(GameConfig.PROCEDURAL["attachment_offset"]),
		"south": float(GameConfig.PROCEDURAL["exit_attach_offset"]),
	})
	sh.builder = built["builder"]
	sh.layout = built["layout"]
	sh.light_specs = built["lights"]
	sh.colliders = sh.builder.colliders
	sh.spawn = {"x": sh.layout.entry_x, "y": 0.0, "z": sh.layout.entry_z - 1.15, "yaw": PI}
	sh.exit_outside = {"x": sh.layout.exit_x, "z": sh.layout.exit_z - 0.72, "half_width": 0.95}
	sh.entry_inside = {"x": sh.layout.entry_x, "z": sh.layout.entry_z - 0.72, "half_width": 0.95}
	sh.exit_attach_z = sh.layout.exit_z - float(GameConfig.PROCEDURAL["exit_attach_offset"])
	sh.exit_floor_edge_z = sh.layout.exit_z
	sh.entry_door = _create_door(sh.builder, sh.layout.entry_x, sh.layout.entry_z, "entry_door", true)
	sh.exit_door = _create_door(sh.builder, sh.layout.exit_x, sh.layout.exit_z, "exit_door", false)
	sh._place_keypad()
	sh._place_medkit_console()
	for pickup in sh.builder.pickups:
		if str(pickup["item_id"]) == "battery":
			sh.pickups.append(pickup)
		else:
			var r: Node3D = pickup["root"]
			if is_instance_valid(r):
				r.queue_free()
			var body: StaticBody3D = pickup["body"]
			if is_instance_valid(body):
				body.collision_layer = 0
				body.queue_free()
	sh.medkits = sh.builder.medkits.duplicate()
	sh.light_rig = RoomLightRig.new()
	sh.light_rig.name = "Lights"
	sh.root.add_child(sh.light_rig)
	sh.light_rig.setup(sh.layout, sh.builder, sh.light_specs, gen.lighting_mood, gen.style, gen.condition, "safehouse", "safehouse")
	sh.light_rig.update_lights(float(sh.spawn["x"]), float(sh.spawn["z"]))
	return sh

static func _create_door(b: WorldBuilder, center_x: float, z: float, label: String, pickable: bool) -> Dictionary:
	var leaf := b.add_instance("door_mp_1_loose", center_x + 0.52, 0.0, z, 0.0, Vector3(1.04, 1.0, 1.0), label)
	var gap_half := float(GameConfig.PROCEDURAL["door_gap_half"])
	var body := b.add_box_collider("%s_collider" % label, Vector3(center_x - gap_half, 0.0, z - 0.18), Vector3(center_x + gap_half, 2.1, z + 0.18), false)
	var interact_body: StaticBody3D = null
	if pickable and leaf != null:
		interact_body = b.add_interaction_body(leaf, "%s_interact" % label, 0.07)
	return {
		"leaf": leaf, "body": body, "interact_body": interact_body,
		"open_angle": -1.48, "open": false, "progress": 0.0,
		"center_x": center_x, "z": z,
	}

func _place_keypad() -> void:
	var keypad_x := float(layout.exit_x) + 0.86
	var keypad := builder.add_instance("keypad_1", keypad_x, 1.25, float(layout.exit_z) + 0.01, 0.0, 1.15, "safehouse_button")
	if keypad != null:
		var kb := builder.bounds_of(keypad)
		keypad.position.x += keypad_x - (kb.position.x + kb.end.x) * 0.5
		keypad.position.y += 1.25 - (kb.position.y + kb.end.y) * 0.5
		keypad.position.z += (float(layout.exit_z) + 0.006) - kb.position.z
		keypad.force_update_transform()
		exit_button_root = keypad
		exit_button_body = builder.add_interaction_body(keypad, "safehouse_door_button", 0.06)

func _place_medkit_console() -> void:
	var hall: Dictionary = layout.hallway
	var hb: Dictionary = hall["bounds"]
	var table_scale := 0.95
	var table_half_depth := 0.52 * table_scale * 0.5
	var table_half_width := 0.56 * table_scale * 0.5
	var sides := [
		{"side": "east", "sign": 1.0, "yaw": -PI * 0.5},
		{"side": "west", "sign": -1.0, "yaw": PI * 0.5},
	]
	var console_pose: Dictionary = {}
	var dist := 0.75
	while dist <= layout.depth - 0.9 and console_pose.is_empty():
		var z := float(layout.exit_z) + dist
		if z >= float(layout.exit_z) + 0.55 and z <= float(layout.entry_z) - 0.9:
			for side in sides:
				var x := (float(hb["x_max"]) - 0.06 - table_half_depth) if float(side["sign"]) > 0.0 else (float(hb["x_min"]) + 0.06 + table_half_depth)
				var rect := Rect2(x - table_half_depth - 0.01, z - table_half_width - 0.01, table_half_depth * 2.0 + 0.02, table_half_width * 2.0 + 0.02)
				var blocked := _hall_console_blocked(hall, rect)
				if not blocked:
					console_pose = {"x": x, "z": z, "yaw": float(side["yaw"])}
					break
		dist += 0.2
	if console_pose.is_empty():
		return
	var table := builder.add_floor_prop("bedside_table_1", float(console_pose["x"]), float(console_pose["z"]), float(console_pose["yaw"]), table_scale, "safehouse_med_console", true)
	if table == null:
		return
	var tb := builder.bounds_of(table)
	var tx := (tb.position.x + tb.end.x) * 0.5
	var tz := (tb.position.z + tb.end.z) * 0.5
	var med_a := builder.add_prop_on_top("first_aid_kit_hr_1", tx, tb.end.y, tz - 0.16, 0.05, 0.78, "safehouse_medkit_a")
	var med_b := builder.add_prop_on_top("first_aid_kit_hr_1", tx, tb.end.y, tz + 0.16, -0.05, 0.78, "safehouse_medkit_b")
	if med_a != null:
		builder.add_medkit(med_a, "%s_medkit_a" % id)
	if med_b != null:
		builder.add_medkit(med_b, "%s_medkit_b" % id)

func _hall_console_blocked(hall: Dictionary, rect: Rect2) -> bool:
	var door_clear := 0.64
	for door in hall["doors"]:
		var side := str(door["side"])
		var along := float(door["along"])
		if side == "north":
			if rect.position.x < along + door_clear and rect.end.x > along - door_clear and rect.end.y > float(layout.entry_z) - 1.0 and rect.position.y < float(layout.entry_z):
				return true
		elif side == "south":
			if rect.position.x < along + door_clear and rect.end.x > along - door_clear and rect.position.y < float(layout.exit_z) + 1.0 and rect.end.y > float(layout.exit_z):
				return true
		elif side == "west":
			if rect.position.y < along + door_clear and rect.end.y > along - door_clear and rect.position.x < float(hall["bounds"]["x_min"]) + 1.0 and rect.end.x > float(hall["bounds"]["x_min"]):
				return true
		else:
			if rect.position.y < along + door_clear and rect.end.y > along - door_clear and rect.end.x > float(hall["bounds"]["x_max"]) - 1.0 and rect.position.x < float(hall["bounds"]["x_max"]):
				return true
	for body in builder.colliders:
		if body.has_meta("structural") and bool(body.get_meta("structural")):
			continue
		var shape := body.get_child(0) as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var size := (shape.shape as BoxShape3D).size
		var body_rect := Rect2(body.position.x - size.x * 0.5, body.position.z - size.z * 0.5, size.x, size.z)
		if body.position.y + size.y * 0.5 <= 0.12 or body.position.y - size.y * 0.5 >= 1.2:
			continue
		if rect.position.x < body_rect.end.x and rect.end.x > body_rect.position.x and rect.position.y < body_rect.end.y and rect.end.y > body_rect.position.y:
			return true
	return false

func update_lights(x: float, z: float) -> void:
	if light_rig != null:
		light_rig.update_lights(x, z)

func update_lighting(dt: float) -> void:
	if light_rig != null:
		light_rig.update_effects(dt)

func dispose() -> void:
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	light_rig = null
	medkits.clear()
	pickups.clear()
	colliders.clear()
	light_specs.clear()