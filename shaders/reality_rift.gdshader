shader_type canvas_item;

// Ruptura do estalo: efeito de tela que parte dos dedos do herói. Cada poder tem uma forma
// (`mode`), todas na paleta roxo, azul e ciano:
// 0 troca de dimensão: onda que revela "o outro lado";
// 1 parar o tempo: a onda abre, trava no meio e drena a cor do que ficou dentro;
// 2 transformação: coluna de luz no herói, com uma linha que sobe redesenhando;
// 3 exílio: rasgos de papel em volta de cada inimigo;
// 4 antigravidade: a tela sobe em faixas, com riscos de luz subindo;
// 5 eco: dois anéis finos, um atrás do outro;
// 6 teleportes: corte seco, fatias da tela deslizam de lado numa faixa.
// 7 estalo apontado: três arcos concêntricos giram em sentidos alternados.
// 8 corte de dimensão: a lâmina separa a tela e revela a outra camada na fresta.
uniform float cut_angle = 0.0;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform int mode = 0;
uniform vec2 center = vec2(0.5);
uniform vec2 centers[8];
uniform int center_count = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;
uniform vec3 tint : source_color = vec3(0.58, 0.48, 1.0);
uniform float seed = 0.0;
uniform float strength : hint_range(0.0, 2.0) = 1.0;

const vec3 COLD = vec3(0.45, 0.92, 1.0);
const vec3 DEEP = vec3(0.10, 0.04, 0.26);

