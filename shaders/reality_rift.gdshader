shader_type canvas_item;

// Ruptura do estalo: uma onda parte dos dedos do herói e atravessa a tela. Na frente da
// onda a imagem ondula e as cores se separam; logo atrás dela aparece "o outro lado"
// (negativo com retícula e fatias deslocadas), que some em seguida.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center = vec2(0.5);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;
uniform vec3 tint : source_color = vec3(0.6, 0.95, 1.0);
uniform float seed = 0.0;
uniform float strength : hint_range(0.0, 2.0) = 1.0;

float hash(float value) {
	return fract(sin(value * 91.345 + seed) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = uv - center;
	delta.x *= aspect;
	float dist = length(delta);
	vec2 dir = dist > 0.0001 ? delta / dist : vec2(0.0);
	float eased = 1.0 - pow(1.0 - progress, 1.7);
	float radius = eased * 1.9;
	float fade = (1.0 - smoothstep(0.5, 1.0, progress)) * strength;
	float width = mix(0.04, 0.2, eased);
	float band = 1.0 - smoothstep(0.0, width, abs(dist - radius));
	float inside = 1.0 - smoothstep(radius - 0.02, radius, dist);
	float trail = inside * (1.0 - smoothstep(0.0, 0.55, radius - dist)) * fade;

	// Ondulação na frente da onda, como lente.
	float wave = sin((dist - radius) * 70.0) * band;
	vec2 offset = dir * (wave * 0.014 + band * 0.035) * fade;
	offset.x /= aspect;
	// Fatias horizontais deslocadas atrás da onda: a imagem "fora de registro".
	float slice = floor(uv.y * 34.0);
	float jitter = (hash(slice) - 0.5) * step(0.5, hash(slice + 17.0));
	offset.x += jitter * 0.06 * trail;

	// Separação de cores ao longo do raio.
	vec2 split = dir * (band * 0.014 + trail * 0.006) * fade;
	split.x /= aspect;
	vec3 color;
	color.r = texture(screen_texture, uv - offset + split).r;
	color.g = texture(screen_texture, uv - offset).g;
	color.b = texture(screen_texture, uv - offset - split).b;

	// O outro lado: a cena em dois tons frios (o escuro acende em ciano, o claro afunda em
	// violeta), em retícula. Sem negativo puro: numa cidade azul à noite ele vira amarelo.
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	vec3 other = mix(vec3(0.45, 0.92, 1.0), vec3(0.10, 0.04, 0.26), smoothstep(0.05, 0.6, luma));
	other = mix(other, tint, 0.12);
	float dots = step(length(fract(FRAGCOORD.xy / 7.0) - 0.5), 0.36);
	color = mix(color, other, trail * mix(0.45, 0.9, dots));

	// Rachaduras de luz na frente da onda e o fio branco do corte.
	float angle = atan(delta.y, delta.x);
	float streak = pow(abs(sin(angle * 19.0 + seed * 6.0)), 48.0) * step(0.35, hash(floor(angle * 6.05 + 40.0)));
	color += tint * (band * band * 0.8 + streak * band * 1.6) * fade;
	color += vec3(1.0) * pow(band, 7.0) * fade;

	// Clarão no ponto do estalo.
	float flash = (1.0 - smoothstep(0.0, 0.16, progress)) * (1.0 - smoothstep(0.0, 0.22, dist));
	color += mix(tint, vec3(1.0), 0.5) * flash * strength;
	COLOR = vec4(color, 1.0);
}
