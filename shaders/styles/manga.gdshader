shader_type canvas_item;
render_mode unshaded;

// O ganho acompanha a luminância média da cena para separar tinta, retícula, hachura e papel.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float shadow_limit : hint_range(0.0, 1.0) = 0.12;
uniform float dots_limit : hint_range(0.0, 1.0) = 0.30;
uniform float paper_limit : hint_range(0.0, 1.0) = 0.55;
uniform float hatch_spacing : hint_range(3.0, 24.0) = 8.0;
uniform float dot_spacing : hint_range(3.0, 24.0) = 6.0;
uniform float dot_size : hint_range(0.1, 0.5) = 0.36;
uniform float edge_width : hint_range(1.0, 5.0) = 2.0;
uniform float edge_threshold : hint_range(0.01, 1.0) = 0.19;
uniform float adapt_key : hint_range(0.05, 1.0) = 0.45;
uniform float adapt_min_gain : hint_range(0.1, 4.0) = 0.8;
uniform float adapt_max_gain : hint_range(1.0, 8.0) = 6.0;
uniform float adapt_lod : hint_range(0.0, 10.0) = 8.0;

const float REFERENCE_HEIGHT = 1080.0;
const float MIN_SCREEN_SCALE = 0.75;
const vec3 LUMINANCE_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);

float luminance(vec2 uv, float lod) {
	return dot(textureLod(screen_texture, uv, lod).rgb, LUMINANCE_WEIGHTS);
}

float scene_average() {
	// Na média geométrica, pontos muito claros pesam menos.
	float total = 0.0;
	for (int y = 0; y < 3; y++) {
		for (int x = 0; x < 3; x++) {
			vec2 uv = vec2(0.2, 0.2) + 0.3 * vec2(float(x), float(y));
			total += log(max(luminance(uv, adapt_lod), 0.001));
		}
	}
	return exp(total / 9.0);
}

float sobel(vec2 uv, vec2 step_uv) {
	float tl = luminance(uv + vec2(-step_uv.x, -step_uv.y), 0.0);
	float tc = luminance(uv + vec2(0.0, -step_uv.y), 0.0);
	float tr = luminance(uv + vec2(step_uv.x, -step_uv.y), 0.0);
	float ml = luminance(uv + vec2(-step_uv.x, 0.0), 0.0);
	float mr = luminance(uv + vec2(step_uv.x, 0.0), 0.0);
	float bl = luminance(uv + vec2(-step_uv.x, step_uv.y), 0.0);
	float bc = luminance(uv + vec2(0.0, step_uv.y), 0.0);
	float br = luminance(uv + vec2(step_uv.x, step_uv.y), 0.0);
	vec2 gradient = vec2(tr + 2.0 * mr + br - tl - 2.0 * ml - bl,
			bl + 2.0 * bc + br - tl - 2.0 * tc - tr);
	return length(gradient);
}

void fragment() {
	float screen_scale = max((1.0 / SCREEN_PIXEL_SIZE.y) / REFERENCE_HEIGHT, MIN_SCREEN_SCALE);
	float gain = clamp(adapt_key / max(scene_average(), 0.001), adapt_min_gain, adapt_max_gain);
	float tone = luminance(SCREEN_UV, 0.0) * gain;
	float phase = (FRAGCOORD.x + FRAGCOORD.y) / (hatch_spacing * screen_scale);
	float hatch = smoothstep(0.08, 0.23, abs(fract(phase) - 0.5));
	mat2 rotation = mat2(vec2(0.70710678, 0.70710678), vec2(-0.70710678, 0.70710678));
	vec2 cell = rotation * FRAGCOORD.xy / (dot_spacing * screen_scale);
	float dots = smoothstep(dot_size - 0.06, dot_size + 0.06, length(fract(cell) - 0.5));
	float paper = mix(dots, hatch, step(dots_limit, tone));
	paper = mix(paper, 1.0, step(paper_limit, tone)) * step(shadow_limit, tone);
	float edge = sobel(SCREEN_UV, SCREEN_PIXEL_SIZE * (edge_width * screen_scale)) * gain;
	paper *= 1.0 - smoothstep(edge_threshold, edge_threshold + 0.08, edge);
	COLOR = vec4(vec3(paper), 1.0);
}