float hash(float value) {
	return fract(sin(value * 91.345 + seed) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = uv - center;
	delta.x *= aspect;
	float dist = length(delta);
	vec2 dir = dist > 0.0001 ? delta / dist : vec2(0.0);
	float angle = atan(delta.y, delta.x);
	float swell = sin(progress * PI);
	float fade = (1.0 - smoothstep(0.5, 1.0, progress)) * strength;

	vec2 offset = vec2(0.0);
	vec2 split = vec2(0.0);
	vec3 glow = vec3(0.0);
	float other_mix = 0.0;
	float drain = 0.0;
	vec3 paper = vec3(0.0);
	float paper_mix = 0.0;

	if (mode == 0 || mode == 1) {
		float eased = 1.0 - pow(1.0 - progress, 1.7);
		float radius = eased * 1.9;
		float width = mix(0.04, 0.2, eased);
		float band = 1.0 - smoothstep(0.0, width, abs(dist - radius));
		float inside = 1.0 - smoothstep(radius - 0.02, radius, dist);
		if (mode == 0) {
			float trail = inside * (1.0 - smoothstep(0.0, 0.55, radius - dist)) * fade;
			float wave = sin((dist - radius) * 70.0) * band;
			offset = dir * (wave * 0.014 + band * 0.035) * fade;
			float slice = floor(uv.y * 34.0);
			offset.x += (hash(slice) - 0.5) * step(0.5, hash(slice + 17.0)) * 0.06 * trail * aspect;
			split = dir * (band * 0.014 + trail * 0.006) * fade;
			other_mix = trail;
			float streak = pow(abs(sin(angle * 19.0 + seed * 6.0)), 48.0) * step(0.35, hash(floor(angle * 6.05 + 40.0)));
			glow = tint * (band * band * 0.8 + streak * band * 1.6) * fade + vec3(1.0) * pow(band, 7.0) * fade;
			float flash = (1.0 - smoothstep(0.0, 0.16, progress)) * (1.0 - smoothstep(0.0, 0.22, dist));
			glow += mix(tint, vec3(1.0), 0.5) * flash * strength;
		} else {
			// Tempo parado: borda fina e firme, com as doze marcas de um mostrador; dentro, sem cor.
			float edge = 1.0 - smoothstep(0.0, 0.012, abs(dist - radius));
			float ticks = step(0.9, cos(angle * 12.0)) * (1.0 - smoothstep(0.0, 0.05, abs(dist - radius + 0.035)));
			offset = dir * band * 0.012 * strength;
			split = dir * edge * 0.006;
			drain = inside * strength * 0.9;
			glow = (COLD * edge * 0.9 + vec3(1.0) * ticks * 0.7 + tint * band * 0.25) * strength;
		}
	} else if (mode == 2) {
		// Transformação: coluna de luz no herói e uma linha que sobe da base ao topo.
		float dx = abs(uv.x - center.x) * aspect;
		float width = 0.012 + 0.055 * swell;
		float column = 1.0 - smoothstep(width * 0.35, width, dx);
		float rise = mix(1.05, -0.05, progress);
		float scan = (1.0 - smoothstep(0.0, 0.014, abs(uv.y - rise))) * (1.0 - smoothstep(width, width * 4.0, dx));
		float above = step(uv.y, rise);
		offset.y = column * 0.03 * swell;
		split = vec2(column * (1.0 - column) * 0.02, 0.0) * swell;
		float rays = pow(abs(sin(uv.x * 140.0 + seed * 9.0)), 12.0) * column;
		glow = (tint * column * 0.55 + vec3(1.0) * pow(column, 6.0) * 0.3 + COLD * rays * 0.3) * swell * strength;
		glow += (vec3(1.0) * scan + COLD * scan * 0.6) * strength;
		drain = column * above * 0.35 * swell;
	} else if (mode == 3) {
		// Exílio: a tela rasga como papel em volta de cada alvo.
		for (int index = 0; index < center_count; index++) {
			vec2 to = uv - centers[index];
			to.x *= aspect;
			float len = length(to);
			float around = atan(to.y, to.x);
			float jag = 1.0 + 0.16 * sin(around * 7.0 + seed + float(index)) + 0.10 * sin(around * 13.0 - seed * 2.0)
					+ 0.06 * sin(around * 29.0 + seed * 5.0);
			float hole = (0.02 + 0.085 * swell) * jag;
			float torn = 1.0 - smoothstep(hole - 0.006, hole, len);
			float rim = (1.0 - smoothstep(0.0, 0.016, abs(len - hole))) * step(0.02, swell);
			float pull = (1.0 - smoothstep(hole, hole + 0.22, len)) * swell;
			vec2 inward = len > 0.0001 ? to / len : vec2(0.0);
			offset += inward * pull * 0.03;
			paper_mix = max(paper_mix, torn);
			glow += (vec3(0.93, 0.92, 1.0) * rim + tint * rim * 0.5) * strength;
		}
		float grain = step(length(fract(FRAGCOORD.xy / 6.0) - 0.5), 0.3);
		paper = mix(DEEP, tint * 0.55, grain * 0.5);
	} else if (mode == 4) {
		// Antigravidade: faixas verticais da tela sobem em alturas diferentes.
		float stripe = floor(uv.x * 26.0);
		float lift = swell * 0.035 * (0.3 + hash(stripe)) * strength;
		offset.y = -lift;
		float column = step(0.8, hash(stripe + 5.0));
		float run = fract(uv.y * 1.3 + progress * 2.4 + hash(stripe + 9.0));
		float streak = column * pow(run, 10.0) * (1.0 - smoothstep(0.0, 0.3, abs(fract(uv.x * 26.0) - 0.5)));
		glow = mix(tint, COLD, 0.4) * streak * swell * 0.9 * strength;
		split = vec2(0.0, lift * 0.06);
	} else if (mode == 5) {
		// Eco: o mesmo anel duas vezes, o segundo atrasado.
		for (int index = 0; index < 2; index++) {
			float local = clamp(progress * 1.35 - float(index) * 0.3, 0.0, 1.0);
			float radius = local * 1.25;
			float alive = (1.0 - local) * step(0.001, local);
			float ring = (1.0 - smoothstep(0.0, 0.014, abs(dist - radius))) * alive;
			float halo = (1.0 - smoothstep(0.0, 0.07, abs(dist - radius))) * alive;
			offset += dir * halo * 0.012;
			glow += (vec3(1.0) * ring * 0.8 + tint * halo * 0.5) * strength;
		}
	} else if (mode == 8 && progress < 1.0) {
		vec2 axis = vec2(cos(cut_angle), sin(cut_angle));
		vec2 normal = vec2(-axis.y, axis.x);
		float along = dot(delta, axis);
		float across = dot(delta, normal);
		float span = abs(axis.x) * aspect + abs(axis.y);
		float sweep = dot(uv * vec2(aspect, 1.0), axis) - min(axis.x, 0.0) * aspect - min(axis.y, 0.0);
		float traced = smoothstep(-0.02, 0.0, progress / 0.12 - sweep / span);
		float opening = smoothstep(0.12, 0.37, progress) * (1.0 - smoothstep(0.52, 1.0, progress));
		float gap = opening * 0.095 * max(0.0, 1.0 - abs(along) / span);
		offset = sign(across) * (axis * 0.09 * opening + normal * gap);
		other_mix = opening * (1.0 - smoothstep(gap - 0.002, gap, abs(across)));
		offset = mix(offset, normal * (2.0 * across + 0.16) + axis * 0.12, other_mix);
		float edge = abs(abs(across) - gap);
		float light = traced * (1.0 - smoothstep(0.12, 0.23, progress)) + opening;
		glow = light * (vec3(1.0) * (1.0 - smoothstep(0.001, 0.004, edge))
				+ COLD * 0.5 * (1.0 - smoothstep(0.0, 0.02, edge)));
		split = normal * 0.006 * opening * (1.0 - smoothstep(0.0, 0.035, edge));
	} else if (mode == 7) {
		float expansion = 1.0 - pow(1.0 - progress, 2.0);
		for (int index = 0; index < 3; index++) {
			float lane = float(index);
			float radius = (0.06 + lane * 0.06) * (0.5 + expansion * 2.0);
			float spin = (index == 1 ? -1.0 : 1.0) * (5.0 + lane);
			float arc = smoothstep(-0.15, 0.05, cos(angle - spin * progress - lane * 2.1));
			float edge = abs(dist - radius);
			float ring = 1.0 - smoothstep(0.001, 0.006, edge);
			float halo = 1.0 - smoothstep(0.002, 0.023, edge);
			vec3 arc_color = index == 0 ? vec3(0.64, 0.36, 1.0) : vec3(0.32, 0.55, 1.0);
			if (index == 2) {
				arc_color = COLD;
			}
			glow += arc_color * (ring + halo * 0.35) * arc * fade;
		}
	} else if (mode == 6) {
		// Teleportes: corte seco. Numa faixa na altura do herói, fatias deslizam de lado.
		float row = 1.0 - smoothstep(0.02, 0.2, abs(uv.y - center.y));
		float slice = floor(uv.y * 64.0);
		float shove = (hash(slice) - 0.5) * 0.14 * row * (1.0 - progress) * strength;
		offset.x = shove;
		split = vec2(abs(shove) * 0.1 + row * 0.003 * (1.0 - progress), 0.0);
		float slit = (1.0 - smoothstep(0.0, 0.004 + 0.02 * (1.0 - progress), abs(uv.x - center.x)))
				* (1.0 - smoothstep(0.08, 0.45, abs(uv.y - center.y))) * (1.0 - progress);
		float trail = step(0.72, hash(slice + 3.0)) * row * (1.0 - progress)
				* step(0.5, fract(uv.x * 90.0 + hash(slice) * 7.0));
		glow = (vec3(1.0) * slit + tint * slit + COLD * trail * 0.22) * strength;
	}

	offset.x /= aspect;
	split.x /= aspect;
	vec3 color;
	color.r = texture(screen_texture, uv - offset + split).r;
	color.g = texture(screen_texture, uv - offset).g;
	color.b = texture(screen_texture, uv - offset - split).b;
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));

	// O outro lado: a cena em dois tons frios, em retícula.
	vec3 other = mix(mix(COLD, DEEP, smoothstep(0.05, 0.6, luma)), tint, 0.12);
	float dots = step(length(fract(FRAGCOORD.xy / 7.0) - 0.5), 0.36);
	color = mix(color, other, other_mix * mix(0.45, 0.9, dots));
	// Cor drenada (tempo parado, transformação): cinza levemente azulado.
	color = mix(color, vec3(luma) * vec3(0.86, 0.9, 1.08), clamp(drain, 0.0, 1.0));
	color = mix(color, paper, paper_mix);
	COLOR = vec4(color + glow, 1.0);
}
