shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float jitter_px : hint_range(0.0, 8.0) = 2.6;
uniform float stroke_spacing : hint_range(3.0, 24.0) = 7.0;
uniform float edge_threshold : hint_range(0.01, 1.0) = 0.15;
uniform vec4 chalk_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);

float chalk_noise(vec2 cell) {
	vec3 seed = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float luminance(vec2 uv) {
	return dot(texture(screen_texture, uv).rgb, vec3(0.2126, 0.7152, 0.0722));
}

float sobel(vec2 uv, vec2 step_uv) {
	float tl = luminance(uv + vec2(-step_uv.x, -step_uv.y));
	float tc = luminance(uv + vec2(0.0, -step_uv.y));
	float tr = luminance(uv + vec2(step_uv.x, -step_uv.y));
	float ml = luminance(uv + vec2(-step_uv.x, 0.0));
	float mr = luminance(uv + vec2(step_uv.x, 0.0));
	float bl = luminance(uv + vec2(-step_uv.x, step_uv.y));
	float bc = luminance(uv + vec2(0.0, step_uv.y));
	float br = luminance(uv + vec2(step_uv.x, step_uv.y));
	vec2 gradient = vec2(tr + 2.0 * mr + br - tl - 2.0 * ml - bl,
			bl + 2.0 * bc + br - tl - 2.0 * tc - tr);
	return length(gradient);
}

void fragment() {
	float tick = floor(TIME * 8.0);
	vec2 px = FRAGCOORD.xy;
	vec2 cell = floor(px / stroke_spacing) + vec2(tick, -tick);
	vec2 jitter = (vec2(chalk_noise(cell), chalk_noise(cell + 31.0)) * 2.0 - 1.0) * jitter_px;
	vec2 uv = SCREEN_UV + jitter * SCREEN_PIXEL_SIZE;
	vec3 scene = texture(screen_texture, uv).rgb;
	float tone = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	float grain = chalk_noise(floor(px));
	float phase = (px.y + jitter.y + 0.55 * px.x) / stroke_spacing;
	float hatch = 1.0 - smoothstep(0.04, 0.21, abs(fract(phase) - 0.5));
	float edge = smoothstep(edge_threshold, edge_threshold + 0.12,
			sobel(uv, SCREEN_PIXEL_SIZE * 1.5));
	vec3 board = scene * 0.42 + vec3(0.035, 0.045, 0.055);
	float chalk = max(edge, hatch * (0.18 + 0.44 * (1.0 - tone))) * (0.55 + 0.45 * grain);
	COLOR = vec4(mix(board, chalk_color.rgb, chalk), 1.0);
}
