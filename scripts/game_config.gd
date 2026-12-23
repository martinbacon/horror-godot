class_name GameConfig
extends RefCounted

## Central gameplay and presentation tuning. Values mirror the original
## Babylon.js prototype so the migrated Godot game preserves its feel.

const ROOM := {
	"width": 8.0,
	"length": 12.0,
	"height": 3.0,
	"half_width": 4.0,
	"half_length": 6.0,
}

const WORLD := {
	"half_width": 64.0,
	"half_length": 1024.0,
	"wall_inset": 0.0,
}

const SAFEHOUSE_START_NUMBER := 1

const PROCEDURAL := {
	"cell_size": 2.4,
	"door_gap_half": 0.56,
	"wall_height": 3.0,
	"attachment_offset": 0.22,
	"exit_attach_offset": 0.11,
}

const PLAYER := {
	"radius": 0.3,
	"height": 1.75,
	"eye_height": 1.62,
	"step_height": 0.28,
	"walk_speed": 4.2,
	"sprint_speed": 6.4,
	"jump_height": 1.1,
	"gravity": 24.0,
	"ground_acceleration": 75.0,
	"ground_deceleration": 65.0,
	"air_acceleration": 18.0,
	"coyote_time": 0.08,
	"jump_buffer_time": 0.12,
	"mouse_sensitivity": 0.0021,
	"min_pitch": -1.42,
	"max_pitch": 1.42,
	"base_fov": 74.0,
	"sprint_fov": 79.0,
	"bob_rate": 1.55,
	"bob_vertical": 0.034,
	"bob_horizontal": 0.022,
	"bob_roll": 0.0038,
	"strafe_roll": 0.013,
	"interact_distance": 2.6,
}

const VITALS := {
	"max_hp": 100.0,
	"max_stamina": 100.0,
	"sprint_drain_per_second": 18.0,
	"stamina_regen_per_second": 22.0,
	"stamina_regen_delay": 0.8,
	"stamina_recover_threshold": 25.0,
	"medkit_heal": 35.0,
}

const FLASHLIGHT := {
	"max_battery": 100.0,
	"battery_drain_per_second": 0.55,
	"battery_refill_amount": 100.0,
	"low_battery_threshold": 20.0,
	"intensity": 4.6,
	"range": 16.0,
	"angle": 0.56,
	"exponent": 2.2,
}

const INVENTORY_SLOTS := 4

const HAZARDS := {
	"radio_pulse_damage": 10.0,
	"radio_pulse_radius": 2.1,
}

const SPAWN := {
	"x": 0.0,
	"y": 0.0,
	"z": -4.35,
	"yaw": 0.0,
}

const RENDER := {
	"target_height": 360.0,
	"fog_density": 0.048,
	"fog_color": Color(0.01, 0.014, 0.018),
	"clear_color": Color(0.002, 0.003, 0.004),
	"ambient_color": Color(0.035, 0.045, 0.06),
}

const AUDIO := {
	"master_volume": 0.9,
	"music_volume": 0.26,
	"pressure_volume": 0.42,
	"radio_static_idle": 0.045,
	"radio_static_active": 0.2,
	"light_buzz_idle": 0.028,
	"light_buzz_flicker": 0.085,
	"footstep_walk": 0.36,
	"footstep_sprint": 0.5,
}

const INTERACTION_LAYER := 2
const WORLD_LAYER := 1

const FLOOR_Y := 0.0
const CEILING_BOTTOM := 2.895
const ENVIRONMENT_FLOOR_Y := 0.004
const ENVIRONMENT_CEILING_Y := 2.995

static func pitch_to_jump_velocity() -> float:
	return sqrt(2.0 * float(PLAYER.gravity) * float(PLAYER.jump_height))