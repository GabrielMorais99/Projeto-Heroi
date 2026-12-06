shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, ambient_light_disabled, specular_disabled;

// Pôster rasgado (tarefa 041): quad por cima de um cartaz que só desenha o rasgo.
// Mostra a camada antiga por baixo, a fibra branca do papel arrancado e, nos rasgos
// fundos, o fundo nu. Fora do rasgo, ALPHA = 0 e o cartaz novo aparece inteiro.
// Tamanho e semente vêm do MODEL_MATRIX, então um só material serve todos os cartazes.
// Luz igual à do building.gdshader (cel shading do toon.gdshader).

global uniform float silhouette_mode;

uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform vec4 fiber_color : source_color = vec4(0.93, 0.90, 0.82, 1.0);
uniform vec4 old_a : source_color = vec4(0.62, 0.24, 0.25, 1.0);
uniform vec4 old_b : source_color = vec4(0.84, 0.78, 0.60, 1.0);
uniform vec4 old_c : source_color = vec4(0.38, 0.50, 0.68, 1.0);
uniform vec4 old_ink : source_color = vec4(0.16, 0.13, 0.14, 1.0);
uniform vec4 bare_color : source_color = vec4(0.15, 0.12, 0.13, 1.0);
uniform float tear_rough = 0.035;
uniform float tear_edge = 0.018;
uniform float tear_shadow = 0.25;

varying flat vec2 poster_size;
varying flat vec2 seed;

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

// Quanto do pixel (largura `pixel`, centrado em `value`) cai na faixa [low, high].
float band(float value, float low, float high, float pixel) {
	float width = max(pixel, 1e-4);
	return clamp((min(value + 0.5 * width, high) - max(value - 0.5 * width, low)) / width, 0.0, 1.0);
}

// 0 perto, 1 quando o pixel cobre boa parte de um detalhe de tamanho `size`.
float fade(float pixel, float size) {
	return smoothstep(0.25, 0.70, pixel / size);
}

float pick(float index) {
	return hash(seed + vec2(index * 1.37, index * 2.71 + 0.5));
}

// Cobertura da região `value < 0`, com a borda filtrada pela largura do pixel.
float inside(float value, float pixel) {
	return 1.0 - smoothstep(-0.5 * pixel, 0.5 * pixel, value);
}

void vertex() {
	poster_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = floor(vec2(hash(origin.xz * 1.31 + origin.y * vec2(1.7, -0.9)),
			hash(origin.zx * 0.87 + origin.y * vec2(-2.3, 0.6) + 5.0)) * 997.0);
}

