shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform int levels : hint_range(2, 16) = 4;
uniform float saturation : hint_range(0.0, 3.0) = 1.4;
uniform float edge_threshold : hint_range(0.01, 1.0) = 0.07;
uniform vec4 color_a : source_color = vec4(0.12, 0.05, 0.30, 1.0);
uniform vec4 color_b : source_color = vec4(0.60, 0.15, 0.84, 1.0);
uniform vec4 color_c : source_color = vec4(0.04, 0.83, 0.88, 1.0);
uniform vec4 color_d : source_color = vec4(0.98, 0.97, 0.35, 1.0);

void fragment() {
	vec3 scene = texture(screen_texture, SCREEN_UV).rgb;
	vec3 weights = vec3(0.2126, 0.7152, 0.0722);
	vec3 vivid = clamp(mix(vec3(dot(scene, weights)), scene, saturation), 0.0, 1.0);
	float steps = float(max(levels - 1, 1));
	vec3 posterized = round(vivid * steps) / steps;
	float tone = dot(posterized, weights);
	vec3 ink = mix(color_a.rgb, color_b.rgb, step(0.20, tone));
	ink = mix(ink, color_c.rgb, step(0.47, tone));
	ink = mix(ink, color_d.rgb, step(0.70, tone));
	// O contorno separa superfícies vizinhas que caíram na mesma faixa da paleta.
	vec3 right = texture(screen_texture, SCREEN_UV + vec2(SCREEN_PIXEL_SIZE.x, 0.0)).rgb;
	vec3 below = texture(screen_texture, SCREEN_UV + vec2(0.0, SCREEN_PIXEL_SIZE.y)).rgb;
	float edge = max(abs(dot(scene - right, weights)), abs(dot(scene - below, weights)));
	vec3 outline = tone < 0.20 ? color_c.rgb : color_a.rgb;
	COLOR = vec4(mix(ink, outline, step(edge_threshold, edge)), 1.0);
}
