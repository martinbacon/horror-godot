class_name GenerationConfig
extends Resource

## Seed-configurable residential house generation parameters.

@export var width: float = 18.4
@export var depth: float = 17.6
@export var room_count: int = 5
@export var hall_width: float = 2.3
@export var style: String = "suburban"
@export var condition: String = "lived"
@export var lighting_mood: String = "warm"
@export var furniture_density: float = 0.85
@export var clutter_density: float = 0.75
@export var forced_archetypes: Array[String] = []

static func resolve(seed_value: int, overrides: Dictionary = {}) -> GenerationConfig:
	var cfg := GenerationConfig.new()
	var rng := SeededRandom.create((seed_value ^ 0x51f15e) & 0xffffffff)
	var conditions := ["preserved", "lived", "neglected", "decayed"]
	var moods := ["warm", "dim", "cold", "mixed"]
	var styles := ["suburban", "oldtown", "neglected", "preserved"]
	cfg.width = float(overrides.get("width", 16.8 + floor(rng.call() * 4.0) * 0.8))
	cfg.depth = float(overrides.get("depth", 15.6 + floor(rng.call() * 4.0) * 0.8))
	var inferred_count := 6 if cfg.width >= 19.2 and cfg.depth >= 17.2 else 5
	cfg.room_count = clampi(int(overrides.get("room_count", inferred_count)), 5, 7)
	cfg.hall_width = float(overrides.get("hall_width", 2.05 + rng.call() * 0.5))
	cfg.style = str(overrides.get("style", SeededRandom.pick(rng, styles)))
	cfg.condition = str(overrides.get("condition", SeededRandom.pick(rng, conditions)))
	cfg.lighting_mood = str(overrides.get("lighting_mood", SeededRandom.pick(rng, moods)))
	cfg.furniture_density = float(overrides.get("furniture_density", 0.72 + rng.call() * 0.28))
	cfg.clutter_density = float(overrides.get("clutter_density", 0.55 + rng.call() * 0.45))
	if overrides.has("forced_archetypes"):
		var forced: Array[String] = []
		for item in overrides["forced_archetypes"]:
			forced.append(str(item))
		cfg.forced_archetypes = forced
	return cfg

func to_dict() -> Dictionary:
	return {
		"width": width,
		"depth": depth,
		"room_count": room_count,
		"hall_width": hall_width,
		"style": style,
		"condition": condition,
		"lighting_mood": lighting_mood,
		"furniture_density": furniture_density,
		"clutter_density": clutter_density,
		"forced_archetypes": forced_archetypes.duplicate(),
	}