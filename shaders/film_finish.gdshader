shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float grain;
uniform float vignette;
uniform float chromatic_aberration_px;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_center = uv * 2.0 - 1.0;
	float radius = length(from_center);
	float edge = smoothstep(0.42, 1.25, radius);
	// O deslocamento usa pixels de tela e cresce em direção aos cantos.
	vec2 offset = from_center / max(radius, 0.001) * SCREEN_PIXEL_SIZE * chromatic_aberration_px * edge;
	vec3 color = texture(screen_texture, uv).rgb;
	color.r = texture(screen_texture, uv + offset).r;
	color.b = texture(screen_texture, uv - offset).b;

	// O quadro do grão volta ao início a cada ~40 s: com TIME crescendo sem limite,
	// o sin() do hash perde precisão e o grão vira listras depois de horas de jogo.
	float frame = mod(floor(TIME * 24.0), 997.0);
	float noise = hash(floor(FRAGCOORD.xy) + frame * vec2(7.13, 3.71)) - 0.5;
	color = max(color + noise * grain, vec3(0.0)) * (1.0 - vignette * edge);
	COLOR = vec4(color, 1.0);
}
