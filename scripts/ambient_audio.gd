class_name AmbientAudio
extends RefCounted

## Layered soundscape: music bed, room tone, spatial electrical buzz and radio
## static, randomised distant one-shots, transmission sequence and footsteps.

const TRANSMISSION_DURATION := 8.4
const FOOTSTEP_COUNT := 8
const DISTANT_EVENTS := [
	{"sound_id": "oneWoodCreak", "anchor": "ceiling", "min_volume": 0.55, "max_volume": 0.8, "min_rate": 0.82, "max_rate": 1.0},
	{"sound_id": "oneWoodCrack", "anchor": "door", "min_volume": 0.5, "max_volume": 0.75, "min_rate": 0.85, "max_rate": 1.05},
	{"sound_id": "oneImpact10", "anchor": "pipes", "min_volume": 0.45, "max_volume": 0.65, "min_rate": 0.9, "max_rate": 1.0},
	{"sound_id": "oneImpact15", "anchor": "far_corner", "min_volume": 0.45, "max_volume": 0.65, "min_rate": 0.85, "max_rate": 1.0},
	{"sound_id": "oneRustyGate", "anchor": "door", "min_volume": 0.5, "max_volume": 0.75, "min_rate": 0.8, "max_rate": 0.95},
	{"sound_id": "oneFallDistant", "anchor": "vent", "min_volume": 0.4, "max_volume": 0.6, "min_rate": 0.85, "max_rate": 1.0},
	{"sound_id": "oneChills", "anchor": "far_corner", "min_volume": 0.45, "max_volume": 0.65, "min_rate": 0.9, "max_rate": 1.0},
	{"sound_id": "oneMonsterDistant", "anchor": "far_corner", "min_volume": 0.32, "max_volume": 0.48, "min_rate": 0.92, "max_rate": 1.0},
]

var audio: AudioManager
var anchors: Dictionary = {}
var local_anchors: Dictionary = {}
var footstep_ids: Array[String] = []
var footstep_index: int = 0
var last_spatial_x: float = NAN
var last_spatial_z: float = NAN
var last_spatial_initial: Variant = null
var elapsed: float = 0.0
var next_distant_at: float = 6.5
var last_event_index: int = -1
var paused: bool = false
var transmitting: bool = false
var transmission_timer: float = 0.0
var ritual_triggered: bool = false
var chills_triggered: bool = false
var next_distant_after_transmission: float = 7.0
var current_buzz_volume: float = 0.0
var current_static_volume: float = 0.0
var applied_buzz_volume: float = -1.0
var applied_static_volume: float = -1.0
var on_transmission_state_change: Callable = Callable()
var on_transmission_pulse: Callable = Callable()

