shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, skip_vertex_transform;

// Público da praça (tarefa 050): figurante de fundo de anime, um recorte chapado
// desenhado por SDF num quad que gira só em Y para a câmera. Uma instância de
// MultiMesh por figurante, com INSTANCE_CUSTOM:
//   r = adereço (parte inteira: 0 nada, 1 celular, 2 cartaz) + semente do visual;
//   g = fase da animação; b = estado (CrowdStand.State);
//   a = instante em que o estado começou, no relógio `clock`.
// O quad vai de −0,1 m (abaixo do chão, para o contorno da sola) a 2,4 m.
// Toda a animação (balanço, pulo, braços, flash) sai daqui: o script só escreve no
// MultiMesh quando um estado muda, e as posições de quem foge ou volta.

global uniform float silhouette_mode;
global uniform float outline_scale;

// Relógio do CrowdStand: segundos de tempo real sem as pausas, com fmod de
// `clock_wrap` (CrowdStand.CLOCK_WRAP).
uniform float clock = 0.0;
uniform float clock_wrap = 3600.0;
// Sem luz (unshaded): as cores já vêm escurecidas para a noite.
uniform float night : hint_range(0.0, 1.0) = 0.55;
// Contorno externo em pixels de tela; os traços internos são uma fração dele.
uniform float outline_px = 2.2;
uniform float inner_line : hint_range(0.0, 1.0) = 0.55;
// Mesma tinta das linhas do cenário (world_outline.tres).
uniform vec4 ink : source_color = vec4(0.086, 0.067, 0.165, 1.0);
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);
uniform vec4 silhouette_ink : source_color = vec4(0.42, 0.39, 0.60, 1.0);
// Tela do celular e flash acima de 1: o glow do Environment pega.
uniform vec4 screen_color : source_color = vec4(0.72, 0.88, 1.0, 1.0);
uniform float screen_energy = 1.6;
uniform vec4 flash_color : source_color = vec4(0.88, 0.93, 1.0, 1.0);
uniform float flash_energy = 5.0;
uniform float flash_time = 0.15;
uniform float photo_time = 1.5;

const int ST_IDLE = 0;
const int ST_CLAP = 1;
const int ST_PHOTO = 2;
const int ST_FLEE = 3;
const int ST_RETURN = 4;
const int ST_CHEER = 5;
// O celular sobe nesse tempo; o flash dispara com ele já no alto.
const float PHOTO_RAISE = 0.06;

// Paletas em sRGB (convertidas no uso). Roupa: azul, vinho, mostarda,
// verde-petróleo, cinza e branco.
const vec3 OUTFITS[6] = {
	vec3(0.22, 0.36, 0.74), vec3(0.58, 0.13, 0.24), vec3(0.86, 0.66, 0.18),
	vec3(0.05, 0.42, 0.44), vec3(0.50, 0.52, 0.57), vec3(0.92, 0.92, 0.94)
};
const vec3 PANTS[4] = {
	vec3(0.12, 0.13, 0.19), vec3(0.30, 0.30, 0.34), vec3(0.47, 0.42, 0.31), vec3(0.20, 0.29, 0.47)
};
const vec3 SKINS[4] = {
	vec3(0.98, 0.83, 0.71), vec3(0.90, 0.70, 0.55), vec3(0.72, 0.52, 0.38), vec3(0.50, 0.34, 0.24)
};
const vec3 HAIRS[6] = {
	vec3(0.08, 0.07, 0.10), vec3(0.24, 0.15, 0.10), vec3(0.42, 0.27, 0.15),
	vec3(0.74, 0.58, 0.33), vec3(0.58, 0.58, 0.62), vec3(0.48, 0.11, 0.20)
};
const vec3 SIGN_WHITE = vec3(0.97, 0.97, 0.95);
const vec3 SIGN_INK = vec3(0.07, 0.12, 0.34);
const vec3 PHONE_BODY = vec3(0.10, 0.10, 0.13);

varying vec2 v_p;
varying flat vec4 v_custom;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float trait(float seed, float k) {
	return hash(seed * 113.17 + k * 7.31);
}