void fragment() {
	vec2 size = poster_size;
	// Ponto local em metros, com y para cima.
	vec2 p = (UV - 0.5) * size * vec2(1.0, -1.0);
	// Derivadas fora dos desvios.
	vec2 px = max(fwidth(p), vec2(1e-4));
	float pix = max(px.x, px.y);

	float kind = floor(pick(0.0) * 4.0);
	float short_side = min(size.x, size.y);
	float depth = mix(0.20, 0.55, pick(1.0)) * short_side;
	vec2 side = vec2(pick(2.0) < 0.5 ? -1.0 : 1.0, pick(3.0) < 0.5 ? -1.0 : 1.0);

	// Campo de cada tipo de rasgo, negativo dentro do rasgo (escolhido sem desvio).
	vec2 corner = 0.5 * size * side;
	vec2 corner_dir = normalize(-side * vec2(1.0, mix(0.6, 1.4, pick(4.0))));
	float t_corner = dot(p - corner, corner_dir) - depth * 1.3;
	float slant = (pick(5.0) - 0.5) * 0.6 * short_side;
	float t_bottom = p.y + 0.5 * size.y - (depth + slant * p.x / size.x);
	float angle = mix(-0.9, 0.9, pick(6.0));
	vec2 band_normal = vec2(sin(angle), cos(angle));
	vec2 band_center = (vec2(pick(7.0), pick(8.0)) - 0.5) * 0.4 * size;
	float t_band = abs(dot(p - band_center, band_normal)) - 0.5 * depth;
	float t_side = 0.5 * size.x - depth * (1.0 + 0.5 * (pick(9.0) - 0.5) * p.y / size.y) - side.x * p.x;
	float t = kind < 0.5 ? t_corner : (kind < 1.5 ? t_bottom : (kind < 2.5 ? t_band : t_side));

	// Borda irregular: duas oitavas de ruído; a fina some quando o pixel passa dela.
	float coarse = (value_noise(p / 0.08 + seed) * 2.0 - 1.0) * (1.0 - fade(pix, 0.08));
	float fine = (value_noise(p / 0.025 + seed.yx + 9.0) * 2.0 - 1.0) * (1.0 - fade(pix, 0.025));
	float tt = t + tear_rough * (0.75 * coarse + 0.25 * fine);
	float edge = tear_edge * (0.6 + 0.8 * value_noise(p / 0.05 + seed + 3.0));

	// Cartaz antigo: cor sorteada, cabeçalho escuro e linhas, deslocados do cartaz novo.
	float which = pick(10.0);
	vec3 old = which < 0.34 ? old_a.rgb : (which < 0.67 ? old_b.rgb : old_c.rgb);
	old *= 0.92 + 0.08 * value_noise(p / 0.3 + seed.yx);
	vec2 q = p + (vec2(pick(11.0), pick(12.0)) - 0.5) * 0.3 * size;
	float ink = band(q.y, 0.30 * size.y, 0.42 * size.y, px.y) * band(q.x, -0.44 * size.x, 0.44 * size.x, px.x);
	float lines = 0.0;
	for (int line = 0; line < 3; line++) {
		float y = (-0.05 - 0.1 * float(line)) * size.y;
		lines = max(lines, band(q.y, y - 0.0125 * size.y, y + 0.0125 * size.y, px.y)
				* band(q.x, -0.36 * size.x, (0.36 - 0.1 * float(line)) * size.x, px.x));
	}
	// De longe as linhas finas viram a média da área delas (1/4 de tinta).
	float line_area = band(q.y, -0.2625 * size.y, -0.0375 * size.y, px.y)
			* band(q.x, -0.36 * size.x, 0.26 * size.x, px.x);
	ink = max(ink, mix(lines, 0.25 * line_area, fade(pix, 0.025 * size.y)));
	old = mix(old, old_ink.rgb, 0.85 * ink);
	// Sombra fina do papel que ficou, nos primeiros 2 cm de dentro do rasgo.
	old *= 1.0 - tear_shadow * (1.0 - smoothstep(0.0, 0.02, -tt));

	// Fundo nu: só nos rasgos de quina e de faixa diagonal, onde o rasgo é fundo.
	float has_bare = (kind < 0.5 || (kind > 1.5 && kind < 2.5)) ? 1.0 : 0.0;
	// Na faixa diagonal (meia largura 0,5·profundidade) o miolo nu tem meia largura 0,15.
	float deep_reach = kind < 0.5 ? 0.6 * depth : 0.35 * depth;
	float t_deep = tt + deep_reach + tear_rough * (value_noise(p / 0.06 + seed.yx + 21.0) * 2.0 - 1.0) * (1.0 - fade(pix, 0.06));

	// O ruído deixa o gradiente do campo maior que 1: a borda filtra pela derivada dele.
	float tear_px = max(fwidth(tt), 1e-4);
	float deep_px = max(fwidth(t_deep), 1e-4);
	float covered = inside(tt - edge, tear_px);
	float torn = inside(tt, tear_px);
	float deep_fiber = inside(t_deep - edge, deep_px) * has_bare;
	float deep = inside(t_deep, deep_px) * has_bare;
	vec3 color = fiber_color.rgb;
	color = mix(color, old, torn);
	color = mix(color, fiber_color.rgb, deep_fiber);
	color = mix(color, bare_color.rgb, deep);

	if (silhouette_mode > 0.5) {
		// Silhueta: o cartaz volta a ser papel liso.
		discard;
	}
	ALBEDO = color;
	EMISSION = color * shadow_tint.rgb;
	SPECULAR = 0.0;
	ALPHA = covered;
}

void light() {
	if (silhouette_mode < 0.5) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * 3.0), 2.0) / 2.0;
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
