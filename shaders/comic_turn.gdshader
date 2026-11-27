shader_type canvas_item;

// Transições da página de quadrinho sobre a imagem congelada do quadro anterior.
// mode 0 = virar a página (dobra diagonal do canto inferior direito ao superior esquerdo,
// mostrando o verso de papel); mode 1 = rasgar ao meio de cima a baixo.

uniform sampler2D snapshot : filter_linear, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform int mode = 0;
uniform vec4 paper : source_color = vec4(0.96, 0.93, 0.84, 1.0);
uniform vec4 ink : source_color = vec4(0.05, 0.04, 0.07, 1.0);
uniform float aspect = 1.7778;

float hash(float x) {
	return fract(sin(x * 91.3458) * 47453.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, f));
}

vec4 page_turn(vec2 uv) {
	// Linha de dobra perpendicular à diagonal, andando do canto inferior direito (1,1)
	// até além do superior esquerdo. `along` mede a distância a partir do canto.
	vec2 dir = normalize(vec2(-1.0, -1.0 / aspect));
	float along = dot(uv - vec2(1.0), dir);
	float fold = progress * 1.15;
	if (along < fold) {
		// Esta parte já virou: aparece a página nova, com a sombra da folha junto da dobra.
		float shadow = smoothstep(0.08, 0.0, fold - along) * 0.4;
		return vec4(0.0, 0.0, 0.0, shadow);
	}
	// A folha levantada, refletida na dobra, cobre a página antiga: verso de papel.
	vec2 lifted = uv - dir * 2.0 * (along - fold);
	if (2.0 * fold - along >= 0.0 && lifted.x >= 0.0 && lifted.x <= 1.0 && lifted.y >= 0.0 && lifted.y <= 1.0) {
		float depth = along - fold;
		if (depth < 0.003) {
			return ink;
		}
		vec4 c = paper;
		c.rgb *= 0.78 + 0.22 * smoothstep(0.0, 0.2, depth);
		return c;
	}
	return texture(snapshot, uv);
}


vec4 page_tear(vec2 uv) {
	// Linha serrilhada vertical no meio da tela; as duas metades se afastam e caem.
	float gap = progress * 0.62;
	float drop = progress * progress * 0.35;
	// Metade esquerda: vai para a esquerda e cai girando um pouco.
	vec2 left_uv = uv + vec2(gap, -drop * (1.0 - uv.y));
	float left_line = 0.5 + (noise1(left_uv.y * 38.0) - 0.5) * 0.035;
	if (left_uv.x >= 0.0 && left_uv.x <= left_line && left_uv.y >= 0.0 && left_uv.y <= 1.0) {
		if (left_line - left_uv.x < 0.006) {
			return paper;
		}
		return texture(snapshot, left_uv);
	}
	vec2 right_uv = uv - vec2(gap, drop * uv.y);
	float right_line = 0.5 + (noise1(right_uv.y * 38.0) - 0.5) * 0.035;
	if (right_uv.x >= right_line && right_uv.x <= 1.0 && right_uv.y >= 0.0 && right_uv.y <= 1.0) {
		if (right_uv.x - right_line < 0.006) {
			return paper;
		}
		return texture(snapshot, right_uv);
	}
	return vec4(0.0);
}

void fragment() {
	COLOR = mode == 0 ? page_turn(UV) : page_tear(UV);
}