// Tempo desde o começo do estado. O relógio pode estar um tiquinho atrás do início
// gravado no mesmo quadro: aí conta como começo.
float state_time(float start) {
	float e = mod(clock - start, clock_wrap);
	return e > clock_wrap - 60.0 ? 0.0 : e;
}

float body_lift(int st, float e, float t, float phase) {
	if (st == ST_CHEER) {
		return abs(sin(t * 4.2 + phase * TAU)) * 0.2 * smoothstep(0.0, 0.25, e);
	} else if (st == ST_FLEE) {
		return abs(sin(t * 13.0 + phase * TAU)) * 0.06;
	} else if (st == ST_RETURN) {
		return abs(sin(t * 8.0 + phase * TAU)) * 0.03;
	}
	return 0.0;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	// O quad (1,2 m de largura, de −0,1 a 2,4 m de altura) dá a tela do desenho em metros.
	v_p = VERTEX.xy;
	int st = int(INSTANCE_CUSTOM.b + 0.5);
	float t = clock + INSTANCE_CUSTOM.g * 37.0;
	float lift = body_lift(st, state_time(INSTANCE_CUSTOM.a), t, INSTANCE_CUSTOM.g);
	// Billboard só em Y: a largura segue o vetor direito da câmera no plano XZ (na
	// ortográfica do modo 2D, o mesmo vetor serve).
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	right.y = 0.0;
	right = length(right) > 0.0001 ? normalize(right) : vec3(1.0, 0.0, 0.0);
	vec3 world = base + right * VERTEX.x + vec3(0.0, VERTEX.y + lift, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(cross(right, vec3(0.0, 1.0, 0.0)), 0.0)).xyz);
}

vec3 to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

float sd_circle(vec2 p, vec2 c, float r) {
	return length(p - c) - r;
}

float sd_box(vec2 p, vec2 c, vec2 half_size, float r) {
	vec2 q = abs(p - c) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sd_capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.000001), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

// Braço de dois ossos: puxa a mão para o alcance e acha o cotovelo, dobrado para fora.
void solve_arm(vec2 shoulder, inout vec2 hand, float l1, float l2, float side, out vec2 elbow) {
	vec2 d = hand - shoulder;
	float reach = l1 + l2 - 0.002;
	float len = length(d);
	vec2 dir = len > 0.0001 ? d / len : vec2(0.0, -1.0);
	len = clamp(len, 0.01, reach);
	hand = shoulder + dir * len;
	float a = (l1 * l1 - l2 * l2 + len * len) / (2.0 * len);
	float k = sqrt(max(l1 * l1 - a * a, 0.0));
	vec2 n = vec2(-dir.y, dir.x);
	if (dot(n, vec2(side, -0.35)) < 0.0) {
		n = -n;
	}
	elbow = shoulder + dir * a + n * k;
}

bool clap_burst(float seed, float t) {
	float period = mix(9.0, 16.0, trait(seed, 11.0));
	float cycle = floor(t / period);
	return t - cycle * period < 1.3 && hash(cycle * 7.13 + seed * 53.1) < 0.45;
}

// Cor de preenchimento: escurecida para a noite, ou papel na Silhueta (como o cenário).
vec3 tone(vec3 srgb, bool paper) {
	if (paper) {
		float gray = dot(to_linear(srgb), vec3(0.2126, 0.7152, 0.0722));
		return paper_color.rgb * mix(0.82, 1.0, gray);
	}
	return to_linear(srgb * night);
}

// Uma camada do desenho: traço fino em volta (largura w) e o preenchimento por cima.
void paint(inout vec3 col, float d, vec3 fill, vec3 line, float px, float w) {
	col = mix(col, line, 1.0 - smoothstep(w - 0.5 * px, w + 0.5 * px, d));
	col = mix(col, fill, 1.0 - smoothstep(-0.5 * px, 0.5 * px, d));
}

