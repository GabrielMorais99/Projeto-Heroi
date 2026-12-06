shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Prédio de cenário: cel shading do toon.gdshader + grade de janelas procedural
// em coordenadas de mundo (não depende do UV nem da escala da caixa).

global uniform float silhouette_mode;

uniform vec4 albedo : source_color = vec4(0.4, 0.45, 0.55, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform vec4 glass_color : source_color = vec4(0.10, 0.14, 0.22, 1.0);
uniform vec4 lit_color : source_color = vec4(1.0, 0.86, 0.52, 1.0);
uniform float lit_energy = 1.5;
uniform vec2 window_cell = vec2(2.4, 3.2);
uniform vec2 window_fill = vec2(0.62, 0.55);
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.3;
uniform float base_height = 0.0;
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 normal = normalize(world_normal);
	vec3 color = albedo.rgb;
	float lit = 0.0;
	// Derivadas fora do desvio condicional (dentro dele ficam indefinidas).
	float along = abs(normal.x) > 0.5 ? world_position.z : world_position.x;
	vec2 grid = vec2(along, world_position.y - base_height) / window_cell;
	float grid_width = max(fwidth(grid.x), fwidth(grid.y));
	if (abs(normal.y) < 0.5 && world_position.y > base_height) {
		vec2 cell = floor(grid);
		vec2 local = abs(fract(grid) - 0.5) * 2.0;
		float window = step(local.x, window_fill.x) * step(local.y, window_fill.y);
		lit = window * step(1.0 - lit_ratio, hash(cell + round(normal.xz) * 7.0));
		// De longe a grade vira média (sem moiré).
		float blur = clamp((grid_width - 0.25) * 2.5, 0.0, 1.0);
		float coverage = window_fill.x * window_fill.y;
		window = mix(window, coverage, blur);
		lit = mix(lit, coverage * lit_ratio, blur);
		color = mix(color, glass_color.rgb, window);
	}
	ALBEDO = color;
	SPECULAR = 0.0;
	if (silhouette_mode > 0.5) {
		float gray = dot(color, vec3(0.2126, 0.7152, 0.0722));
		EMISSION = paper_color.rgb * mix(0.82, 1.0, gray);
		ALBEDO = vec3(0.0);
	} else {
		EMISSION = mix(color * shadow_tint.rgb, lit_color.rgb * lit_energy, lit);
		ALBEDO = mix(color, vec3(0.0), lit);
	}
}

void light() {
	if (silhouette_mode < 0.5) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * 3.0), 2.0) / 2.0;
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
