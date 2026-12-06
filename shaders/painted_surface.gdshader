// Superfícies pintadas em coordenadas de mundo, com detalhes filtrados à distância.
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

global uniform float silhouette_mode;

uniform int surface : hint_enum("Asfalto", "Piso", "Pintura", "Concreto") = 0;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

uniform float stain_strength = 0.10;
uniform float stain_scale = 6.0;
uniform float mottle_strength = 0.06;
uniform float mottle_scale = 1.8;
uniform vec4 spot_color : source_color = vec4(0.10, 0.11, 0.15, 1.0);
uniform float spot_amount : hint_range(0.0, 1.0) = 0.10;
uniform float spot_scale = 4.0;

uniform float grain_strength = 0.05;
uniform float grain_scale = 0.35;

uniform vec2 tile_size = vec2(1.0);
uniform vec2 tile_offset = vec2(0.0);
uniform float tile_variation = 0.05;
uniform float joint_width = 0.03;
uniform float joint_darkness = 0.3;
uniform float curb_width = 0.0;
uniform vec4 curb_color : source_color = vec4(0.20, 0.21, 0.27, 1.0);

uniform vec4 under_color : source_color = vec4(0.09, 0.10, 0.14, 1.0);
uniform float wear_amount : hint_range(0.0, 1.0) = 0.35;
uniform float wear_scale = 0.9;
// Quanto da cor de baixo aparece onde a tinta gastou (1 = some toda).
uniform float wear_depth : hint_range(0.0, 1.0) = 0.6;

uniform float streak_strength = 0.08;
uniform float streak_scale = 0.6;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 local_position;
varying vec3 object_scale;

float hash(vec2 cell) {
	// Deslocado da origem: com a célula (0, 0) o hash daria sempre 0.
	cell += vec2(127.0, 311.0);
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 weight = fract(point);
	weight = weight * weight * (3.0 - 2.0 * weight);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), weight.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), weight.x),
		weight.y);
}

vec2 surface_plane(vec3 value, vec3 normal) {
	if (normal.y >= max(normal.x, normal.z)) {
		return value.xz;
	}
	return normal.x >= normal.z ? value.zy : value.xy;
}

// Limiar que deixa `amount` da área acima dele num value noise de uma oitava
// (cauda medida: cobertura ≈ ((1 − limiar) / 0,67)²).
float single_noise_limit(float amount) {
	return 1.0 - 0.67 * sqrt(clamp(amount, 0.0, 1.0));
}

// Limiar para cobertura `amount` num campo quase normal de desvio `spread`
// (normal inversa pela aproximação logística).
float spread_limit(float amount, float spread) {
	float a = clamp(amount, 0.001, 0.999);
	return 0.5 + spread * log((1.0 - a) / a) / 1.702;
}

