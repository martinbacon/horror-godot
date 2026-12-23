class_name FirstRoomLighting
extends Node3D

## Hand-tuned lighting for the initial safe house: a failing warm ceiling
## tube over the focal radio/CRT, an amber desk lamp, a warm sofa lamp, the
## table lamp by the display cabinet, a cold CRT glow, a warm central ceiling
## fixture and a practical entrance fixture above the sealed door.

var flicker_level: float = 1.0
var active: bool = true
var focal_light: SpotLight3D
var desk_light: OmniLight3D
var tv_light: OmniLight3D
var entrance_light: OmniLight3D
var center_light: OmniLight3D
var lounge_light: OmniLight3D
var right_lamp_light: OmniLight3D
var radio_light: OmniLight3D

var focal_base_energy: float = 10.5
var tv_base_energy: float = 3.0
var entrance_base_energy: float = 3.8
var center_base_energy: float = 3.0
var desk_base_energy: float = 4.6
var lounge_base_energy: float = 3.4
var right_lamp_base_energy: float = 3.4
var radio_base_energy: float = 1.1

var elapsed: float = 0.0
var disturb_remaining: float = 0.0
var burst_active: bool = false
var burst_start: float = 0.0
var burst_duration: float = 0.0
var burst_step: float = 0.04
var burst_seed: float = 0.0
var next_burst_at: float = 2.6

func _ready() -> void:
	_setup()

func _setup() -> void:
	if focal_light != null:
		return
	focal_light = SpotLight3D.new()
	focal_light.name = "focalFluorescent"
	add_child(focal_light)
	focal_light.position = Vector3(0, 2.64, 3.85)
	focal_light.look_at(focal_light.position + Vector3(0, -1, 0.16), Vector3.UP)
	focal_light.spot_range = 18.0
	focal_light.spot_angle = 66.0
	focal_light.spot_angle_attenuation = 1.15
	focal_light.spot_attenuation = 1.0
	focal_light.light_color = Color(1.0, 0.82, 0.58)
	focal_light.light_specular = 0.04
	focal_light.light_energy = focal_base_energy
	focal_light.shadow_enabled = true
	focal_light.shadow_bias = 0.045
	focal_light.shadow_normal_bias = 1.5
	focal_light.shadow_blur = 1.4

	desk_light = _make_omni("deskLampLight", Vector3(-3.56, 1.22, 2.05), 5.8, 1.15, Color(1.0, 0.64, 0.36), desk_base_energy)
	lounge_light = _make_omni("loungeLampLight", Vector3(-3.58, 0.92, 2.44), 4.8, 1.2, Color(1.0, 0.62, 0.34), lounge_base_energy)
	right_lamp_light = _make_omni("rightTableLampLight", Vector3(3.60, 0.92, 0.90), 5.6, 1.15, Color(1.0, 0.64, 0.36), right_lamp_base_energy)
	tv_light = _make_omni("tvGlow", Vector3(-0.5, 1.44, 4.95), 4.9, 1.1, Color(0.45, 0.64, 0.88), tv_base_energy)
	center_light = _make_omni("centerCeilingLight", Vector3(0.0, 2.52, -0.55), 6.6, 1.15, Color(0.98, 0.83, 0.62), center_base_energy)
	entrance_light = _make_omni("entranceLampLight", Vector3(0.0, 2.25, -5.42), 6.6, 1.2, Color(1.0, 0.58, 0.32), entrance_base_energy)
	radio_light = _make_omni("radioGlow", Vector3(0.52, 1.28, 5.06), 2.4, 1.35, Color(1.0, 0.40, 0.22), radio_base_energy)

func _make_omni(light_name: String, pos: Vector3, omni_range: float, attenuation: float, color: Color, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = light_name
	light.position = pos
	light.omni_range = omni_range
	light.omni_attenuation = attenuation
	light.light_color = color
	light.light_specular = 0.03
	light.light_energy = energy
	add_child(light)
	return light

func _all_lights() -> Array[Light3D]:
	var out: Array[Light3D] = []
	var lights: Array = [focal_light, desk_light, tv_light, entrance_light, center_light, lounge_light, right_lamp_light, radio_light]
	for light in lights:
		if light is Light3D:
			out.append(light as Light3D)
	return out

func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	for light in _all_lights():
		light.visible = active

func trigger_disturbance(seconds: float) -> void:
	disturb_remaining = maxf(disturb_remaining, seconds)

func reset() -> void:
	disturb_remaining = 0.0
	burst_active = false
	burst_start = 0.0
	burst_duration = 0.0
	next_burst_at = elapsed + 2.6
	flicker_level = 1.0

func update_lighting(dt: float) -> float:
	if not active:
		return flicker_level
	elapsed += dt
	var t: float = elapsed
	var level: float = 0.955 + 0.028 * sin(t * 37.0) + 0.013 * sin(t * 89.1)
	if disturb_remaining > 0.0:
		disturb_remaining = maxf(0.0, disturb_remaining - dt)
		var hold: float = floor(t * 24.0)
		var noise: float = _hash(hold * 1.317 + 4.2)
		level = 0.48 + 0.38 * sin(t * 15.3) * sin(t * 4.1)
		level *= 0.75 + 0.25 * sin(t * 67.0)
		if noise < 0.24:
			level = 0.04
		elif noise < 0.44:
			level *= 0.35
	elif burst_active:
		var local: float = t - burst_start
		if local >= burst_duration:
			burst_active = false
		else:
			var step: float = floor(local / burst_step)
			var noise2 := _hash(burst_seed + step * 7.13)
			level = 0.05 if noise2 < 0.34 else (0.32 if noise2 < 0.58 else 0.92)
	elif t >= next_burst_at:
		burst_active = true
		burst_start = t
		burst_duration = 0.14 + randf() * 0.55
		burst_step = 0.028 + randf() * 0.04
		burst_seed = randf() * 1000.0
		next_burst_at = t + burst_duration + 5.5 + randf() * 8.5
	level = clampf(level, 0.0, 1.0)
	flicker_level = level
	focal_light.light_energy = focal_base_energy * level * level
	entrance_light.light_energy = entrance_base_energy * (0.95 + 0.05 * sin(t * 5.1))
	center_light.light_energy = center_base_energy * (0.98 + 0.02 * sin(t * 2.3))
	desk_light.light_energy = desk_base_energy * (0.98 + 0.02 * sin(t * 3.7))
	lounge_light.light_energy = lounge_base_energy * (0.98 + 0.02 * sin(t * 2.9))
	right_lamp_light.light_energy = right_lamp_base_energy * (0.98 + 0.02 * sin(t * 3.1))
	var screen_glow: float = 0.9 + 0.08 * sin(t * 16.7) + 0.04 * sin(t * 43.3)
	if disturb_remaining > 0.0:
		screen_glow = 0.62 + 0.35 * absf(sin(t * 23.0))
	tv_light.light_energy = tv_base_energy * screen_glow
	var radio_glow: float = 0.85 + 0.15 * sin(t * 2.1)
	if disturb_remaining > 0.0:
		radio_glow = 0.65 + 0.5 * absf(sin(t * 17.0))
	radio_light.light_energy = radio_base_energy * radio_glow
	return flicker_level

func _hash(seed_v: float) -> float:
	var x := sin(seed_v * 12.9898) * 43758.5453
	return x - floor(x)
