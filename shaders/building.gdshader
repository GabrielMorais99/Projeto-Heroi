shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Prédio de cenário pintado (tarefas 035 e 039): cel shading do toon.gdshader e
// fachada e laje do telhado procedurais em coordenadas de mundo, sem textura. A grade de janelas é centrada
// em cada face (sem janela cortada na quina); o gerador da cidade refaz a mesma
// conta em `_window_grid` (tools/build_hero_city.gd) para pôr ar-condicionado e
// varandas no lugar certo.

global uniform float silhouette_mode;

uniform vec4 albedo : source_color = vec4(0.4, 0.45, 0.55, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

group_uniforms janelas;
uniform vec2 window_cell = vec2(2.4, 3.2);
uniform vec2 window_fill = vec2(0.62, 0.55);
uniform float base_height = 0.0;
uniform float edge_margin = 0.6;
uniform float top_margin = 0.8;
uniform vec4 glass_color : source_color = vec4(0.10, 0.14, 0.22, 1.0);
uniform vec4 lit_color : source_color = vec4(1.0, 0.86, 0.52, 1.0);
uniform vec4 lit_cool_color : source_color = vec4(0.62, 0.80, 1.0, 1.0);
uniform float lit_energy = 1.5;
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.3;
uniform float lit_cool_ratio : hint_range(0.0, 1.0) = 0.25;
uniform float curtain_ratio : hint_range(0.0, 1.0) = 0.30;
uniform float blind_ratio : hint_range(0.0, 1.0) = 0.25;
uniform vec4 curtain_a : source_color = vec4(0.36, 0.22, 0.24, 1.0);
uniform vec4 curtain_b : source_color = vec4(0.20, 0.26, 0.36, 1.0);
uniform vec4 blind_color : source_color = vec4(0.30, 0.31, 0.35, 1.0);

group_uniforms fachada;
uniform float ledge_height = 0.22;
uniform float ledge_light = 0.45;
uniform float ledge_shadow = 0.35;
uniform float panel_variation = 0.06;
uniform float grime_strength = 0.60;
uniform float grime_length = 1.6;
uniform float roof_grime = 0.40;
uniform float roof_grime_length = 6.0;
uniform float mottle_strength = 0.10;
uniform float mottle_scale = 5.0;
uniform float base_shade = 0.35;
uniform float base_shade_height = 2.5;
uniform float height_light = 0.18;

group_uniforms telhado;
uniform float roof_tile = 3.0;
uniform float roof_joint = 0.04;
uniform float roof_tile_variation = 0.05;
uniform float roof_stain_strength = 0.25;
uniform float roof_stain_scale = 6.0;
uniform float roof_puddle_amount : hint_range(0.0, 1.0) = 0.12;
uniform float roof_puddle_scale = 4.0;
uniform vec4 roof_puddle_tint : source_color = vec4(0.55, 0.60, 0.75, 1.0);
uniform float roof_edge_dirt = 0.35;
uniform float roof_edge_width = 1.2;
group_uniforms;

varying vec3 world_position;
varying vec3 world_normal;
varying flat vec3 box_center;
varying flat vec3 box_half;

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

// Quanto do pixel (largura `pixel`, centrado em `value`) cai na faixa [low, high]:
// borda filtrada e, de longe, a faixa fina vira um tom médio em vez de cintilar.
float band(float value, float low, float high, float pixel) {
	float width = max(pixel, 1e-4);
	return clamp((min(value + 0.5 * width, high) - max(value - 0.5 * width, low)) / width, 0.0, 1.0);
}

float box(vec2 point, vec2 half_size, vec2 pixel) {
	return band(point.x, -half_size.x, half_size.x, pixel.x) * band(point.y, -half_size.y, half_size.y, pixel.y);
}

// 0 perto, 1 quando o pixel cobre boa parte de um detalhe de tamanho `size`.
float fade(float pixel, float size) {
	return smoothstep(0.25, 0.70, pixel / size);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Caixa unitária escalada e girada em múltiplos de 90°: centro e meias-extensões de mundo.
	box_center = MODEL_MATRIX[3].xyz;
	box_half = 0.5 * vec3(
		abs(MODEL_MATRIX[0].x) + abs(MODEL_MATRIX[1].x) + abs(MODEL_MATRIX[2].x),
		abs(MODEL_MATRIX[0].y) + abs(MODEL_MATRIX[1].y) + abs(MODEL_MATRIX[2].y),
		abs(MODEL_MATRIX[0].z) + abs(MODEL_MATRIX[1].z) + abs(MODEL_MATRIX[2].z));
}

void fragment() {
	vec3 normal = normalize(world_normal);
	bool x_face = abs(normal.x) > 0.5;
	float along = x_face ? world_position.z : world_position.x;
	float face_center = x_face ? box_center.z : box_center.x;
	float face_half = x_face ? box_half.z : box_half.x;
	float bottom = box_center.y - box_half.y;
	float top = box_center.y + box_half.y;

	// Grade centrada na face (mesma conta de `_window_grid` no gerador; a folga de
	// 0,001 evita discordar dele numa divisão exata).
	float columns = max(0.0, floor((2.0 * face_half - 2.0 * edge_margin) / window_cell.x + 0.001));
	float rows = max(0.0, floor((top - top_margin - base_height) / window_cell.y + 0.001));
	float start = face_center - 0.5 * columns * window_cell.x;
	vec2 meters = vec2(along - start, world_position.y - base_height);
	vec2 grid = meters / window_cell;
	// Derivadas fora dos desvios condicionais (dentro deles ficam indefinidas).
	vec2 pixel = max(fwidth(meters), vec2(1e-4));
	float cell_pixel = max(pixel.x / window_cell.x, pixel.y / window_cell.y);
	// De longe a grade vira média (sem moiré).
	float far_blend = clamp((cell_pixel - 0.25) * 2.5, 0.0, 1.0);
	vec2 seed = floor(vec2(hash(box_center.xz * 0.37 + vec2(3.1, 7.7)),
			hash(box_center.zx * 0.53 + vec2(11.3, 5.9))) * 997.0);
	vec2 face_key = round(normal.xz);
	vec2 roof_point = world_position.xz;
	vec2 roof_pixel = max(fwidth(roof_point), vec2(1e-4));

	vec3 color = albedo.rgb;
	vec3 glow = vec3(0.0);
	float glow_mask = 0.0;
	float glass_mask = 0.0;

	if (abs(normal.y) < 0.5) {
		vec2 cell = floor(grid);
		vec2 local = (fract(grid) - 0.5) * window_cell;
		float in_columns = step(0.0, cell.x) * step(cell.x, columns - 1.0);
		float in_grid = in_columns * step(0.0, cell.y) * step(cell.y, rows - 1.0);
		float above_base = band(world_position.y, base_height, top, pixel.y);
		vec2 plane = vec2(along, world_position.y);

		// Manchado largo, luz de altura e escurecimento pintado da base.
		float tone = 1.0 + mottle_strength * (value_noise(plane / mottle_scale + seed) * 2.0 - 1.0);
		tone *= 1.0 + height_light * clamp((world_position.y - bottom) / max(top - bottom, 0.01), 0.0, 1.0);
		tone *= 1.0 - base_shade * (1.0 - smoothstep(0.0, max(base_shade_height, 1e-3), world_position.y - bottom));

		// Painéis: tom por par de colunas e junta fina entre os pares.
		float seam = 0.0;
		if (columns > 0.0) {
			float pair = floor(clamp(grid.x, 0.0, columns - 0.001) * 0.5);
			tone *= 1.0 + above_base * panel_variation * (hash(vec2(pair, 0.0) + seed + face_key * 5.0) * 2.0 - 1.0);
			float seam_at = round(grid.x * 0.5) * 2.0;
			float inner = step(0.5, seam_at) * step(seam_at, columns - 0.5);
			seam = band((grid.x - seam_at) * window_cell.x, -0.02, 0.02, pixel.x) * inner * above_base;
		}

		// Friso de andar (cornija): aresta mais clara em cima, faixa clara e sombra pintada embaixo.
		// A linha mais próxima (e não a de cima): o salto de `below` fica no meio da célula,
		// longe das faixas, e a aresta é filtrada dos dois lados.
		float line = clamp(floor(grid.y + 0.5), 0.0, rows);
		float below = base_height + line * window_cell.y - world_position.y;
		float ledge_edge = band(below, 0.0, 0.05, pixel.y);
		float ledge_body = band(below, 0.05, ledge_height, pixel.y);
		float ledge_drop = band(below, ledge_height, ledge_height + 0.35, pixel.y)
				* (1.0 - clamp((below - ledge_height) / 0.35, 0.0, 1.0));
		// De longe, cada termo vira a sua média por andar.
		float ledge_fade = fade(pixel.y, 0.5 * window_cell.y);
		ledge_edge = mix(ledge_edge, 0.05 / window_cell.y, ledge_fade);
		ledge_body = mix(ledge_body, max(ledge_height - 0.05, 0.0) / window_cell.y, ledge_fade);
		ledge_drop = mix(ledge_drop, 0.175 / window_cell.y, ledge_fade);
		float ledges = step(world_position.y, top - 0.05);

		// Janela, moldura e peitoril.
		vec2 half_window = window_fill * window_cell * 0.5;
		vec2 half_glass = max(half_window - 0.06, vec2(0.02));
		float window_area = box(local, half_window, pixel) * in_grid;
		float glass = box(local, half_glass, pixel) * in_grid;
		float frame = max(window_area - glass, 0.0);
		float sill = band(local.x, -half_window.x - 0.08, half_window.x + 0.08, pixel.x)
				* band(local.y, -half_window.y - 0.07, -half_window.y, pixel.y) * in_grid;

		// Escorrido sob o peitoril da janela de cima, na mesma coluna.
		float sill_offset = 0.5 * (1.0 - window_fill.y);
		float source_row = ceil(grid.y - sill_offset);
		float drop = (source_row - (grid.y - sill_offset)) * window_cell.y;
		float has_source = in_columns * step(0.0, source_row) * step(source_row, rows - 1.0);
		vec2 source = vec2(cell.x, source_row);
		float source_hash = hash(source * 1.91 + seed + face_key * 11.0);
		float streak_length = max(grime_length, 1e-3) * mix(0.35, 1.0, source_hash);
		float streak_half = half_window.x * mix(0.45, 0.80, hash(source.yx * 2.3 + seed));
		// Borda ondulada: a largura muda ao descer.
		streak_half *= mix(0.7, 1.15, value_noise(vec2(source.x * 5.3 + source.y * 1.7, drop / 0.45)));
		float streak_x = local.x - (hash(source * 3.7 + seed) - 0.5) * half_window.x * 0.4;
		float wobble = value_noise(vec2(streak_x / 0.16 + source.x * 17.0, drop / 0.7 + source.y * 5.0));
		wobble = mix(wobble, 0.5, fade(pixel.x, 0.16));
		float grime = has_source * band(streak_x, -streak_half, streak_half, max(pixel.x, 0.12))
				* pow(clamp(1.0 - drop / streak_length, 0.0, 1.0), 1.5)
				* mix(0.45, 1.0, wobble) * mix(0.5, 1.0, source_hash);
		// Médias medidas por Monte Carlo nas fórmulas acima (perto = longe).
		grime = mix(grime, 0.03 * in_grid, far_blend);

		// Escorrido que desce da cobertura.
		float roof_length = max(roof_grime_length, 1e-3) * mix(0.3, 1.0, value_noise(vec2(along / 2.5, seed.x)));
		float roof_noise = smoothstep(0.45, 0.70, value_noise(vec2(along / 0.5 + seed.y, world_position.y / 8.0)));
		roof_noise = mix(roof_noise, 0.37, fade(pixel.x, 0.5));
		float roof_streak = roof_noise * (1.0 - smoothstep(0.0, roof_length, top - world_position.y));

		vec3 wall = albedo.rgb * tone;
		wall *= (1.0 + ledge_light * (ledge_edge + 0.45 * ledge_body) * ledges)
				* (1.0 - ledge_shadow * ledge_drop * ledges);
		wall *= 1.0 - 0.18 * seam;
		wall *= 1.0 - grime_strength * grime;
		wall *= 1.0 - roof_grime * roof_streak;

		// Conteúdo do vidro, sorteado por janela.
		vec2 window_id = cell + face_key * 7.0 + seed;
		float lit = step(1.0 - lit_ratio, hash(window_id));
		float kind = hash(cell * 1.37 + face_key * 3.0 + seed + 19.0);
		float pick_a = hash(cell * 2.11 + face_key * 13.0 + seed + 41.0);
		float pick_b = hash(cell * 0.73 + face_key * 17.0 + seed + 87.0);
		float pick_c = hash(cell * 1.63 + face_key * 19.0 + seed + 131.0);
		vec2 pane = local / half_glass;
		float pane_pixel = max(pixel.x / half_glass.x, pixel.y / half_glass.y);
		vec3 light = (pick_b < lit_cool_ratio ? lit_cool_color.rgb : lit_color.rgb) * lit_energy;
		vec3 pane_color = glass_color.rgb;
		vec3 pane_glow = light;
		if (kind < curtain_ratio) {
			// Cortina: dois panos laterais, com pregas que somem de longe.
			float cover = mix(0.5, 0.8, pick_a);
			float cloth = band(abs(pane.x), 1.0 - cover, 1.2, pane_pixel);
			float folds = 1.0 + 0.12 * sin(pane.x * 18.0) * (1.0 - fade(pixel.x, 0.12));
			vec3 cloth_color = mix(curtain_a.rgb, curtain_b.rgb, pick_c) * folds;
			pane_color = mix(pane_color, cloth_color, cloth);
			pane_glow = mix(light, light * (0.25 + cloth_color), cloth * 0.7);
		} else if (kind < curtain_ratio + blind_ratio) {
			// Persiana: lâminas descendo do alto até uma altura sorteada.
			float covered = band(1.0 - pane.y, 0.0, mix(0.3, 1.9, pick_a), pane_pixel);
			// Fase deslocada: as bordas da lâmina ficam longe da volta do fract.
			float slat = band(fract(local.y / 0.12 + 0.11), 0.11, 0.89, pixel.y / 0.12);
			slat = mix(slat, 0.78, fade(pixel.y, 0.12));
			pane_color = mix(pane_color, blind_color.rgb * mix(0.55, 1.0, slat), covered);
			pane_glow = mix(light, light * 0.55 * mix(0.2, 1.0, slat), covered);
		} else if (pick_a < 0.5) {
			// Vidro com reflexo diagonal de anime.
			float diagonal = pane.x * 0.55 + pane.y;
			float shine = band(diagonal, 0.15, 0.42, pane_pixel * 1.5) + 0.6 * band(diagonal, 0.56, 0.64, pane_pixel * 1.5);
			pane_color = mix(pane_color, pane_color * 2.4 + vec3(0.03, 0.04, 0.06), 0.6 * shine * (1.0 - lit));
		}

		vec3 near = wall;
		near = mix(near, albedo.rgb * tone * 1.35, sill);
		near = mix(near, albedo.rgb * 0.45, frame);
		near = mix(near, pane_color, glass);
		float near_lit = glass * lit;

		// Médias de longe iguais às de perto: a janela inclui a moldura; o vidro mistura
		// cortina (≈65% da largura) e persiana (≈55% da altura); a luz perde o que o pano
		// e as lâminas seguram.
		float coverage = window_fill.x * window_fill.y;
		float glass_share = (half_glass.x * half_glass.y) / (half_window.x * half_window.y);
		vec3 glass_mean = glass_color.rgb * (1.0 - 0.65 * curtain_ratio - 0.55 * blind_ratio)
				+ 0.5 * (curtain_a.rgb + curtain_b.rgb) * 0.65 * curtain_ratio
				+ blind_color.rgb * 0.9 * 0.55 * blind_ratio;
		vec3 far_pane = mix(albedo.rgb * 0.45, glass_mean, glass_share);
		vec3 far = mix(wall, far_pane, coverage * in_grid);
		float far_lit = coverage * glass_share * lit_ratio * in_grid;
		vec3 far_light = mix(lit_color.rgb, lit_cool_color.rgb, lit_cool_ratio) * lit_energy
				* (1.0 - 0.21 * curtain_ratio - 0.30 * blind_ratio);

		color = mix(near, far, far_blend);
		glow_mask = mix(near_lit, far_lit, far_blend);
		glow = mix(pane_glow * near_lit, far_light * far_lit, far_blend);
		glass_mask = mix(glass, coverage * glass_share * in_grid, far_blend);
	} else if (normal.y > 0.5) {
		// Laje do telhado: placas com junta, manchas largas, poças e borda suja junto à mureta.
		// Grade centrada na laje: as placas cortadas junto à mureta ficam iguais nos dois lados.
		float roof_px = max(roof_pixel.x, roof_pixel.y);
		float tile_size = max(roof_tile, 0.1);
		vec2 tile = (roof_point - box_center.xz) / tile_size;
		float tile_fade = fade(roof_px, tile_size);
		vec2 to_joint = (fract(tile + 0.5) - 0.5) * tile_size;
		float joint_x = band(to_joint.x, -0.5 * roof_joint, 0.5 * roof_joint, roof_pixel.x);
		float joint_z = band(to_joint.y, -0.5 * roof_joint, 0.5 * roof_joint, roof_pixel.y);
		float joint = 1.0 - (1.0 - joint_x) * (1.0 - joint_z);
		float roof_tone = 1.0 + roof_tile_variation * (1.0 - tile_fade) * (hash(floor(tile) + seed) * 2.0 - 1.0);
		float stain_scale = max(roof_stain_scale, 0.1);
		float stain = mix(value_noise(roof_point / stain_scale + seed), 0.5, fade(roof_px, stain_scale));
		roof_tone *= 1.0 + roof_stain_strength * (stain * 2.0 - 1.0);
		// Poças: `roof_puddle_amount` da área (cauda do value noise, como no chão pintado).
		float puddle_scale = max(roof_puddle_scale, 0.1);
		float puddle_noise = value_noise(roof_point / puddle_scale + seed.yx + 17.0);
		float puddle_limit = 1.0 - 0.67 * sqrt(clamp(roof_puddle_amount, 0.0, 1.0));
		float puddle_edge = max(0.04, 1.5 * roof_px / puddle_scale);
		float puddle = smoothstep(puddle_limit - puddle_edge, puddle_limit + puddle_edge, puddle_noise);
		// Ao longe a rampa larga infla a cauda do ruído: a poça vira a sua fração média.
		puddle = mix(puddle, roof_puddle_amount, fade(roof_px, 0.25 * puddle_scale));
		vec2 to_side = box_half.xz - abs(world_position.xz - box_center.xz);
		float edge_dirt = 1.0 - smoothstep(0.0, max(roof_edge_width, 1e-3), min(to_side.x, to_side.y));
		vec3 roof = albedo.rgb * roof_tone;
		roof = mix(roof, roof * roof_puddle_tint.rgb * 0.8, puddle);
		roof *= 1.0 - roof_edge_dirt * edge_dirt;
		roof *= 1.0 - 0.3 * joint;
		color = roof;
	}

	SPECULAR = 0.0;
	if (silhouette_mode > 0.5) {
		// Papel limpo: só a cor base e o vidro, sem sujeira nem cortina.
		float gray = dot(mix(albedo.rgb, glass_color.rgb, glass_mask), vec3(0.2126, 0.7152, 0.0722));
		EMISSION = paper_color.rgb * mix(0.82, 1.0, gray);
		ALBEDO = vec3(0.0);
	} else {
		ALBEDO = color * (1.0 - glow_mask);
		EMISSION = color * shadow_tint.rgb * (1.0 - glow_mask) + glow;
	}
}

void light() {
	if (silhouette_mode < 0.5) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * 3.0), 2.0) / 2.0;
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
