shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// Vapor dos bueiros (tarefa 051): uma baforada de nuvem chapada de anime, não fumaça
// realista. Billboard de partícula: o quad gira para a câmera (na ortográfica do
// modo 2D também). O blob são quatro bolhas unidas, sorteadas por INSTANCE_ID, com
// borda macia mas curta; a parte de cima é um tom mais clara. O alpha vem do
// color_ramp do ParticleProcessMaterial (COLOR.a, cai com a vida) e também corrói a
// borda, para a baforada se desfazer em vez de só ficar transparente.

global uniform float silhouette_mode;

// `source_color` já chega linear: sem conversão no uso. Valores que dão a mesma cor
// das capturas da tarefa (que convertiam duas vezes).
uniform vec4 body_color : source_color = vec4(0.52, 0.50, 0.75, 1.0);
uniform vec4 top_color : source_color = vec4(0.79, 0.77, 0.84, 1.0);
// Sem luz (unshaded): a cor já vem escurecida para a noite.
uniform float night : hint_range(0.0, 1.5) = 0.72;
uniform float opacity : hint_range(0.0, 1.0) = 0.82;
// Meia largura da borda, na escala do blob (raio ~1).
uniform float edge = 0.03;
// Quanto a borda recua até o fim da vida.
uniform float erode = 0.3;
// Deslocamento da sombra de baixo: o que sobra em cima é o tom claro.
uniform vec2 shade_offset = vec2(-0.05, 0.2);
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);
uniform vec4 silhouette_ink : source_color = vec4(0.42, 0.39, 0.60, 1.0);
// Contorno de tinta só na Silhueta, em pixels: papel sobre papel não se lê sem ele.
uniform float silhouette_line_px = 1.6;
// Some perto da câmera (de `near_fade.y` m até `near_fade.x` m): a coluna de vapor
// não enche a tela quando a câmera a atravessa.
uniform vec2 near_fade = vec2(0.6, 2.5);

varying flat float v_seed;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	v_seed = hash(float(INSTANCE_ID) * 0.917 + 0.31);
	// Billboard de partícula, sem girar o quad: o tom claro fica sempre em cima.
	mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * world * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

// Distância até a borda do blob (negativa dentro), com p em [-1, 1].
float blob(vec2 p, float s) {
	float d = length(p - vec2(0.0, -0.14)) - 0.5;
	d = min(d, length(p - vec2(-0.42 + 0.12 * (hash(s * 3.1) - 0.5), -0.26)) - (0.30 + 0.08 * hash(s * 5.3)));
	d = min(d, length(p - vec2(0.40, -0.22 + 0.12 * (hash(s * 7.7) - 0.5))) - (0.32 + 0.08 * hash(s * 9.1)));
	d = min(d, length(p - vec2(-0.10 + 0.3 * (hash(s * 11.3) - 0.5), 0.26)) - (0.36 + 0.08 * hash(s * 13.7)));
	d = min(d, length(p - vec2(0.24 + 0.2 * (hash(s * 17.9) - 0.5), 0.12)) - (0.26 + 0.06 * hash(s * 19.3)));
	return d;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float life = COLOR.a;
	float recede = (1.0 - life) * erode;
	float d = blob(p, v_seed) + recede;
	float aa = max(edge, fwidth(d));
	float shape = 1.0 - smoothstep(-aa, aa, d);
	// O blob deslocado para baixo é a parte de sombra; fora dele, o topo claro.
	float d_shade = blob(p + shade_offset, v_seed) + recede;
	float top = smoothstep(-aa, aa, d_shade);
	vec3 color;
	if (silhouette_mode > 0.5) {
		// Papel claro, mais claro que o cenário, com traço de tinta na borda.
		color = mix(paper_color.rgb, vec3(1.0), mix(0.25, 0.5, top));
		float line = 1.0 - smoothstep(-silhouette_line_px * fwidth(d) - aa, -silhouette_line_px * fwidth(d), d);
		color = mix(silhouette_ink.rgb, color, line);
	} else {
		color = mix(body_color.rgb, top_color.rgb, top) * night;
	}
	ALBEDO = color;
	ALPHA = shape * opacity * life * smoothstep(near_fade.x, near_fade.y, -VERTEX.z);
}
