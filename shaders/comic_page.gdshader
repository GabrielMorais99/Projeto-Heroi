shader_type canvas_item;

// Página de quadrinho por cima do 2D: margem de papel em volta da tela, quadro principal
// com traço de nanquim irregular e, opcionalmente, um quadrinho menor (o close) com a
// calha de papel em volta. Dentro dos quadros fica transparente.

uniform vec4 paper : source_color = vec4(0.96, 0.93, 0.84, 1.0);
uniform vec4 ink : source_color = vec4(0.05, 0.04, 0.07, 1.0);
uniform vec2 screen_px = vec2(1920.0, 1080.0);
uniform float margin_px = 40.0;
uniform float border_px = 7.0;
// Quadrinho do close: x, y, largura, altura em pixels (largura 0 = sem quadrinho).
uniform vec4 inset_rect = vec4(0.0);
uniform float gutter_px = 14.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(vec2(i, 0.0)), hash(vec2(i + 1.0, 0.0)), smoothstep(0.0, 1.0, f));
}

// Distância com sinal até um retângulo (negativa dentro).
float sd_box(vec2 p, vec2 center, vec2 half_size) {
	vec2 d = abs(p - center) - half_size;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

void fragment() {
	vec2 px = UV * screen_px;
	// Traço de pincel: a borda oscila um pouco e muda de espessura ao longo do caminho.
	float wobble = (noise1(px.x * 0.045) + noise1(px.y * 0.045 + 17.0) - 1.0) * 2.2;
	float width = border_px * (0.8 + 0.4 * noise1((px.x + px.y) * 0.02 + 5.0));
	vec2 center = screen_px * 0.5;
	float d = sd_box(px, center, center - vec2(margin_px)) + wobble;

	vec4 color = vec4(0.0);
	bool is_paper = false;
	if (d > width * 0.5) {
		color = paper;
		is_paper = true;
	} else if (d > -width * 0.5) {
		color = ink;
	}
	if (inset_rect.z > 0.0) {
		vec2 inset_center = inset_rect.xy + inset_rect.zw * 0.5;
		float di = sd_box(px, inset_center, inset_rect.zw * 0.5) + wobble;
		if (d < -width * 0.5 && di > width * 0.5 && di < gutter_px) {
			color = paper;
			is_paper = true;
		}
		if (abs(di) <= width * 0.5) {
			color = ink;
			is_paper = false;
		}
	}
	if (is_paper) {
		// Fibra do papel e sombra junto ao quadro, como página impressa.
		color.rgb *= 0.955 + 0.045 * hash(floor(px / 2.0));
		float shade = clamp(1.0 - (d - width * 0.5) / 16.0, 0.0, 1.0);
		color.rgb *= 1.0 - 0.16 * shade;
	}
	COLOR = color;
}
