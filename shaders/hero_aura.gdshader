shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Aura da transformação: uma casca de energia em volta do herói, mais forte nas bordas,
// com chamas que sobem.
uniform vec3 color : source_color = vec3(0.75, 0.95, 1.0);
uniform float strength : hint_range(0.0, 3.0) = 1.0;
uniform float speed = 1.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	// Línguas de chama: a casca ondula e estica para cima.
	float wave = noise(vec2(UV.x * 7.0, UV.y * 3.0 - TIME * speed));
	VERTEX += NORMAL * (wave - 0.5) * 0.22;
	VERTEX.y += max(VERTEX.y, 0.0) * wave * 0.35;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec2 flow = vec2(UV.x * 14.0, UV.y * 6.0 + TIME * speed);
	float flames = noise(flow) * 0.6 + noise(flow * 2.7) * 0.4;
	float streaks = smoothstep(0.42, 0.85, flames);
	float rise = smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.12, UV.y);
	ALBEDO = color;
	ALPHA = clamp(pow(rim, 3.0) * (0.12 + streaks * 1.5) * rise * strength, 0.0, 1.0);
}
