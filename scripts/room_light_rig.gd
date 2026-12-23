class_name RoomLightRig
extends Node3D

## Pooled, flickering, optionally shadow-casting lights for one generated house
## or generated safe house. Only the occupied room's fixtures plus the nearest
## neighbors stay enabled, keeping shader cost bounded.

const MAX_ACTIVE_LIGHTS := 6
const ENERGY_SCALE := 0.8

var entries: Array[Dictionary] = []
var order: Array[Dictionary] = []
var max_active: int = MAX_ACTIVE_LIGHTS
var name_prefix: String = "house"
var elapsed: float = 0.0
var last_x: float = NAN
var last_z: float = NAN
var layout_ref: HouseLayout = null
var fill_intensity: float = 0.28
var fill_diffuse: Color = Color(0.36, 0.38, 0.43)

func setup(layout: HouseLayout, builder: WorldBuilder, specs: Array[Dictionary], mood: String, style: String, condition: String, mode: String, prefix: String) -> void:
	layout_ref = layout
	name_prefix = prefix
	max_active = MAX_ACTIVE_LIGHTS
	fill_intensity = LightingProfiles.fill_intensity_for({"mode": mode, "mood": mood, "style": style, "condition": condition})
	var fill := LightingProfiles.fill_colors_for(mode)
	var diff: Array = fill["diffuse"]
	fill_diffuse = Color(float(diff[0]), float(diff[1]), float(diff[2]))
	for i in range(specs.size()):
		var raw: Dictionary = specs[i]
		var role := str(raw.get("role", "key" if str(raw.get("kind", "point")) == "spot" else "practical"))
		var kind := str(raw.get("kind", "point"))
		var spec := LightingProfiles.resolve_room_light(raw, {
			"mood": mood, "style": style, "condition": condition,
			"safehouse": mode == "safehouse", "index": i, "role": role, "kind": kind,
		})
		var light: Light3D
		var position := Vector3(float(spec["x"]), float(spec["y"]), float(spec["z"]))
		if kind == "spot":
			var spot := SpotLight3D.new()
			spot.name = "%s_light_%d" % [prefix, i]
			spot.position = position
			spot.spot_range = float(spec["range"])
			var angle_rad := float(spec.get("angle", 1.0))
			spot.spot_angle = clampf(rad_to_deg(angle_rad * 0.45), 12.0, 88.0)
			spot.spot_angle_attenuation = clampf(float(spec.get("exponent", 2.0)) * 0.5, 1.0, 2.2)
			spot.spot_attenuation = 1.0
			var dir: Vector3 = spec.get("dir", Vector3(0, -1, 0))
			if dir.length_squared() < 0.0001:
				dir = Vector3(0, -1, 0)
			dir = dir.normalized()
			if dir.dot(Vector3(0, -1, 0)) > 0.999:
				spot.rotation = Vector3(-PI * 0.5, 0, 0)
			else:
				# Point the -Z emitter axis along the requested direction.
				var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
				spot.basis = Basis.looking_at(dir, up)
			light = spot
		else:
			var omni := OmniLight3D.new()
			omni.name = "%s_light_%d" % [prefix, i]
			omni.position = position
			omni.omni_range = float(spec["range"])
			omni.omni_attenuation = clampf(float(spec.get("exponent", 1.5)) * 0.55, 0.6, 2.2)
			light = omni
		light.light_color = spec["color"]
		light.light_specular = 0.05
		light.light_energy = float(spec["intensity"]) * ENERGY_SCALE
		light.shadow_enabled = false
		if bool(spec.get("shadow", false)) and light is SpotLight3D:
			light.shadow_enabled = true
			light.shadow_bias = 0.06
			light.shadow_normal_bias = 1.4
			light.shadow_blur = 1.2
			light.set_meta("static_shadow", true)
		light.visible = false
		add_child(light)
		entries.append({
			"light": light,
			"spec": spec,
			"room_id": str(spec.get("room_id", "")),
			"role": str(spec.get("role", role)),
			"base_energy": light.light_energy,
			"base_intensity": float(spec["intensity"]),
			"flicker": str(spec.get("flicker", "none")),
			"seed": _hash(i * 17.13 + float(spec["x"]) * 3.71 + float(spec["z"]) * 1.93 + 0.37),
			"level": 1.0,
			"score": 0.0,
		})
	if layout_ref != null:
		update_lights(layout_ref.entry_x, layout_ref.entry_z)