func _init(audio_manager: AudioManager, audio_anchors: Dictionary) -> void:
	audio = audio_manager
	anchors = audio_anchors.duplicate()
	local_anchors = audio_anchors.duplicate()
	var cfg: Dictionary = GameConfig.AUDIO
	audio.register("music", {"file": "ambient_music.ogg", "loop": true, "start_on_unlock": true, "volume": float(cfg["music_volume"])})
	audio.register("pressure", {"file": "ambience_pressure.ogg", "loop": true, "start_on_unlock": true, "volume": float(cfg["pressure_volume"])})
	audio.register("radioStatic", {"file": "radio_static.wav", "loop": true, "start_on_unlock": true, "volume": float(cfg["radio_static_idle"]), "spatial": true, "max_distance": 8.0, "ref_distance": 1.0})
	audio.set_sound_position("radioStatic", anchors["radio"])
	audio.register("lightBuzz", {"file": "light_buzz.ogg", "loop": true, "start_on_unlock": true, "volume": float(cfg["light_buzz_idle"]), "spatial": true, "max_distance": 9.0, "ref_distance": 1.2})
	audio.set_sound_position("lightBuzz", anchors["lamp"])
	audio.register("transmission", {"file": "transmission_watching.ogg", "spatial": true, "max_distance": 12.0, "ref_distance": 1.2, "volume": 1.0})
	for i in range(1, FOOTSTEP_COUNT + 1):
		var id := "footstep%d" % i
		footstep_ids.append(id)
		audio.register(id, {"file": "footstep_%d.ogg" % i, "volume": float(cfg["footstep_walk"])})
	audio.register("oneWoodCreak", {"file": "one_wood_creak.ogg", "spatial": true, "max_distance": 14.0, "ref_distance": 1.5})
	audio.register("oneWoodCrack", {"file": "one_wood_crack.ogg", "spatial": true, "max_distance": 14.0, "ref_distance": 1.5})
	audio.register("oneImpact10", {"file": "one_impact_10.ogg", "spatial": true, "max_distance": 16.0, "ref_distance": 1.5})
	audio.register("oneImpact15", {"file": "one_impact_15.ogg", "spatial": true, "max_distance": 16.0, "ref_distance": 1.5})
	audio.register("oneRustyGate", {"file": "one_rusty_gate.ogg", "spatial": true, "max_distance": 15.0, "ref_distance": 1.5})
	audio.register("oneFallDistant", {"file": "one_fall_distant.ogg", "spatial": true, "max_distance": 16.0, "ref_distance": 1.5})
	audio.register("oneChills", {"file": "one_chills.ogg", "spatial": true, "max_distance": 16.0, "ref_distance": 1.5})
	audio.register("oneMonsterDistant", {"file": "one_monster_distant.ogg", "spatial": true, "max_distance": 18.0, "ref_distance": 2.0})
	audio.register("oneRitual", {"file": "one_ritual.ogg", "spatial": true, "max_distance": 16.0, "ref_distance": 1.5})
	audio.register("switchClick", {"file": "switch_click.ogg", "volume": 0.55})
	audio.register("uiClick", {"file": "ui_click.ogg", "volume": 0.5})
	current_buzz_volume = float(cfg["light_buzz_idle"])
	current_static_volume = float(cfg["radio_static_idle"])

func is_transmitting() -> bool:
	return transmitting

func set_spatial_origin(x: float, z: float, initial_room: bool) -> void:
	if last_spatial_initial == initial_room and absf(x - last_spatial_x) < 0.6 and absf(z - last_spatial_z) < 0.6:
		return
	last_spatial_x = x
	last_spatial_z = z
	last_spatial_initial = initial_room
	if initial_room:
		local_anchors = anchors.duplicate()
		audio.set_sound_position("lightBuzz", anchors["lamp"])
	else:
		local_anchors["radio"] = Vector3(x + 2.5, 1.28, z + 0.5)
		local_anchors["lamp"] = Vector3(x, 2.55, z)
		local_anchors["ceiling"] = Vector3(x - 1.6, 2.7, z - 1.4)
		local_anchors["door"] = Vector3(x, 1.5, z + 3.0)
		local_anchors["vent"] = Vector3(x + 3.0, 2.2, z - 3.2)
		local_anchors["far_corner"] = Vector3(x + 3.4, 1.9, z - 4.0)
		local_anchors["pipes"] = Vector3(x - 3.4, 1.55, z - 3.8)
		audio.set_sound_position("lightBuzz", local_anchors["lamp"])
	audio.set_sound_position("radioStatic", anchors["radio"])

