shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;

// Cel shading do toon.gdshader com textura, para personagens (tarefa 015).
// Recolore por parâmetro em vez de por textura nova: separa pele de tecido pela
// cor, tinge cada um, e pinta uma "máscara" num retângulo de UV.

global uniform float silhouette_mode;
instance uniform float highlight : instance_index(0) = 0.0;

uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap;
// Com `skin_split`, `albedo` multiplica só a pele; o resto recebe `cloth_color`.
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 cloth_color : source_color = vec4(1.0);
uniform bool skin_split = false;
// 0 = textura × cor; 1 = brilho da textura × `gain` × cor (tingir de verdade).
uniform float recolor : hint_range(0.0, 1.0) = 0.0;
uniform float gain = 1.0;
// Acima de 1 a superfície some inteira.
uniform float alpha_cut = 0.5;
// Retângulo de UV (u0, v0, u1, v1) pintado de `mask_color`; zerado = sem máscara.
uniform vec4 mask_rect = vec4(0.0);
uniform vec4 mask_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Desenho: quanto do detalhe fino da textura (poros, rugas, trama do tecido) vira
// mancha chapada de cor. A textura é borrada num raio de UV e a luz pintada nela
// cai em `tones` degraus, como sombra de anime.
uniform float flatten : hint_range(0.0, 1.0) = 0.0;
uniform float flatten_radius = 0.006;
uniform int tones : hint_range(2, 6) = 3;
uniform float saturation = 1.0;
// Piso de brilho (alfa) para roupa escura não sumir em dimensão de fundo escuro;
// `lift_color` é a cor que preenche o que é preto. Vem do RealityStyle.
uniform vec4 lift_color : source_color = vec4(0.0);
uniform int bands : hint_range(2, 4) = 3;
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform bool unlit = false;

void fragment() {
	vec4 texel = texture(albedo_texture, UV);
	if (texel.a < alpha_cut || alpha_cut > 1.0) {
		discard;
	}
	vec3 color = texel.rgb;
	if (flatten > 0.0) {
		vec3 soft = texel.rgb;
		for (int i = 0; i < 8; i++) {
			float angle = float(i) * 0.7853982;
			float reach = (i % 2 == 0) ? 1.0 : 0.55;
			soft += texture(albedo_texture, UV + vec2(cos(angle), sin(angle)) * flatten_radius * reach).rgb;
		}
		soft /= 9.0;
		float light = dot(soft, vec3(0.2126, 0.7152, 0.0722));
		float steps = light * float(tones);
		float level = (floor(steps) + smoothstep(0.42, 0.58, fract(steps)) * 0.5 + 0.5) / float(tones);
		vec3 drawn = soft * clamp(level / max(light, 0.02), 0.6, 1.6);
		color = mix(color, clamp(drawn, 0.0, 1.0), flatten);
	}
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = clamp(mix(vec3(luma), color, saturation), 0.0, 1.0);
	vec3 dyed = clamp(vec3(luma) * gain, 0.0, 1.0) * cloth_color.rgb;
	vec3 cloth = mix(color * cloth_color.rgb, dyed, recolor);
	float skin = skin_split ? smoothstep(0.06, 0.14, color.r - color.b) * step(0.3, color.r) : 0.0;
	vec3 base = mix(cloth, color * albedo.rgb, skin);
	if (UV.x > mask_rect.x && UV.x < mask_rect.z && UV.y > mask_rect.y && UV.y < mask_rect.w) {
		base = mask_color.rgb * mix(0.8, 1.0, luma);
	}
	if (lift_color.a > 0.0) {
		// Sobe o brilho até o piso mantendo a cor da peça; o que é preto de verdade
		// (sem cor para ampliar) é preenchido com `lift_color`.
		const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
		vec3 lifted = base * clamp(lift_color.a / max(dot(base, LUMA), 0.02), 1.0, 12.0);
		base = lifted + lift_color.rgb * max(lift_color.a - dot(lifted, LUMA), 0.0);
	}
	ALBEDO = base;
	SPECULAR = 0.0;
	if (silhouette_mode > 0.5) {
		float gray = dot(base, vec3(0.2126, 0.7152, 0.0722));
		vec3 accent = clamp(mix(vec3(gray), base, 1.35), 0.0, 1.0);
		EMISSION = mix(vec3(0.0), accent, step(0.5, highlight));
		ALBEDO = vec3(0.0);
	} else if (unlit || lift_color.a > 0.0) {
		// Com piso de brilho a peça é tinta chapada: a sombra da cena a apagaria de novo.
		EMISSION = base;
	} else {
		EMISSION = base * shadow_tint.rgb;
	}
}

void light() {
	if (silhouette_mode < 0.5 && !unlit && lift_color.a <= 0.0) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * float(bands)), float(bands - 1)) / float(bands - 1);
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
