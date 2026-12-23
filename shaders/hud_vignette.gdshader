shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.17, 0.035, 0.027, 1.0);
uniform float inner_radius = 0.32;
uniform float outer_radius = 0.86;
uniform float strength = 1.0;

void fragment() {
	vec2 p = UV - 0.5;
	p.x *= 1.35;
	float dist = length(p);
	float mask = smoothstep(inner_radius, outer_radius, dist);
	COLOR = vec4(vignette_color.rgb, vignette_color.a * mask * strength);
}