float detail_fade(vec2 footprint) {
	return smoothstep(0.25, 0.70, max(footprint.x, footprint.y));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local_position = VERTEX;
	object_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	SPECULAR = 0.0;
	// As derivadas são calculadas antes da escolha do plano e da superfície.
	vec3 world_footprint = fwidth(world_position);
	vec3 local_footprint = fwidth(local_position);
	if (silhouette_mode > 0.5) {
		float gray = dot(albedo.rgb, vec3(0.2126, 0.7152, 0.0722));
		EMISSION = paper_color.rgb * mix(0.82, 1.0, gray);
		ALBEDO = vec3(0.0);
	} else {
		vec3 normal = abs(normalize(world_normal));
		vec2 point = surface_plane(world_position, normal);
		vec2 footprint = surface_plane(world_footprint, normal);
		float stain = value_noise(point / max(stain_scale, 0.25));
		float mottle = value_noise(point / max(mottle_scale, 0.25) + vec2(17.0, 31.0));
		mottle = mix(mottle, 0.5, detail_fade(footprint / max(mottle_scale, 0.25)));
		float tint = (1.0 + (stain * 2.0 - 1.0) * stain_strength)
			* (1.0 + (mottle * 2.0 - 1.0) * mottle_strength);
		// `spot_amount` é a fração da área coberta pelas manchas escuras.
		float spot_limit = single_noise_limit(spot_amount);
		float spot_noise = value_noise(point / max(spot_scale, 0.25) + vec2(49.0, 12.0));
		float spot_edge = max(0.04, fwidth(spot_noise));
		float spots = spot_amount > 0.0
			? smoothstep(spot_limit - spot_edge, spot_limit + spot_edge, spot_noise) : 0.0;
		vec3 color = mix(albedo.rgb * tint, spot_color.rgb, spots);

		if (surface == 0) {
			float scale = max(grain_scale, 0.25);
			vec2 grain_point = point / scale;
			float fade = detail_fade(footprint / scale);
			float grain = mix(value_noise(grain_point), 0.5, fade);
			vec2 grain_cell = floor(grain_point);
			// Centro sorteado na célula, para os pingos não formarem fileiras.
			vec2 jitter = vec2(hash(grain_cell + vec2(11.0, 5.0)), hash(grain_cell + vec2(3.0, 17.0))) - 0.5;
			float flecks = step(0.85, hash(grain_cell + vec2(36.0, 57.0)))
				* (1.0 - smoothstep(0.15, 0.30, length(fract(grain_point) - 0.5 - jitter * 0.4)));
			// O pingo tem ~0,4 da célula: some antes do granulado.
			flecks = mix(flecks, 0.025, detail_fade(footprint * 2.5 / scale));
			color *= 1.0 + (grain * 2.0 - 1.0 + flecks) * grain_strength;
		} else if (surface == 1) {
			vec2 size = max(tile_size, vec2(0.001));
			vec2 grid = (point - tile_offset) / size;
			vec2 grid_footprint = footprint / size;
			float fade = detail_fade(grid_footprint);
			float tone = mix(hash(floor(grid)), 0.5, fade);
			color *= 1.0 + (tone * 2.0 - 1.0) * tile_variation;
			if (joint_width > 0.0) {
				vec2 distance_to_joint = (0.5 - abs(fract(grid) - 0.5)) * size;
				vec2 half_pixel = max(footprint * 0.5, vec2(0.0001));
				vec2 half_joint = vec2(joint_width * 0.5);
				vec2 joint = clamp((half_joint - distance_to_joint + half_pixel)
					/ (2.0 * half_pixel), 0.0, 1.0);
				vec2 coverage = clamp(joint_width / size, vec2(0.0), vec2(1.0));
				float joints = 1.0 - (1.0 - joint.x) * (1.0 - joint.y);
				float average = 1.0 - (1.0 - coverage.x) * (1.0 - coverage.y);
				color *= 1.0 - mix(joints, average, fade) * joint_darkness;
			}
			if (curb_width > 0.0 && world_normal.y > 0.5) {
				bool along_x = object_scale.x >= object_scale.z;
				float across = along_x ? local_position.z : local_position.x;
				float width = along_x ? object_scale.z : object_scale.x;
				float edge_distance = (0.5 - abs(across)) * width;
				float half_pixel = max((along_x ? local_footprint.z : local_footprint.x)
					* width * 0.5, 0.0001);
				float curb = 1.0 - smoothstep(curb_width - half_pixel,
					curb_width + half_pixel, edge_distance);
				float chips = smoothstep(0.61, 0.70, value_noise(point / 0.25));
				chips = mix(chips, 0.25, detail_fade(footprint / 0.25));
				color = mix(color, curb_color.rgb * (1.0 - 0.35 * chips), curb);
			}
		} else if (surface == 2 && wear_amount > 0.0) {
			float large = value_noise(point / max(wear_scale, 0.25));
			float small_scale = max(wear_scale * 0.3, 0.25);
			float small = value_noise(point / small_scale + vec2(6.0, 22.0));
			float small_fade = detail_fade(footprint / small_scale);
			small = mix(small, 0.5, small_fade);
			float field = (large + small) * 0.5;
			// O desvio do campo cai quando o ruído fino some; o limiar acompanha,
			// e a área gasta fica igual de perto e de longe.
			float limit = spread_limit(wear_amount, mix(0.155, 0.1125, small_fade));
			float edge = max(0.03, fwidth(field));
			float wear = smoothstep(limit - edge, limit + edge, field);
			// Onde a tinta gastou aparece o asfalto, com as mesmas manchas largas dele.
			color = mix(color, under_color.rgb * tint, wear * wear_depth);
		} else if (surface == 3 && normal.y < max(normal.x, normal.z)) {
			vec2 scale = max(streak_scale, 0.25) * vec2(1.0, 5.0);
			float streaks = value_noise(point / scale + vec2(24.0, 8.0));
			color *= 1.0 - streak_strength * streaks;
		}

		ALBEDO = color;
		EMISSION = color * shadow_tint.rgb;
	}
}

void light() {
	if (silhouette_mode < 0.5) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * 3.0), 2.0) / 2.0;
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
