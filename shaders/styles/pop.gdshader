shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float dot_spacing : hint_range(4.0, 32.0) = 10.0;
uniform float saturation : hint_range(0.0, 4.0) = 1.8;
uniform float edge_threshold : hint_range(0.01, 1.0) = 0.22;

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
	vec3 scene = texture(screen_texture, SCREEN_UV).rgb;
	float tone = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	vec3 base = clamp(mix(vec3(tone), scene, saturation), 0.0, 1.0);
	vec2 px = FRAGCOORD.xy;
	vec2 grid = vec2(px.x + px.y, px.y - px.x) * 0.707107 / dot_spacing;
	float distance_to_dot = length(fract(grid) - 0.5);
	float radius = 0.52 * (1.0 - tone);
	float dots = 1.0 - smoothstep(radius, radius + 1.0 / dot_spacing, distance_to_dot);
	float outline = smoothstep(edge_threshold, edge_threshold + 0.10,
			sobel(SCREEN_UV, SCREEN_PIXEL_SIZE * 1.5));
	COLOR = vec4(base * (1.0 - 0.72 * dots) * (1.0 - outline), 1.0);
}
