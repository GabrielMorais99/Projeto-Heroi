shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Flash de foto dos drones-câmera (tarefa 047): estrela de quatro pontas com miolo
// estourado, somada à cena. Acima de 1 o brilho (glow) do Environment espalha a luz.
// O tamanho e o giro vêm do quad, que o CameraDrone vira para a câmera.

uniform vec4 color : source_color = vec4(0.88, 0.93, 1.0, 1.0);
uniform float energy = 3.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = exp(-r * r * 22.0);
	// Raios em cruz que afinam para a ponta.
	float rays = exp(-abs(p.x) * 30.0 / (1.0 - 0.8 * abs(p.y)))
			+ exp(-abs(p.y) * 30.0 / (1.0 - 0.8 * abs(p.x)));
	rays *= 1.0 - smoothstep(0.35, 1.0, r);
	float halo = (1.0 - smoothstep(0.0, 0.75, r)) * 0.18;
	ALBEDO = color.rgb * clamp(core + 0.75 * rays + halo, 0.0, 1.0) * energy;
}
