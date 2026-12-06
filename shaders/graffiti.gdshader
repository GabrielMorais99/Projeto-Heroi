shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, ambient_light_disabled, specular_disabled;

// Grafite próprio (tarefa 041): quad na parede com letras inventadas. É um
// "alfabeto" de traços, sem letra legível. A peça tem letras de bolha com halo
// claro, contorno, sombra 3D, brilho e escorrido; a tag é um traço fino com
// sublinhado. Tamanho e semente vêm do MODEL_MATRIX: as cores ficam no material,
// e a forma muda em cada quad. Luz igual à do building.gdshader.

global uniform float silhouette_mode;

uniform int kind : hint_range(0, 1) = 0;
uniform vec4 fill_a : source_color = vec4(1.0, 0.36, 0.62, 1.0);
uniform vec4 fill_b : source_color = vec4(1.0, 0.62, 0.20, 1.0);
uniform vec4 outline_color : source_color = vec4(0.07, 0.06, 0.10, 1.0);
uniform vec4 halo_color : source_color = vec4(0.95, 0.95, 0.90, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform float outline_width = 0.05;
uniform float halo_width = 0.05;
uniform vec2 shadow_offset = vec2(0.07, -0.07);
uniform float drip_chance : hint_range(0.0, 1.0) = 0.6;
uniform float drip_length = 0.45;
uniform float wear : hint_range(0.0, 1.0) = 0.25;

varying flat vec2 piece_size;
varying flat vec2 seed;

// Traços de cada letra em coordenadas da célula (x de −0,5 a 0,5, y de 0 a 1):
// (ax, ay, bx, by), três por letra. Um x maior que 5 marca traço vazio. A letra
// 2 é um anel, desenhado à parte.
const vec4 STROKES[33] = {
	vec4(0.0, 0.0, 0.0, 1.0), vec4(9.0), vec4(9.0),                                            // I
	vec4(-0.4, 0.0, -0.4, 1.0), vec4(-0.4, 0.0, 0.5, 0.0), vec4(9.0),                         // L
	vec4(9.0), vec4(9.0), vec4(9.0),                                                          // O
	vec4(-0.5, 0.0, 0.0, 1.0), vec4(0.0, 1.0, 0.5, 0.0), vec4(-0.25, 0.4, 0.25, 0.4),         // A
	vec4(-0.5, 1.0, 0.5, 1.0), vec4(0.5, 1.0, -0.5, 0.0), vec4(-0.5, 0.0, 0.5, 0.0),          // Z
	vec4(-0.4, 0.0, -0.4, 1.0), vec4(-0.4, 1.0, 0.5, 1.0), vec4(-0.4, 0.5, 0.35, 0.5),        // E
	vec4(-0.5, 1.0, 0.5, 1.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(9.0),                           // T
	vec4(-0.5, 0.0, -0.5, 1.0), vec4(-0.5, 1.0, 0.5, 0.0), vec4(0.5, 0.0, 0.5, 1.0),          // N
	vec4(-0.5, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 0.5, 1.0), vec4(9.0),                           // V
	vec4(-0.5, 0.0, -0.5, 1.0), vec4(0.5, 0.0, 0.5, 1.0), vec4(-0.5, 0.5, 0.5, 0.5),          // H
	vec4(-0.4, 0.0, -0.4, 1.0), vec4(-0.4, 0.45, 0.5, 1.0), vec4(-0.15, 0.6, 0.5, 0.0)        // K
};
// Onde o pé de cada letra toca a base (x da célula): ponto de partida do escorrido.
const float FOOT[11] = { 0.0, 0.2, 0.0, -0.5, 0.0, -0.4, 0.0, 0.5, 0.0, -0.5, 0.5 };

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

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h);
}

