class_name Flashlight
extends SpotLight3D

## Handheld flashlight. Attached under the player camera, it owns battery
## charge, low-battery flicker and the on/off state.

signal depleted

var enabled: bool = false
var battery: float = float(GameConfig.FLASHLIGHT["max_battery"])
var elapsed: float = 0.0
var depleted_notified: bool = false

func _ready() -> void:
	visible = false
	layout()

func layout() -> void:
	spot_range = float(GameConfig.FLASHLIGHT["range"])
	spot_angle = rad_to_deg(float(GameConfig.FLASHLIGHT["angle"]))
	spot_attenuation = float(GameConfig.FLASHLIGHT["exponent"]) * 0.55
	spot_angle_attenuation = 0.6
	light_color = Color(0.88, 0.93, 1.0)
	light_specular = 0.02
	light_energy = float(GameConfig.FLASHLIGHT["intensity"]) * 0.72
	shadow_enabled = false

func toggle() -> bool:
	if battery <= 0.0:
		return false
	enabled = not enabled
	visible = enabled
	depleted_notified = false
	return true

func set_enabled(value: bool) -> void:
	enabled = value and battery > 0.0
	visible = enabled

func recharge(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var before := battery
	battery = minf(float(GameConfig.FLASHLIGHT["max_battery"]), battery + amount)
	if battery > 0.0:
		depleted_notified = false
	return battery - before

func update_flashlight(dt: float, active: bool) -> void:
	var cfg: Dictionary = GameConfig.FLASHLIGHT
	if enabled and active:
		battery = maxf(0.0, battery - float(cfg["battery_drain_per_second"]) * dt)
		if battery <= 0.0 and not depleted_notified:
			depleted_notified = true
			enabled = false
			visible = false
			depleted.emit()
	if not enabled or battery <= 0.0:
		return
	var intensity := float(cfg["intensity"]) * 0.72
	var low := float(cfg["low_battery_threshold"])
	if battery <= low:
		elapsed += dt
		var charge_factor := battery / maxf(low, 1.0)
		var flicker := 0.78 + 0.16 * sin(elapsed * 37.0) * sin(elapsed * 7.3)
		intensity *= (0.45 + 0.55 * charge_factor) * flicker
	light_energy = intensity

func reset() -> void:
	enabled = false
	battery = float(GameConfig.FLASHLIGHT["max_battery"])
	elapsed = 0.0
	depleted_notified = false
	light_energy = float(GameConfig.FLASHLIGHT["intensity"]) * 0.72
	visible = false