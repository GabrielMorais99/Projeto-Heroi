shader_type spatial;
render_mode unshaded, shadows_disabled;

// Telão ao vivo da praça (tarefa 048): a imagem da câmera do drone como emissão,
// com leve vinheta. De perto aparecem as linhas de varredura e a grade de LED; de
// longe elas viram a própria média, sem moiré. Na Silhueta, papel claro chapado.

global uniform float silhouette_mode;

uniform sampler2D feed : source_color, filter_linear, repeat_disable;
// Pixels da transmissão: uma célula de LED por pixel.
uniform vec2 feed_size = vec2(480.0, 200.0);
uniform float energy = 1.6;
uniform float vignette = 0.35;
uniform float scan_strength : hint_range(0.0, 1.0) = 0.35;
uniform float led_strength : hint_range(0.0, 1.0) = 0.25;
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

void fragment() {
	if (silhouette_mode > 0.5) {
		ALBEDO = paper_color.rgb * 0.9;
	} else {
		// A transmissão não tem mipmaps: de longe, quatro amostras dentro do pixel de
		// tela fazem a média, e o texto da sobreposição não cintila.
		vec2 cell = UV * feed_size;
		vec2 footprint = fwidth(cell);
		float spread = max(footprint.x, footprint.y);
		vec2 tap = 0.25 * fwidth(UV) * clamp(spread - 1.0, 0.0, 1.0);
		vec3 color = 0.25 * (texture(feed, UV + vec2(-tap.x, -tap.y)).rgb
				+ texture(feed, UV + vec2(tap.x, -tap.y)).rgb
				+ texture(feed, UV + vec2(-tap.x, tap.y)).rgb
				+ texture(feed, UV + vec2(tap.x, tap.y)).rgb);
		vec2 centered = (UV - 0.5) * vec2(1.0, 0.8);
		color *= 1.0 - vignette * dot(centered, centered) * 2.0;

		// Padrões de cosseno têm média exata (1 − s/2): dividir por ela mantém o
		// brilho igual de perto e de longe. Somem antes do limite de amostragem (meio
		// pixel da transmissão por pixel de tela), onde começaria o moiré.
		float near = 1.0 - smoothstep(0.2, 0.45, spread);
		float scan = 1.0 - scan_strength * (0.5 + 0.5 * cos(TAU * cell.y));
		float led = 1.0 - led_strength * (0.5 + 0.5 * cos(TAU * cell.x));
		float mean = (1.0 - scan_strength * 0.5) * (1.0 - led_strength * 0.5);
		color *= mix(1.0, scan * led / mean, near);

		ALBEDO = color * energy;
	}
}
