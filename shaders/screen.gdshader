shader_type spatial;
render_mode unshaded;

// Telão de cidade: cor chapada com degradê, linhas de varredura e uma faixa de
// brilho que sobe. No estilo Silhueta vira "papel" escurecido, como o cenário.

global uniform float silhouette_mode;

uniform vec4 color_top : source_color = vec4(0.10, 0.75, 0.95, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.05, 0.20, 0.55, 1.0);
uniform float scan_lines = 60.0;
uniform float scan_strength : hint_range(0.0, 1.0) = 0.12;
uniform float sweep_speed = 0.25;
uniform float energy = 2.2;
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

void fragment() {
	vec3 color = mix(color_top.rgb, color_bottom.rgb, UV.y);
	color *= 1.0 - scan_strength * step(0.5, fract(UV.y * scan_lines));
	float sweep = fract(UV.y + TIME * sweep_speed);
	color += 0.12 * smoothstep(0.92, 1.0, sweep);
	if (silhouette_mode > 0.5) {
		float gray = dot(color, vec3(0.2126, 0.7152, 0.0722));
		color = paper_color.rgb * mix(0.62, 0.86, gray);
	} else {
		color *= energy;
	}
	ALBEDO = color;
}
