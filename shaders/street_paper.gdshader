shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, skip_vertex_transform;

// Folheto (kind 0) e papel picado (kind 1) da rua (tarefa 051), em GPUParticles3D.
// O ParticleProcessMaterial só leva o papel (posição e escala); o giro em 3D sai
// daqui: eixo e velocidade sorteados por INSTANCE_ID e ângulo pela idade, que vem da
// fase em INSTANCE_CUSTOM.y (idade / lifetime). O balanço da queda também. Perto do
// chão o papel deita, e fica deitado até sumir.
// O desenho é todo do shader: o folheto é papel claro com um bloco de cor e linhas
// de "texto"; o papel picado é cor chapada de uma paleta fixa, sorteada por
// INSTANCE_ID (o color_ramp do processo não dá uma paleta fixa).

global uniform float silhouette_mode;

uniform int kind : hint_range(0, 1) = 0;
// O lifetime do GPUParticles3D: a fase vira segundos.
uniform float lifetime = 12.0;
// Giro em rad/s (mínimo e máximo, sentido sorteado).
uniform vec2 spin_speed = vec2(1.8, 5.0);
// Balanço lateral da queda, em metros, e a frequência dele.
uniform float sway = 0.3;
uniform float sway_rate = 1.4;
uniform float ground_y = 0.0;
// Sem luz (unshaded): as cores já vêm escurecidas para a noite.
uniform float night : hint_range(0.0, 1.5) = 0.62;
// O confete passa um pouco de 1 de frente: cintila com o glow.
uniform float confetti_night : hint_range(0.0, 1.5) = 1.1;
// `source_color` já chega linear: sem conversão no uso (só as paletas constantes,
// em sRGB, são convertidas). Valor que dá a mesma cor das capturas da tarefa.
uniform vec4 paper : source_color = vec4(0.69, 0.67, 0.56, 1.0);
uniform vec4 ink : source_color = vec4(0.12, 0.11, 0.18, 1.0);
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);
uniform vec4 silhouette_ink : source_color = vec4(0.42, 0.39, 0.60, 1.0);

// Paleta em sRGB: ACCENTS do gerador da cidade, branco e dourado.
const vec3 CONFETTI[8] = {
	vec3(0.95, 0.20, 0.30), vec3(0.10, 0.78, 0.92), vec3(0.99, 0.70, 0.12),
	vec3(0.62, 0.34, 0.98), vec3(0.16, 0.86, 0.52), vec3(0.98, 0.32, 0.70),
	vec3(0.97, 0.97, 0.95), vec3(1.0, 0.82, 0.30)
};
// Bloco de cor do folheto.
const vec3 BLOCKS[4] = {
	vec3(0.88, 0.18, 0.24), vec3(0.12, 0.45, 0.90), vec3(0.98, 0.72, 0.12), vec3(0.10, 0.66, 0.50)
};

varying vec2 v_uv;
varying flat float v_seed;
varying flat vec3 v_color;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

vec3 to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

// Rotação de `a` rad em volta do eixo unitário `n` (Rodrigues; colunas).
mat3 axis_angle(vec3 n, float a) {
	float c = cos(a);
	float s = sin(a);
	float t = 1.0 - c;
	return mat3(
			vec3(t * n.x * n.x + c, t * n.x * n.y + s * n.z, t * n.x * n.z - s * n.y),
			vec3(t * n.x * n.y - s * n.z, t * n.y * n.y + c, t * n.y * n.z + s * n.x),
			vec3(t * n.x * n.z + s * n.y, t * n.y * n.z - s * n.x, t * n.z * n.z + c));
}

