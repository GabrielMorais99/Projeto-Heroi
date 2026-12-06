shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

global uniform float silhouette_mode;
instance uniform float highlight : instance_index(0) = 0.0;

uniform vec4 albedo : source_color = vec4(1.0);
uniform int bands : hint_range(2, 4) = 3;
uniform vec4 shadow_tint : source_color = vec4(0.50, 0.55, 0.64, 1.0);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0);
uniform bool unlit = false;
// Cenário: no estilo Silhueta vira "papel" claro, para os personagens (pretos)
// continuarem legíveis por cima dele.
uniform bool scenery = false;
// Sinal de combate (aviso de golpe, piscar de dano): aparece em cor na Silhueta
// mesmo em quem não tem `highlight`, para a luta continuar legível.
uniform bool combat_signal = false;
uniform float glow_energy = 2.2;
// Pintura de chão (virada para cima e perto do solo) fica sem halo; o topo de
// letreiros e frisos no alto continua brilhando.
uniform float floor_glow_energy = 1.0;
uniform float floor_glow_height = 0.6;
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

void fragment() {
	ALBEDO = albedo.rgb;
	SPECULAR = 0.0;
	if (silhouette_mode > 0.5) {
		float gray = dot(albedo.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 accent = clamp(mix(vec3(gray), albedo.rgb, 1.35), 0.0, 1.0);
		vec3 base = scenery ? paper_color.rgb * mix(0.82, 1.0, gray) : vec3(0.0);
		EMISSION = mix(base, accent, max(step(0.5, highlight), float(combat_signal)));
		ALBEDO = vec3(0.0);
	} else if (unlit) {
		float energy = 1.0;
		if (scenery) {
			// Pintura de chão (anel e marcas da praça, faixas) não é luz: perde o
			// halo o que está virado para cima e perto do solo.
			float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
			float world_y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
			float floor_paint = smoothstep(0.6, 0.85, up)
					* (1.0 - smoothstep(floor_glow_height, floor_glow_height + 0.4, world_y));
			energy = mix(glow_energy, floor_glow_energy, floor_paint);
		}
		EMISSION = albedo.rgb * energy;
	} else {
		float rim = 1.0 - smoothstep(0.0, 0.28, dot(NORMAL, VIEW));
		EMISSION = albedo.rgb * shadow_tint.rgb + rim * rim_amount * rim_color.rgb;
	}
}

void light() {
	if (silhouette_mode < 0.5 && !unlit) {
		float intensity = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
		float level = min(floor(intensity * float(bands)), float(bands - 1)) / float(bands - 1);
		DIFFUSE_LIGHT += level * (vec3(1.0) - shadow_tint.rgb) * LIGHT_COLOR / PI;
	}
}
