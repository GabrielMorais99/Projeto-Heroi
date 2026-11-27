shader_type canvas_item;
render_mode unshaded;

// Dimensão em pixel art: a tela vira blocos grandes com poucas cores por canal.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float pixel_size : hint_range(2.0, 24.0) = 7.0;
uniform float color_steps : hint_range(2.0, 16.0) = 5.0;
uniform float saturation : hint_range(0.0, 3.0) = 1.35;
uniform float grid_strength : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	vec2 block = floor(FRAGCOORD.xy / pixel_size) * pixel_size + pixel_size * 0.5;
	vec3 scene = texture(screen_texture, block * SCREEN_PIXEL_SIZE).rgb;
	float tone = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	scene = clamp(mix(vec3(tone), scene, saturation), 0.0, 1.0);
	scene = floor(scene * color_steps + 0.5) / color_steps;
	vec2 cell = fract(FRAGCOORD.xy / pixel_size);
	float seam = step(cell.x, 1.0 / pixel_size) + step(cell.y, 1.0 / pixel_size);
	COLOR = vec4(scene * (1.0 - grid_strength * clamp(seam, 0.0, 1.0)), 1.0);
}
