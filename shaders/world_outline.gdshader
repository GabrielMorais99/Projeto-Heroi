shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;
global uniform float silhouette_mode;
uniform vec4 line_color : source_color;
uniform vec4 silhouette_line_color : source_color;
uniform float opacity;
uniform float width_near_px;
uniform float width_far_px;
uniform float width_near_distance;
uniform float width_far_distance;
uniform float reference_height;
uniform float fade_begin;
uniform float fade_end;
uniform float depth_sensitivity;
uniform float ortho_depth_threshold;
uniform float crease_angle_deg;

const vec2 CROSS[4] = {vec2(-1.0, 0.0), vec2(1.0, 0.0), vec2(0.0, -1.0), vec2(0.0, 1.0)};

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float view_depth(vec2 uv, mat4 inv_projection) {
	float depth = textureLod(depth_tex, uv, 0.0).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
	vec4 view = inv_projection * vec4(ndc, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	// Pixel sem normal gravada daria vetor nulo e NaN no normalize().
	vec3 normal = textureLod(normal_tex, uv, 0.0).xyz * 2.0 - 1.0;
	float len = length(normal);
	return len > 0.001 ? normal / len : vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float z = view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	// Em Z reverso, o céu tem profundidade bruta zero (plano de corte distante).
	if (z >= fade_end || textureLod(depth_tex, SCREEN_UV, 0.0).r <= 0.000001) {
		discard;
	}

	float width_factor = smoothstep(width_near_distance, max(width_far_distance, width_near_distance + 0.001), z);
	float w = mix(width_near_px, width_far_px, width_factor) * VIEWPORT_SIZE.y / reference_height;
	// Arredondar os raios mantém a cruz simétrica na grade de texels.
	float depth_radius = max(1.0, floor(w + 0.5));
	float normal_radius = max(1.0, floor(w * 0.5 + 0.5));
	bool ortho = PROJECTION_MATRIX[3][3] == 1.0;
	float center_q = ortho ? z : 1.0 / z;
	float sum_q = 0.0;
	vec3 center_normal = view_normal(SCREEN_UV);
	float min_dot = 1.0;
	for (int i = 0; i < 4; i++) {
		vec2 step_uv = CROSS[i] / VIEWPORT_SIZE;
		float neighbor_z = view_depth(SCREEN_UV + step_uv * depth_radius, INV_PROJECTION_MATRIX);
		sum_q += ortho ? neighbor_z : 1.0 / neighbor_z;

		vec2 normal_uv = SCREEN_UV + step_uv * normal_radius;
		float normal_z = neighbor_z;
		if (normal_radius != depth_radius) {
			normal_z = view_depth(normal_uv, INV_PROJECTION_MATRIX);
		}
		// Vizinho bem à frente é silhueta de outro objeto: o traço de profundidade
		// já cuida dela do lado da frente; contar a quina aqui engrossaria o fundo.
		bool neighbor_in_front = ortho ? z - normal_z > ortho_depth_threshold
				: z / normal_z - 1.0 > depth_sensitivity;
		if (!neighbor_in_front && normal_z < fade_end && textureLod(depth_tex, normal_uv, 0.0).r > 0.000001) {
			min_dot = min(min_dot, dot(center_normal, view_normal(normal_uv)));
		}
	}

	// z é linear em planos na ortográfica; na perspectiva, a grandeza linear é 1/z.
	float laplacian = sum_q * 0.25 - center_q;
	float jump = ortho ? laplacian : -laplacian / center_q;
	float threshold = ortho ? ortho_depth_threshold : depth_sensitivity;
	float edge = smoothstep(threshold, 2.0 * threshold, jump);
	float c = 1.0 - cos(radians(crease_angle_deg));
	float edge_n = smoothstep(c, c + 0.15, 1.0 - min_dot);
	float fade = 1.0 - smoothstep(fade_begin, max(fade_end, fade_begin + 0.001), z);
	ALBEDO = silhouette_mode > 0.5 ? silhouette_line_color.rgb : line_color.rgb;
	// Abaixo de 1 px (telas pequenas, ao longe) o raio não encolhe mais: a
	// opacidade cai na mesma proporção para o traço continuar afinando.
	float coverage = clamp(w, 0.0, 1.0);
	ALPHA = max(edge, edge_n) * opacity * fade * coverage;
}
