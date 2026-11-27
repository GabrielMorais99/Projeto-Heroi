shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

// Modo Desenho: por cima do herói, troca o sombreado 3D por cores chapadas com traço de
// tinta nas bordas e uma retícula leve, como um desenho colado no mundo.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float color_steps : hint_range(2.0, 8.0) = 3.0;
uniform float saturation : hint_range(0.0, 3.0) = 1.5;
uniform float ink_width : hint_range(0.0, 1.0) = 0.42;
uniform vec3 ink_color : source_color = vec3(0.04, 0.03, 0.08);
uniform vec3 paper_tint : source_color = vec3(1.0, 0.97, 0.9);
uniform float dot_spacing : hint_range(3.0, 20.0) = 6.0;

void fragment() {
	vec3 scene = texture(screen_texture, SCREEN_UV).rgb;
	float tone = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	vec3 flat_color = clamp(mix(vec3(tone), scene, saturation), 0.0, 1.0);
	flat_color = floor(flat_color * color_steps + 0.5) / color_steps * paper_tint;
	vec2 grid = FRAGCOORD.xy / dot_spacing;
	float dots = step(length(fract(grid) - 0.5), 0.28 * (1.0 - tone));
	flat_color *= 1.0 - 0.25 * dots;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ink = 1.0 - smoothstep(ink_width - 0.08, ink_width, facing);
	ALBEDO = mix(flat_color, ink_color, ink);
}
