shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Mancha de spray atrás do inimigo pichado: um borrão de borda irregular com respingos e,
// na parede, escorridos de tinta para baixo. Desenhada num quad colado na superfície.

uniform vec4 paint : source_color = vec4(1.0, 0.25, 0.7, 1.0);
uniform vec4 rim : source_color = vec4(0.05, 0.03, 0.08, 1.0);
uniform float seed = 0.0;
uniform bool drips = true;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.37) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	// Borda do borrão: raio que varia com o ângulo (ruído), cresce com `reveal`.
	float edge = (0.62 + 0.18 * noise(vec2(angle * 2.2, seed)) + 0.08 * noise(vec2(angle * 7.0, seed + 3.0))) * reveal;
	float d = length(p * vec2(1.0, 0.82));
	float blob = 1.0 - smoothstep(edge - 0.02, edge, d);
	float outline = smoothstep(edge - 0.07, edge - 0.03, d) * blob;
	// Respingos em volta.
	vec2 cell = floor(UV * 14.0);
	vec2 local = fract(UV * 14.0) - 0.5;
	float speck = step(0.86, hash(cell)) * (1.0 - smoothstep(0.12, 0.2, length(local))) * step(edge, d) * step(d, edge + 0.35);
	// Escorridos: faixas finas descendo da borda (UV.y cresce para baixo).
	float drip = 0.0;
	if (drips) {
		float column = floor(UV.x * 18.0);
		float has = step(0.62, hash(vec2(column, 7.0)));
		float lane = 1.0 - smoothstep(0.18, 0.32, abs(fract(UV.x * 18.0) - 0.5));
		float length_ = 0.2 + 0.55 * hash(vec2(column, 11.0));
		float start = 0.5 + 0.5 * edge * 0.8;
		drip = has * lane * step(start - 0.1, UV.y) * step(UV.y, start + length_ * reveal) * step(abs(p.x), edge * 0.9);
	}
	float alpha = max(max(blob, speck), drip);
	vec3 color = mix(paint.rgb, rim.rgb, outline * 0.85);
	// Grão de spray.
	color *= 0.9 + 0.1 * hash(floor(UV * 160.0));
	ALBEDO = color;
	ALPHA = alpha * paint.a;
}