// Distância ao esqueleto da letra `pattern`; `q` em metros, com a base em y = 0.
// A célula é encolhida pelo raio do traço, para a bolha caber nela.
float glyph(int pattern, vec2 q, vec2 cell, float radius) {
	vec2 span = max(cell - 2.0 * radius, vec2(1e-3));
	if (pattern == 2) {
		// Anel elíptico: distância aproximada à elipse (k0·(k0 − 1)/k1), com traço de
		// espessura igual em toda a volta mesmo numa célula estreita.
		vec2 half_span = 0.5 * span;
		vec2 local = q - vec2(0.0, 0.5 * cell.y);
		float k0 = length(local / half_span);
		float k1 = length(local / (half_span * half_span));
		return k1 > 1e-4 ? abs(k0 * (k0 - 1.0) / k1) : min(half_span.x, half_span.y);
	}
	float best = 1e3;
	for (int index = 0; index < 3; index++) {
		vec4 stroke = STROKES[pattern * 3 + index];
		if (stroke.x > 5.0) {
			continue;
		}
		vec2 a = vec2(stroke.x * span.x, radius + stroke.y * span.y);
		vec2 b = vec2(stroke.z * span.x, radius + stroke.w * span.y);
		best = min(best, segment(q, a, b));
	}
	return best;
}

// Cobertura da região `value < 0`, com a borda filtrada pela largura do pixel.
float inside(float value, float pixel) {
	return 1.0 - smoothstep(-0.5 * pixel, 0.5 * pixel, value);
}

void vertex() {
	piece_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = floor(vec2(hash(origin.xz * 1.13 + origin.y * vec2(0.9, -1.7)),
			hash(origin.zx * 0.71 + origin.y * vec2(-1.1, 2.3) + 13.0)) * 997.0);
}

