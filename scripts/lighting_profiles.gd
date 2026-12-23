class_name LightingProfiles
extends RefCounted

## Per-archetype horror lighting identities. Colors/intensities mirror the
## original profile table; RoomLightRig maps them to Godot Light3D energy.

const ARCHETYPE_LIGHTING := {
	"living": {
		"key": {"color": Color(1.0, 0.78, 0.5), "intensity": 4.8, "range": 6.4, "angle": 2.5, "exponent": 2.6, "flicker_chance": 0.2},
		"lamp": {"color": Color(1.0, 0.63, 0.35), "intensity": 2.9, "range": 3.6},
		"screen": {"color": Color(0.42, 0.6, 0.88), "intensity": 1.5, "range": 3.1},
		"window": {"color": Color(0.4, 0.55, 0.82), "intensity": 0.5, "range": 3.0},
	},
	"bedroom": {
		"key": {"color": Color(0.96, 0.74, 0.5), "intensity": 3.2, "range": 5.6, "angle": 2.5, "exponent": 3.1, "flicker_chance": 0.1},
		"lamp": {"color": Color(1.0, 0.62, 0.34), "intensity": 2.8, "range": 3.2},
		"window": {"color": Color(0.4, 0.55, 0.82), "intensity": 0.5, "range": 2.8},
	},
	"study": {
		"key": {"color": Color(0.9, 0.83, 0.66), "intensity": 3.4, "range": 5.2, "angle": 2.45, "exponent": 3.0, "flicker_chance": 0.1},
		"lamp": {"color": Color(1.0, 0.67, 0.37), "intensity": 3.4, "range": 3.6},
		"window": {"color": Color(0.4, 0.56, 0.85), "intensity": 0.85, "range": 3.4},
	},
	"dining": {
		"key": {"color": Color(1.0, 0.76, 0.46), "intensity": 5.4, "range": 7.4, "angle": 2.35, "exponent": 4.0, "flicker_chance": 0.1},
		"window": {"color": Color(0.4, 0.55, 0.8), "intensity": 0.45, "range": 2.8},
	},
	"storage": {
		"key": {"color": Color(0.84, 0.86, 0.74), "intensity": 6.0, "range": 5.8, "angle": 2.5, "exponent": 2.4, "flicker_chance": 0.45},
	},
	"hallway": {
		"key": {"color": Color(1.0, 0.74, 0.46), "intensity": 4.2, "range": 4.8, "angle": 2.4, "exponent": 3.8, "flicker_chance": 0.22},
		"lamp": {"color": Color(1.0, 0.63, 0.35), "intensity": 2.0, "range": 3.0},
	},
}

const CONDITION_INTENSITY := {"preserved": 1.06, "lived": 1.0, "neglected": 0.96, "decayed": 0.92}
const CONDITION_RANGE := {"preserved": 1.04, "lived": 1.0, "neglected": 0.97, "decayed": 0.94}
const STYLE_FILL := {"suburban": 1.0, "oldtown": 0.94, "neglected": 0.9, "preserved": 1.04}

static func roll_flicker(rng: Callable, chance: float, condition: String) -> String:
	if chance <= 0.0:
		return "none"
	var bias := 1.0
	if condition == "preserved":
		bias = 0.55
	elif condition == "lived":
		bias = 1.0
	elif condition == "neglected":
		bias = 1.35
	else:
		bias = 1.8
	if rng.call() >= chance * bias:
		return "none"
	if condition == "decayed" and rng.call() < 0.35:
		return "unstable"
	return "subtle"

static func resolve_room_light(raw: Dictionary, context: Dictionary) -> Dictionary:
	var role := str(context.get("role", "practical"))
	var kind := str(context.get("kind", "point"))
	var col: Color = raw.get("color", Color.WHITE)
	var r := col.r
	var g := col.g
	var b := col.b
	var intensity := float(raw.get("intensity", 1.0)) * float(CONDITION_INTENSITY.get(str(context.get("condition", "lived")), 1.0))
	var range_m := float(raw.get("range", 4.0)) * float(CONDITION_RANGE.get(str(context.get("condition", "lived")), 1.0))
	var style := str(context.get("style", "suburban"))
	if style == "oldtown":
		r *= 1.02; g *= 0.96; b *= 0.86; intensity *= 0.96
	elif style == "neglected":
		r *= 0.94; g *= 0.95; b *= 0.94; intensity *= 0.93
	elif style == "preserved":
		r *= 1.02; g *= 1.01; b *= 0.98; intensity *= 1.03
	var mood := str(context.get("mood", "warm"))
	var index := int(context.get("index", 0))
	if mood == "warm":
		g *= 0.9; b *= 0.78
	elif mood == "dim":
		intensity *= 0.7; range_m *= 0.92
	elif mood == "cold":
		r *= 0.82; g *= 0.94; b *= 1.08; intensity *= 0.9
	elif role == "practical" or role == "screen":
		intensity *= 0.95
	elif index % 3 == 0:
		r *= 0.82; g *= 0.95; b *= 1.05; intensity *= 0.82
	else:
		intensity *= 0.94

	var angle := float(raw.get("angle", 1.0))
	var exponent := float(raw.get("exponent", 1.5))
	var safehouse := bool(context.get("safehouse", false))
	if safehouse:
		if role in ["key", "practical", "accent"]:
			r *= 1.02; g *= 0.96; b *= 0.86
			intensity *= 1.34 if role == "key" else 1.14
			range_m *= 1.1
			exponent *= 0.86
			angle = minf(PI * 0.5, angle * 1.08)
		else:
			intensity *= 0.85

	var result := raw.duplicate(true)
	result["color"] = Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0))
	result["intensity"] = intensity
	result["range"] = range_m
	result["kind"] = kind
	result["angle"] = angle
	result["exponent"] = exponent
	result["role"] = role
	result["flicker"] = "none" if safehouse else str(raw.get("flicker", "none"))
	return result

static func fill_intensity_for(options: Dictionary) -> float:
	var base := 0.34 if str(options.get("mode", "house")) == "safehouse" else 0.28
	var mood := str(options.get("mood", "warm"))
	var mood_mul := 0.72 if mood == "dim" else (1.0 if mood == "warm" else (0.92 if mood == "cold" else 0.96))
	return base * float(STYLE_FILL.get(str(options.get("style", "suburban")), 1.0)) * float(CONDITION_INTENSITY.get(str(options.get("condition", "lived")), 1.0)) * mood_mul

static func fill_colors_for(mode: String) -> Dictionary:
	if mode == "safehouse":
		return {"diffuse": [0.46, 0.4, 0.32], "ground": [0.06, 0.05, 0.04]}
	return {"diffuse": [0.36, 0.38, 0.43], "ground": [0.045, 0.04, 0.038]}