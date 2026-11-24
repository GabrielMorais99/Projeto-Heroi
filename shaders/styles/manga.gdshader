shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float shadow_limit : hint_range(0.0, 1.0) = 0.25;
uniform float paper_limit : hint_range(0.0, 1.0) = 0.60;
uniform float hatch_spacing : hint_range(3.0, 24.0) = 8.0;
uniform float edge_width : hint_range(1.0, 5.0) = 2.0;
uniform float edge_threshold : hint_range(0.01, 1.0) = 0.19;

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
	float tone = luminance(SCREEN_UV);
	float phase = (FRAGCOORD.x + FRAGCOORD.y) / hatch_spacing;
	float hatch = smoothstep(0.08, 0.23, abs(fract(phase) - 0.5));
	float paper = step(shadow_limit, tone) * mix(hatch, 1.0, step(paper_limit, tone));
	float edge = sobel(SCREEN_UV, SCREEN_PIXEL_SIZE * edge_width);
	paper *= 1.0 - smoothstep(edge_threshold, edge_threshold + 0.08, edge);
	COLOR = vec4(vec3(paper), 1.0);
}
