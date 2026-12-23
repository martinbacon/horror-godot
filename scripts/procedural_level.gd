class_name ProceduralLevel
extends RefCounted

## One generated residential house sector. Owns its scene root, builder,
## light rig and pickups so disposal releases all resources cleanly.

var seed_value: int = 0
var origin_x: float = 0.0
var origin_z: float = 0.0
var exit_x: float = 0.0
var exit_z: float = 0.0
var root: Node3D = null
var builder: WorldBuilder = null
var layout: HouseLayout = null
var config: GenerationConfig = null
var pickups: Array[Dictionary] = []
var light_rig: RoomLightRig = null
var light_specs: Array[Dictionary] = []
var colliders: Array[StaticBody3D] = []

static func create(parent: Node3D, seed_value: int, origin_x: float, origin_z: float, config_overrides: Dictionary = {}, bridges: Dictionary = {}) -> ProceduralLevel:
	var level := ProceduralLevel.new()
	level.seed_value = seed_value & 0xffffffff
	level.origin_x = origin_x
	level.origin_z = origin_z
	level.config = GenerationConfig.resolve(level.seed_value, config_overrides)
	level.root = Node3D.new()
	level.root.name = "Level_%d" % level.seed_value
	parent.add_child(level.root)
	var built := HouseBuilder.build(level.root, level.seed_value, origin_x, origin_z, level.config, bridges)
	level.layout = built["layout"]
	level.builder = built["builder"]
	level.light_specs = built["lights"]
	level.pickups = built["pickups"]
	level.colliders = level.builder.colliders
	level.exit_x = level.layout.exit_x
	level.exit_z = level.layout.exit_z
	level.light_rig = RoomLightRig.new()
	level.light_rig.name = "Lights"
	level.root.add_child(level.light_rig)
	level.light_rig.setup(level.layout, level.builder, level.light_specs, level.config.lighting_mood, level.config.style, level.config.condition, "house", "house")
	level.light_rig.update_lights(origin_x, origin_z - 1.3)
	return level

func update_lights(x: float, z: float) -> void:
	if light_rig != null:
		light_rig.update_lights(x, z)

func update_lighting(dt: float) -> void:
	if light_rig != null:
		light_rig.update_effects(dt)

func light_count() -> int:
	return light_rig.light_count() if light_rig != null else 0

func active_light_count() -> int:
	return light_rig.active_light_count() if light_rig != null else 0

func dispose() -> void:
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null
	builder = null
	layout = null
	light_rig = null
	pickups.clear()
	colliders.clear()
	light_specs.clear()

func validate_environment() -> Dictionary:
	var issues: Array[Dictionary] = []
	if layout != null:
		for room in layout.rooms:
			var b: Dictionary = room["bounds"]
			if float(b["x_max"]) - float(b["x_min"]) < 2.0 or float(b["z_max"]) - float(b["z_min"]) < 2.0:
				issues.append({"severity": "high", "category": "room_dimensions", "object": str(room["id"])})
		for space in layout.spaces:
			if not space.has("doors"):
				issues.append({"severity": "medium", "category": "missing_doors", "object": str(space["id"])})
	var lights_inside := 0
	for spec in light_specs:
		if layout != null:
			for space in layout.spaces:
				var b2: Dictionary = space["bounds"]
				if float(spec["x"]) >= float(b2["x_min"]) - 0.1 and float(spec["x"]) <= float(b2["x_max"]) + 0.1 and float(spec["z"]) >= float(b2["z_min"]) - 0.19 and float(spec["z"]) <= float(b2["z_max"]) + 0.19:
					lights_inside += 1
					break
	if light_specs.size() > 0 and lights_inside < maxi(1, int(light_specs.size() * 0.8)):
		issues.append({"severity": "medium", "category": "lights_outside_rooms", "count": light_specs.size() - lights_inside})
	return {"ok": issues.is_empty(), "issues": issues, "lights": light_specs.size(), "pickups": pickups.size()}