void vertex() {
	float id = float(INSTANCE_ID);
	v_seed = hash(id * 0.731 + 0.17);
	v_uv = UV;
	v_color = kind == 1 ? CONFETTI[int(hash(id * 9.73) * 8.0) % 8] : BLOCKS[int(hash(id * 9.73) * 4.0) % 4];

	float age = INSTANCE_CUSTOM.y * lifetime;
	vec3 axis = normalize(vec3(hash(id * 1.31) - 0.5, hash(id * 2.17) - 0.5, hash(id * 3.07) - 0.5) + vec3(0.0, 0.001, 0.0));
	float speed = mix(spin_speed.x, spin_speed.y, hash(id * 4.13)) * (hash(id * 5.71) < 0.5 ? -1.0 : 1.0);
	mat3 spin = axis_angle(axis, hash(id * 6.37) * TAU + age * speed);

	float size = length(MODEL_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	// No ar (acima de meio metro) gira e balança; chegando ao chão, deita.
	float airborne = smoothstep(0.03, 0.5, center.y - ground_y);
	float phase = age * sway_rate + hash(id * 7.19) * TAU;
	center += vec3(cos(phase), 0.35 * sin(phase * 1.7), sin(phase * 0.8)) * sway * airborne;
	// Acima de toda pintura do chão (avenida, calçada, emblema do Índice: até 0,027 m).
	center.y = max(center.y, ground_y + 0.03 + 0.01 * v_seed);

	float yaw = hash(id * 8.41) * TAU;
	mat3 lie = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
	vec3 flat_vertex = lie * vec3(VERTEX.x, 0.0, -VERTEX.y);
	vec3 local = mix(flat_vertex, spin * VERTEX, airborne) * size;
	vec3 normal = normalize(mix(vec3(0.0, 1.0, 0.0), spin * NORMAL, airborne));
	VERTEX = (VIEW_MATRIX * vec4(center + local, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}

float box(vec2 p, vec2 lo, vec2 hi) {
	vec2 inside = step(lo, p) * step(p, hi);
	return inside.x * inside.y;
}

void fragment() {
	bool silhouette = silhouette_mode > 0.5;
	// De frente para a câmera o papel brilha um pouco mais: o confete cintila ao girar.
	float facing = abs(dot(NORMAL, VIEW));
	vec3 color;
	float alpha = 1.0;
	if (kind == 1) {
		vec3 c = FRONT_FACING ? v_color : v_color * 0.72;
		if (silhouette) {
			// Papel mais claro que o cenário na frente e tinta clara no verso: o
			// confete continua piscando ao girar sobre o papel do fundo.
			color = FRONT_FACING ? mix(paper_color.rgb, vec3(1.0), 0.5) * mix(0.9, 1.05, facing)
					: silhouette_ink.rgb;
		} else {
			color = to_linear(c * confetti_night) * mix(0.7, 1.45, facing);
		}
	} else {
		vec2 uv = v_uv;
		int lines_count = v_seed < 0.5 ? 3 : 4;
		float mark = 0.0;
		if (FRONT_FACING) {
			// Bloco de cor no alto, com uma estrela de quatro pontas no canto.
			float block = box(uv, vec2(0.1, 0.08), vec2(0.9, 0.34));
			vec2 star = (uv - vec2(0.24, 0.21)) / vec2(0.1, 0.07);
			float burst = step(abs(star.x) * abs(star.y) * 6.0 + length(star) * 0.45, 0.42);
			// Linhas de "texto", de comprimento sorteado.
			for (int k = 0; k < lines_count; k++) {
				float y = 0.44 + float(k) * 0.12;
				float len = mix(0.45, 0.8, hash(v_seed * 31.0 + float(k) * 3.7));
				mark = max(mark, box(uv, vec2(0.1, y), vec2(0.1 + len, y + 0.045)));
			}
			vec3 fill = silhouette ? mix(paper_color.rgb, vec3(1.0), 0.35) : paper.rgb * night;
			vec3 block_color = silhouette ? silhouette_ink.rgb : to_linear(v_color * night);
			vec3 line = silhouette ? silhouette_ink.rgb : ink.rgb;
			color = mix(fill, block_color, block * (1.0 - burst));
			color = mix(color, fill, block * burst);
			color = mix(color, line, mark);
		} else {
			color = silhouette ? mix(paper_color.rgb, vec3(1.0), 0.2) : paper.rgb * night * 0.86;
		}
		if (silhouette) {
			// Borda de tinta clara, como o contorno do público.
			vec2 edge = min(uv, 1.0 - uv) / max(fwidth(uv) * 1.6, vec2(0.0001));
			color = mix(silhouette_ink.rgb, color, step(1.0, min(edge.x, edge.y)));
		}
		// Canto dobrado.
		float fold = (1.0 - uv.x) + uv.y;
		alpha = step(0.1, fold);
		color *= mix(0.82, 1.0, step(0.16, fold));
		color *= silhouette ? 1.0 : mix(0.8, 1.08, facing);
	}
	ALBEDO = color;
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