func update(dt: float, light_flicker: float) -> void:
	if not audio.is_started() or paused:
		return
	elapsed += dt
	var cfg: Dictionary = GameConfig.AUDIO
	if transmitting:
		transmission_timer += dt
		if not ritual_triggered and transmission_timer >= 2.1:
			ritual_triggered = true
			audio.play("oneRitual", {"volume": 0.42, "position": anchors["far_corner"], "restart": true})
		if not chills_triggered and transmission_timer >= 5.2:
			chills_triggered = true
			audio.play("oneChills", {"volume": 0.5, "position": anchors["pipes"], "restart": true})
			if on_transmission_pulse.is_valid():
				on_transmission_pulse.call()
		if transmission_timer >= TRANSMISSION_DURATION:
			stop_transmission()
	elif elapsed >= next_distant_at:
		_play_distant_event()
		next_distant_at = elapsed + 14.0 + randf() * 13.0

	var flicker := clampf(light_flicker, 0.0, 1.0)
	var buzz_target := float(cfg["light_buzz_idle"]) + (1.0 - flicker) * float(cfg["light_buzz_flicker"]) + (0.02 if transmitting else 0.0)
	current_buzz_volume += (buzz_target - current_buzz_volume) * (1.0 - exp(-14.0 * dt))
	if absf(current_buzz_volume - applied_buzz_volume) > 0.001:
		applied_buzz_volume = current_buzz_volume
		audio.set_volume("lightBuzz", current_buzz_volume)
	var static_target := float(cfg["radio_static_active"]) if transmitting else float(cfg["radio_static_idle"])
	current_static_volume += (static_target - current_static_volume) * (1.0 - exp(-7.0 * dt))
	if absf(current_static_volume - applied_static_volume) > 0.001:
		applied_static_volume = current_static_volume
		audio.set_volume("radioStatic", current_static_volume)

func play_footstep(sprinting: bool) -> void:
	if not audio.is_started() or paused:
		return
	var cfg: Dictionary = GameConfig.AUDIO
	footstep_index = (footstep_index + 1) % footstep_ids.size()
	var base_volume := float(cfg["footstep_sprint"]) if sprinting else float(cfg["footstep_walk"])
	var volume := base_volume * (0.9 + randf() * 0.2)
	var rate := 0.94 + randf() * 0.13
	audio.play(footstep_ids[footstep_index], {"volume": volume, "rate": rate, "restart": true})

func toggle_transmission() -> bool:
	if transmitting:
		stop_transmission()
		return false
	start_transmission()
	return true

func stop_transmission() -> void:
	if not transmitting:
		return
	transmitting = false
	audio.stop("transmission")
	audio.play("switchClick", {"volume": 0.45, "restart": true})
	next_distant_at = maxf(next_distant_at, elapsed + next_distant_after_transmission)
	if on_transmission_state_change.is_valid():
		on_transmission_state_change.call(false)

func set_paused(value: bool) -> void:
	paused = value
	if paused and transmitting:
		stop_transmission()

func reset() -> void:
	if transmitting:
		stop_transmission()
	var cfg: Dictionary = GameConfig.AUDIO
	paused = false
	elapsed = 0.0
	next_distant_at = 6.5
	last_event_index = -1
	transmission_timer = 0.0
	ritual_triggered = false
	chills_triggered = false
	current_buzz_volume = float(cfg["light_buzz_idle"])
	current_static_volume = float(cfg["radio_static_idle"])
	applied_buzz_volume = -1.0
	applied_static_volume = -1.0

func play_ui_click() -> void:
	audio.play("uiClick", {"volume": 0.45, "restart": true})

func dispose() -> void:
	on_transmission_state_change = Callable()
	on_transmission_pulse = Callable()
	footstep_ids.clear()

func start_transmission() -> void:
	transmitting = true
	transmission_timer = 0.0
	ritual_triggered = false
	chills_triggered = false
	audio.play("switchClick", {"volume": 0.6, "restart": true})
	audio.play("transmission", {"volume": 1.0, "position": anchors["radio"], "restart": true})
	if on_transmission_state_change.is_valid():
		on_transmission_state_change.call(true)

func _play_distant_event() -> void:
	var index := int(randf() * DISTANT_EVENTS.size()) % DISTANT_EVENTS.size()
	if index == last_event_index:
		index = (index + 1 + int(randf() * (DISTANT_EVENTS.size() - 1))) % DISTANT_EVENTS.size()
	last_event_index = index
	var ev: Dictionary = DISTANT_EVENTS[index]
	var volume := float(ev["min_volume"]) + randf() * (float(ev["max_volume"]) - float(ev["min_volume"]))
	var rate := float(ev["min_rate"]) + randf() * (float(ev["max_rate"]) - float(ev["min_rate"]))
	audio.play(str(ev["sound_id"]), {"volume": volume, "rate": rate, "position": local_anchors[str(ev["anchor"])], "restart": true})