void fragment() {
	vec2 size = piece_size;
	// Ponto local em metros, com y para cima.
	vec2 p = (UV - 0.5) * size * vec2(1.0, -1.0);
	// Derivadas fora dos desvios. A SDF está em metros, com gradiente ~1.
	float pix = max(max(fwidth(p).x, fwidth(p).y), 1e-4);

	bool piece = kind == 0;
	float frame = piece ? outline_width + halo_width + max(abs(shadow_offset.x), abs(shadow_offset.y)) : 0.06;
	float height = (piece ? 0.62 : 0.45) * size.y;
	float radius = piece ? 0.16 * height : 0.035;
	// Folga para o pulo (±8%) e a escala (até 1,1) das letras não passarem do topo.
	float top = 0.5 * size.y - frame - 0.14 * height;
	float base = top - height;
	// A tag guarda 0,1 m para a ponta do sublinhado.
	float room = max(size.x - 2.0 * frame - (piece ? 0.0 : 0.1), 0.2);
	int count = int(clamp(floor(room / (height * 0.6)), 2.0, 6.0));
	float advance_ratio = piece ? 0.85 : 0.95;
	float width = min(room / (1.0 + advance_ratio * float(count - 1)), height * 0.8);
	float advance = width * advance_ratio;
	float total = width + advance * float(count - 1);
	// A tag é inclinada (itálico); a peça só gira cada letra.
	float shear = piece ? 0.0 : 0.3;

	float d = 1e3;
	float d_shadow = 1e3;
	// Traços finos (filete, gota e tag) guardam a distância ao esqueleto: a cobertura
	// é a área do traço no pixel (band), que não engrossa ao longe.
	float thread = piece ? 0.011 : 0.008;
	float drip = 1e3;
	float bulb = 1e3;
	float skeleton = 1e3;
	for (int index = 0; index < 6; index++) {
		if (index >= count) {
			break;
		}
		float key = float(index) * 7.0 + 20.0;
		int pattern = int(floor(pick(key) * 10.999));
		float tilt = (pick(key + 1.0) - 0.5) * 0.24;
		float bounce = (pick(key + 2.0) - 0.5) * 0.16 * height;
		float scale = mix(0.9, 1.1, pick(key + 3.0));
		vec2 center = vec2(-0.5 * total + 0.5 * width + advance * float(index), base + 0.5 * height + bounce);
		mat2 turn = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt)));
		mat2 back_turn = mat2(vec2(cos(tilt), -sin(tilt)), vec2(sin(tilt), cos(tilt)));
		vec2 cell = vec2(width, height);
		vec2 q = back_turn * (p - center) / scale + vec2(0.0, 0.5 * height);
		q.x -= shear * (q.y - 0.5 * height);
		float letter_skeleton = glyph(pattern, q, cell, radius) * scale;
		skeleton = min(skeleton, letter_skeleton);
		d = min(d, letter_skeleton - radius * scale);
		if (piece) {
			vec2 qs = back_turn * (p - shadow_offset - center) / scale + vec2(0.0, 0.5 * height);
			d_shadow = min(d_shadow, (glyph(pattern, qs, cell, radius) - radius) * scale);
		}
		// Escorrido: filete do pé da letra para baixo, com uma gota na ponta.
		if (pick(key + 4.0) < drip_chance * (piece ? 1.0 : 0.5)) {
			vec2 foot = vec2(FOOT[pattern] * max(width - 2.0 * radius, 1e-3), radius);
			foot.x += shear * (foot.y - 0.5 * height);
			vec2 start = center + turn * ((foot - vec2(0.0, 0.5 * height)) * scale);
			float floor_y = -0.5 * size.y + 0.05;
			float length_drip = min(mix(0.1, drip_length, pick(key + 5.0)), max(start.y - floor_y, 0.0));
			vec2 end = start - vec2(0.0, length_drip);
			drip = min(drip, segment(p, start + vec2(0.0, radius * 0.5), end));
			bulb = min(bulb, length(p - end + vec2(0.0, 0.006)));
		}
	}
	if (!piece) {
		// Sublinhado em arco, saindo da última letra.
		vec2 a = vec2(-0.5 * total - 0.02, base - 0.06);
		vec2 b = vec2(0.05 * total, base - 0.11);
		vec2 c = vec2(0.5 * total + 0.04, base + 0.35 * height);
		skeleton = min(skeleton, min(segment(p, a, b), segment(p, b, c)));
	}

	vec3 fill = mix(fill_b.rgb, fill_a.rgb, clamp((p.y - base) / height, 0.0, 1.0));
	vec3 color;
	float alpha;
	if (piece) {
		float halo_edge = outline_width + halo_width;
		// Névoa do spray em volta do halo, e respingos finos que somem ao longe.
		float mist = 0.22 * (1.0 - smoothstep(halo_edge, halo_edge + 0.09, d));
		float speck = step(0.982, hash(floor(p / 0.012) + seed)) * (1.0 - smoothstep(halo_edge, halo_edge + 0.14, d))
				* (1.0 - fade(pix, 0.012));
		color = halo_color.rgb;
		alpha = max(max(mist, speck), inside(d - halo_edge, pix));
		float shadow_cover = inside(d_shadow - outline_width, pix);
		color = mix(color, outline_color.rgb, shadow_cover);
		alpha = max(alpha, shadow_cover);
		float outline_cover = inside(d - outline_width, pix);
		color = mix(color, outline_color.rgb, outline_cover);
		alpha = max(alpha, outline_cover);
		float fill_cover = inside(d, pix);
		color = mix(color, fill, fill_cover);
		// Brilho: filete claro na borda de cima e da esquerda de cada traço. A SDF da
		// sombra é a letra lida no vizinho de cima e da esquerda: se ele está fora, a
		// borda está perto.
		float shine = inside(d + 0.3 * radius, pix) * smoothstep(0.0, 0.02, d_shadow);
		color = mix(color, mix(fill, vec3(1.0), 0.7), shine * (1.0 - fade(pix, 0.03)));
	} else {
		color = fill_a.rgb;
		alpha = band(skeleton, -radius, radius, pix);
	}
	float drip_cover = max(band(drip, -thread, thread, pix), band(bulb, -1.6 * thread, 1.6 * thread, pix));
	color = mix(color, piece ? fill_b.rgb : fill_a.rgb, drip_cover);
	alpha = max(alpha, drip_cover);

	// Desgaste: a tinta falha em manchas largas.
	float worn = smoothstep(0.55, 0.85, value_noise(p / 0.35 + seed.yx + 4.0));
	alpha *= 1.0 - wear * worn;

	if (silhouette_mode > 0.5) {
		// Silhueta: a parede volta a ser papel liso.
		discard;
	}
	ALBEDO = color;
	EMISSION = color * shadow_tint.rgb;
	SPECULAR = 0.0;
	ALPHA = alpha;
}

void light() {
	if (silhouette_mode < 0.5) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * 3.0), 2.0) / 2.0;
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