func light_count() -> int:
	return entries.size()

func active_light_count() -> int:
	var count := 0
	for entry in entries:
		if (entry["light"] as Light3D).visible:
			count += 1
	return count

func describe() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in entries:
		var light := entry["light"] as Light3D
		out.append({
			"name": light.name,
			"kind": "spot" if light is SpotLight3D else "point",
			"role": entry["role"],
			"room_id": entry["room_id"],
			"enabled": light.visible,
			"energy": light.light_energy,
			"range": light.get("spot_range") if light is SpotLight3D else light.get("omni_range"),
			"flicker": entry["flicker"],
			"shadow": light.shadow_enabled,
		})
	return out

func update_lights(x: float, z: float) -> void:
	if absf(x - last_x) < 0.45 and absf(z - last_z) < 0.45:
		return
	last_x = x
	last_z = z
	var room_id := _space_id_for(x, z)
	order.clear()
	for entry in entries:
		entry["score"] = _pool_score(entry, room_id, x, z)
		order.append(entry)
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	var active := mini(max_active, order.size())
	for i in range(order.size()):
		(order[i]["light"] as Light3D).visible = i < active

func _space_id_for(x: float, z: float) -> String:
	if layout_ref == null:
		return ""
	var nearest_id := ""
	var nearest := INF
	for space in layout_ref.spaces:
		var b: Dictionary = space["bounds"]
		if x >= float(b["x_min"]) and x <= float(b["x_max"]) and z >= float(b["z_min"]) and z <= float(b["z_max"]):
			return str(space["id"])
		var dx := maxf(maxf(float(b["x_min"]) - x, 0.0), x - float(b["x_max"]))
		var dz := maxf(maxf(float(b["z_min"]) - z, 0.0), z - float(b["z_max"]))
		var dist := dx * dx + dz * dz
		if dist < nearest:
			nearest = dist
			nearest_id = str(space["id"])
	return nearest_id

func _pool_score(entry: Dictionary, room_id: String, x: float, z: float) -> float:
	var spec: Dictionary = entry["spec"]
	var dx := float(spec["x"]) - x
	var dz := float(spec["z"]) - z
	var dist := dx * dx + dz * dz
	var role_cost := 30.0 if str(entry["role"]) == "window" else (8.0 if str(entry["role"]) == "screen" else 0.0)
	return (0.0 if str(entry["room_id"]) == room_id else 1000.0) + role_cost + dist

func update_effects(dt: float) -> void:
	elapsed += dt
	for entry in entries:
		var flicker := str(entry["flicker"])
		if flicker == "none":
			continue
		var level := _flicker_level(entry)
		if absf(level - float(entry["level"])) < 0.001:
			continue
		entry["level"] = level
		var light := entry["light"] as Light3D
		light.light_energy = float(entry["base_energy"]) * level

func _flicker_level(entry: Dictionary) -> float:
	var t := elapsed
	var seed_v := float(entry["seed"])
	if str(entry["flicker"]) == "subtle":
		var level := 0.975 + 0.022 * sin(t * 28.0 + seed_v * 12.0) + 0.01 * sin(t * 71.0 + seed_v * 5.0)
		var step: float = floor(t * 16.0 + seed_v * 7.0)
		var noise := _hash(seed_v * 91.7 + step * 2.31)
		if noise < 0.028:
			level *= 0.42 + noise * 10.0
		return clampf(level, 0.25, 1.0)
	var level2 := 0.84 + 0.08 * sin(t * 11.0 + seed_v * 9.0) + 0.05 * sin(t * 37.0 + seed_v * 3.0)
	var step2: float = floor(t * 20.0 + seed_v * 11.0)
	var noise2 := _hash(seed_v * 57.1 + step2 * 1.71)
	if noise2 < 0.1:
		level2 *= 0.25 + noise2 * 2.5
	elif noise2 < 0.26:
		level2 *= 0.62
	return clampf(level2, 0.08, 1.0)

func _hash(seed_v: float) -> float:
	var x := sin(seed_v * 12.9898) * 43758.5453
	return x - floor(x)