void fragment() {
	// Metros por pixel de tela: o contorno fica com a mesma largura de perto e de
	// longe, sem sumir nem serrilhar.
	float px = max(length(fwidth(v_p)) * 0.70710678, 0.0001);
	bool paper = silhouette_mode > 0.5;

	int prop = int(floor(v_custom.r));
	float seed = v_custom.r - float(prop);
	float phase = v_custom.g;
	int st = int(v_custom.b + 0.5);
	float e = state_time(v_custom.a);
	float t = clock + phase * 37.0;

	// Variação sorteada pela semente.
	float h = mix(1.55, 1.85, trait(seed, 1.0));
	float wf = mix(0.85, 1.2, trait(seed, 2.0));
	int outfit_i = min(int(trait(seed, 3.0) * 6.0), 5);
	vec3 outfit = OUTFITS[outfit_i];
	vec3 inner = OUTFITS[(outfit_i + 3) % 6];
	vec3 pants = PANTS[min(int(trait(seed, 4.0) * 4.0), 3)];
	vec3 skin = SKINS[min(int(trait(seed, 5.0) * 4.0), 3)];
	vec3 hair = HAIRS[min(int(trait(seed, 6.0) * 6.0), 5)];
	int hair_style = min(int(trait(seed, 7.0) * 3.0), 2);
	vec3 cap = OUTFITS[(outfit_i + 1 + min(int(trait(seed, 8.0) * 4.0), 3)) % 6];
	bool jacket = trait(seed, 9.0) < 0.4;
	vec3 shoes = trait(seed, 10.0) < 0.3 ? vec3(0.86, 0.86, 0.84) : vec3(0.12, 0.11, 0.13);

	// Balanço: o corpo inclina a partir dos pés.
	vec2 q = v_p;
	float sway = 0.0;
	if (st == ST_IDLE) {
		sway = 0.022 * sin(t * 1.3);
	} else if (st == ST_CHEER) {
		sway = 0.04 * sin(t * 2.1);
	}
	q.x -= sway * q.y / h;

	// Proporções do corpo.
	float hr = 0.108 * h / 1.7;
	vec2 head_c = vec2(0.0, h - hr);
	float y_sh = h - 2.0 * hr - 0.05;
	float y_hip = 0.49 * h;
	float sh_w = 0.17 * wf;
	float hip_w = 0.08 * wf;
	float l1 = 0.185 * h;
	float l2 = 0.17 * h;
	float arm_r = 0.042;
	float leg_r = 0.06 * mix(1.0, wf, 0.6);
	vec2 sh_l = vec2(-sh_w, y_sh - 0.025);
	vec2 sh_r = vec2(sh_w, y_sh - 0.025);
	vec2 rest_l = vec2(-sh_w - 0.05, y_sh - (l1 + l2) * 0.95);
	vec2 rest_r = vec2(sh_w + 0.05, y_sh - (l1 + l2) * 0.95);

	// Pose conforme o estado. `fore`: antebraço apontado para a câmera fica mais
	// curto no desenho, senão o cotovelo abre demais.
	vec2 hand_l = rest_l;
	vec2 hand_r = rest_r;
	float fore_l = 1.0;
	float fore_r = 1.0;
	bool phone = prop == 1;
	bool phone_up = false;
	int sign_pose = prop == 2 ? 1 : 0;
	bool clapping = st == ST_CLAP || (st == ST_IDLE && prop == 0 && clap_burst(seed, t));
	if (st == ST_FLEE) {
		// Larga tudo e corre de braços erguidos.
		phone = false;
		sign_pose = 0;
		float wave = t * 15.0;
		hand_l = vec2(-sh_w - 0.10 + 0.05 * sin(wave), h + 0.06 + 0.04 * cos(wave));
		hand_r = vec2(sh_w + 0.10 + 0.05 * sin(wave + 2.0), h + 0.06 + 0.04 * cos(wave + 2.0));
	} else if (st == ST_CHEER) {
		float rise = smoothstep(0.0, 0.2, e);
		float pump = 0.04 * sin(t * 4.2 + phase * TAU);
		if (sign_pose == 1) {
			sign_pose = 2;
		} else {
			hand_l = mix(rest_l, vec2(-sh_w - 0.12, h + 0.2 + pump), rise);
			hand_r = mix(rest_r, vec2(sh_w + 0.12, h + 0.2 + pump), rise);
		}
	} else if (st == ST_PHOTO) {
		sign_pose = 0;
		phone = true;
		phone_up = true;
		float up = smoothstep(0.0, PHOTO_RAISE, e) * (1.0 - smoothstep(photo_time - 0.15, photo_time, e));
		hand_r = mix(rest_r, vec2(sh_w + 0.05, h + 0.10), up);
	} else if (clapping) {
		float clap_t = st == ST_CLAP ? e : t;
		if (sign_pose == 1) {
			sign_pose = 2;
		} else if (phone) {
			// Com o celular na mão, ergue e balança em vez de bater palma.
			phone_up = true;
			hand_r = vec2(sh_w + 0.06 + 0.04 * sin(clap_t * 7.0), h + 0.06);
		} else {
			float open = 0.5 + 0.5 * cos(clap_t * TAU * 3.2);
			hand_l = vec2(-mix(0.035, 0.13, open), y_sh - 0.16);
			hand_r = vec2(mix(0.035, 0.13, open), y_sh - 0.16);
			fore_l = 0.6;
			fore_r = 0.6;
		}
	} else if (st == ST_RETURN) {
		float swing = 0.03 * sin(t * 8.0);
		hand_l = rest_l + vec2(0.0, swing);
		hand_r = rest_r - vec2(0.0, swing);
	}
	if (phone && !phone_up && st != ST_CHEER) {
		// Celular na altura do peito.
		hand_r = vec2(0.07, y_sh - 0.2);
		fore_r = 0.6;
	}
	vec2 sign_c = vec2(0.0);
	if (sign_pose == 1) {
		sign_c = vec2(0.0, y_sh - 0.17);
		hand_l = sign_c + vec2(-0.19, -0.12);
		hand_r = sign_c + vec2(0.19, -0.12);
		fore_l = 0.6;
		fore_r = 0.6;
	} else if (sign_pose == 2) {
		sign_c = vec2(0.02 * sin(t * 4.5), h + 0.24 + 0.03 * sin(t * 9.0));
		hand_l = sign_c + vec2(-0.19, -0.13);
		hand_r = sign_c + vec2(0.19, -0.13);
	}
	vec2 el_l;
	vec2 el_r;
	solve_arm(sh_l, hand_l, l1 * mix(1.0, fore_l, 0.3), l2 * fore_l, -1.0, el_l);
	solve_arm(sh_r, hand_r, l1 * mix(1.0, fore_r, 0.3), l2 * fore_r, 1.0, el_r);

	// Pernas: passo de corrida na fuga, passo curto na volta.
	float stride_lift = st == ST_FLEE ? 0.17 : (st == ST_RETURN ? 0.06 : 0.0);
	float stride = t * (st == ST_FLEE ? 13.0 : 8.0);
	vec2 foot_l = vec2(-hip_w - 0.015, 0.075 + stride_lift * max(0.0, sin(stride)));
	vec2 foot_r = vec2(hip_w + 0.015, 0.075 + stride_lift * max(0.0, -sin(stride)));
	float d_leg_l = sd_capsule(q, vec2(-hip_w, y_hip + 0.03), foot_l, leg_r);
	float d_leg_r = sd_capsule(q, vec2(hip_w, y_hip + 0.03), foot_r, leg_r);
	float d_shoe_l = sd_box(q, foot_l + vec2(-0.012, -0.035), vec2(0.065, 0.04), 0.03);
	float d_shoe_r = sd_box(q, foot_r + vec2(0.012, -0.035), vec2(0.065, 0.04), 0.03);

	// Tronco afinando na cintura, pescoço e cabeça (um pouco oval).
	float taper = clamp((q.y - y_hip) / (y_sh - y_hip), 0.0, 1.0);
	float torso_w = mix(hip_w + 0.07, sh_w + 0.04, taper);
	float d_torso = sd_box(q, vec2(0.0, (y_hip + y_sh) * 0.5 + 0.01),
			vec2(torso_w, (y_sh - y_hip) * 0.5 + 0.035), 0.07);
	float d_inner = max(sd_box(q, vec2(0.0, y_sh - 0.16), vec2(0.045 * wf, 0.16), 0.02), d_torso);
	float d_neck = sd_capsule(q, vec2(0.0, y_sh - 0.02), vec2(0.0, head_c.y - hr * 0.5), 0.036);
	float d_head = length((q - head_c) / vec2(1.0, 1.08)) - hr;

	// Cabelo: curto, comprido ou boné. Sem rosto.
	float ax = abs(q.x) / hr;
	float d_hair_cap = sd_circle(q, head_c + vec2(0.0, 0.01), hr + 0.016);
	float d_hair = 1000.0;
	float d_hair_back = 1000.0;
	float d_cap = 1000.0;
	float d_brim = 1000.0;
	if (hair_style == 0) {
		d_hair = max(d_hair_cap, head_c.y + hr * (0.3 - 0.75 * smoothstep(0.55, 0.95, ax)) - q.y);
	} else if (hair_style == 1) {
		d_hair = max(d_hair_cap, head_c.y + hr * (0.25 - 1.5 * smoothstep(0.5, 0.92, ax)) - q.y);
		d_hair_back = sd_box(q, vec2(0.0, head_c.y - hr * 0.9), vec2(hr * 1.12, hr * 1.25), hr * 0.5);
	} else {
		d_hair = max(d_hair_cap, head_c.y + hr * (0.1 - 0.8 * smoothstep(0.6, 0.95, ax)) - q.y);
		float cap_line = head_c.y + hr * 0.25;
		d_cap = max(sd_circle(q, head_c + vec2(0.0, 0.012), hr + 0.024), cap_line - q.y);
		d_brim = sd_box(q, vec2(0.0, cap_line + 0.01), vec2(hr * 1.25, 0.022), 0.012);
	}

	// Braços (mangas compridas) e mãos.
	float d_arm_l = min(sd_capsule(q, sh_l, el_l, arm_r), sd_capsule(q, el_l, hand_l, arm_r * 0.9));
	float d_arm_r = min(sd_capsule(q, sh_r, el_r, arm_r), sd_capsule(q, el_r, hand_r, arm_r * 0.9));
	float d_hand_l = sd_circle(q, hand_l, arm_r * 1.2);
	float d_hand_r = sd_circle(q, hand_r, arm_r * 1.2);

	// Celular: retângulo escuro com tela clara, acima da mão direita.
	vec2 phone_c = hand_r + vec2(0.0, 0.065);
	float d_phone = 1000.0;
	float d_screen = 1000.0;
	if (phone) {
		d_phone = sd_box(q, phone_c, vec2(0.04, 0.072), 0.012);
		d_screen = sd_box(q, phone_c + vec2(0.0, 0.004), vec2(0.028, 0.056), 0.006);
	}

	// Cartaz branco com "[1]", o emblema do herói, só com retângulos.
	float d_sign = 1000.0;
	float d_mark = 1000.0;
	if (sign_pose > 0) {
		d_sign = sd_box(q, sign_c, vec2(0.24, 0.16), 0.015);
		vec2 m = q - sign_c;
		vec2 mb = vec2(abs(m.x), m.y);
		float bracket = min(sd_box(mb, vec2(0.12, 0.0), vec2(0.014, 0.1), 0.0),
				sd_box(vec2(mb.x, abs(mb.y)), vec2(0.097, 0.087), vec2(0.03, 0.013), 0.0));
		float one = min(sd_box(m, vec2(0.004, 0.0), vec2(0.016, 0.1), 0.0),
				min(sd_box(m, vec2(-0.024, 0.07), vec2(0.022, 0.014), 0.0),
				sd_box(m, vec2(0.004, -0.087), vec2(0.042, 0.013), 0.0)));
		d_mark = min(bracket, one);
	}

	float d_all = min(min(d_leg_l, d_leg_r), min(d_shoe_l, d_shoe_r));
	d_all = min(d_all, min(d_torso, d_neck));
	d_all = min(d_all, min(d_head, min(d_hair, d_hair_back)));
	d_all = min(d_all, min(d_cap, d_brim));
	d_all = min(d_all, min(min(d_arm_l, d_arm_r), min(d_hand_l, d_hand_r)));
	d_all = min(d_all, min(d_phone, d_sign));

	// Pintura de trás para a frente; o fundo é a própria tinta do contorno.
	vec3 line = paper ? silhouette_ink.rgb : ink.rgb;
	float w_in = outline_px * inner_line * px;
	vec3 col = line;
	paint(col, d_hair_back, tone(hair, paper), line, px, w_in);
	paint(col, d_leg_l, tone(pants, paper), line, px, w_in);
	paint(col, d_leg_r, tone(pants, paper), line, px, w_in);
	paint(col, d_shoe_l, tone(shoes, paper), line, px, w_in);
	paint(col, d_shoe_r, tone(shoes, paper), line, px, w_in);
	paint(col, d_torso, tone(outfit, paper), line, px, w_in);
	if (jacket) {
		paint(col, d_inner, tone(inner, paper), line, px, w_in * 0.7);
	}
	paint(col, d_neck, tone(skin, paper), line, px, w_in);
	paint(col, d_head, tone(skin, paper), line, px, w_in);
	paint(col, d_hair, tone(hair, paper), line, px, w_in);
	paint(col, d_cap, tone(cap, paper), line, px, w_in);
	paint(col, d_brim, tone(cap, paper), line, px, w_in);
	if (sign_pose == 1) {
		paint(col, d_sign, tone(SIGN_WHITE, paper) * (paper ? 1.0 : 1.6), line, px, w_in);
		paint(col, d_mark, tone(SIGN_INK, paper), line, px, 0.0);
	}
	paint(col, d_arm_l, tone(outfit, paper), line, px, w_in);
	paint(col, d_arm_r, tone(outfit, paper), line, px, w_in);
	paint(col, d_hand_l, tone(skin, paper), line, px, w_in);
	paint(col, d_hand_r, tone(skin, paper), line, px, w_in);
	if (phone) {
		paint(col, d_phone, tone(PHONE_BODY, paper), line, px, w_in);
		vec3 screen = paper ? paper_color.rgb : screen_color.rgb * screen_energy;
		paint(col, d_screen, screen, line, px, 0.0);
	}
	if (sign_pose == 2) {
		paint(col, d_sign, tone(SIGN_WHITE, paper) * (paper ? 1.0 : 1.6), line, px, w_in);
		paint(col, d_mark, tone(SIGN_INK, paper), line, px, 0.0);
	}

	// Flash do celular: estrela de quatro pontas na ponta dele, que apaga em
	// `flash_time`. Fica opaca onde é forte; o glow espalha o resto.
	float star = 0.0;
	float flash_e = e - PHOTO_RAISE;
	if (st == ST_PHOTO && flash_e >= 0.0 && flash_e < flash_time) {
		float fade = pow(1.0 - flash_e / flash_time, 1.5);
		vec2 fp = (q - (phone_c + vec2(0.0, 0.07))) / (0.24 * (0.45 + 0.55 * fade));
		float r = length(fp);
		float core = exp(-r * r * 14.0);
		float rays = exp(-abs(fp.x) * 20.0 / max(1.0 - 0.85 * abs(fp.y), 0.05))
				+ exp(-abs(fp.y) * 20.0 / max(1.0 - 0.85 * abs(fp.x), 0.05));
		rays *= 1.0 - smoothstep(0.35, 1.0, r);
		star = clamp(core + 0.8 * rays, 0.0, 1.0) * fade;
		if (paper) {
			col = mix(col, vec3(1.0), star);
		} else {
			col += flash_color.rgb * flash_energy * star;
		}
	}

	// Recorte: o desenho com o contorno externo, mais o miolo do flash.
	float w_out = outline_px * mix(1.0, outline_scale, 0.5) * px;
	ALBEDO = col;
	ALPHA = max(step(d_all, w_out), step(0.25, star));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
