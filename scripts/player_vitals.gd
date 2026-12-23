class_name PlayerVitals
extends RefCounted

## Health and stamina state. No rendering or input dependencies.

var max_hp: float = float(GameConfig.VITALS["max_hp"])
var max_stamina: float = float(GameConfig.VITALS["max_stamina"])
var hp: float = float(GameConfig.VITALS["max_hp"])
var stamina: float = float(GameConfig.VITALS["max_stamina"])
var exhausted: bool = false
var dead: bool = false
var stamina_regen_delay: float = 0.0

func can_sprint() -> bool:
	return not dead and not exhausted and stamina > 0.0

func apply_damage(amount: float) -> float:
	if dead or amount <= 0.0:
		return 0.0
	var dealt := minf(hp, amount)
	hp -= dealt
	if hp <= 0.0:
		hp = 0.0
		dead = true
		stamina = 0.0
		exhausted = true
	return dealt

func heal(amount: float) -> float:
	if dead or amount <= 0.0 or hp >= max_hp:
		return 0.0
	var healed := minf(max_hp - hp, amount)
	hp += healed
	return healed

func update(dt: float, sprinting: bool) -> void:
	if dead:
		return
	if sprinting and stamina > 0.0:
		stamina = maxf(0.0, stamina - float(GameConfig.VITALS["sprint_drain_per_second"]) * dt)
		stamina_regen_delay = float(GameConfig.VITALS["stamina_regen_delay"])
		if stamina <= 0.0:
			exhausted = true
		return
	if stamina_regen_delay > 0.0:
		stamina_regen_delay = maxf(0.0, stamina_regen_delay - dt)
		return
	if stamina < max_stamina:
		stamina = minf(max_stamina, stamina + float(GameConfig.VITALS["stamina_regen_per_second"]) * dt)
	if exhausted and stamina >= float(GameConfig.VITALS["stamina_recover_threshold"]):
		exhausted = false

func reset() -> void:
	hp = max_hp
	stamina = max_stamina
	exhausted = false
	dead = false
	stamina_regen_delay = 0.0