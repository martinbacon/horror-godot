shader_type spatial;
render_mode unshaded, cull_disabled;

// Animated CRT static for the initial safe house television. The imported
// crt_screen_mp_1 material has no emission, so this shader owns the glow.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 grid = floor(UV * vec2(96.0, 96.0));
	float frame = floor(TIME * 18.0);
	float noise = hash(grid + vec2(frame * 17.0, frame * 5.0));
	float roll_row = floor(mod(TIME * 17.0, 96.0));
	float row_gain = 1.0;
	if (int(grid.y) == int(roll_row) || int(grid.y) == int(mod(roll_row + 1.0, 96.0))) {
		row_gain = 0.32;
	} else if (int(grid.y) == int(mod(roll_row + 12.0, 96.0))) {
		row_gain = 0.58;
	}
	float edge = 1.0;
	if (UV.x < 0.025 || UV.x > 0.975 || UV.y < 0.025 || UV.y > 0.975) {
		edge = 0.45;
	}
	float value = (0.14 + noise * 0.34) * row_gain * edge;
	ALBEDO = vec3(value * 0.88, value * 0.96, value * 1.04);
}
