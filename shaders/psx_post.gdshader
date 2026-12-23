shader_type canvas_item;

// PSX final grade: muted palette, 5-bit ordered dithering, light temporal
// grain and a soft vignette. Works over the low-resolution 3D viewport.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float time_seconds = 0.0;

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(a * 0.5) * 0.25 + bayer2(a);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 virtual_res = vec2(640.0, 360.0);
	vec2 pixel = floor(uv * virtual_res);
	vec3 color = texture(screen_texture, uv).rgb;

	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(luma), color, 0.88);
	color *= vec3(0.96, 1.0, 0.98);
	color = color * 1.03 + vec3(0.002);
	color = pow(max(color, vec3(0.0)), vec3(0.97));

	float levels = 31.0;
	float threshold = bayer4(pixel) - 0.5;
	vec3 dithered = floor(color * levels + threshold + 0.5) / levels;
	color = mix(color, dithered, 0.82);

	float noise = hash12(pixel + floor(time_seconds * 18.0) * 17.0) - 0.5;
	color += vec3(noise * 0.014);

	vec2 q = (uv - 0.5) * vec2(virtual_res.x / virtual_res.y, 1.0);
	float vignette = 1.0 - smoothstep(0.3, 0.85, length(q));
	color *= mix(0.68, 1.0, vignette);

	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
