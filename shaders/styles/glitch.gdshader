shader_type canvas_item;
render_mode unshaded;

// Dimensão Glitch: a cidade como transmissão com defeito. Quatro tons (violeta, magenta
// escuro, magenta e ciano), canais de cor desencontrados, faixas fora de registro em
// tempo picado, blocos corrompidos e varredura. O contorno escuro mantém a luta legível.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform vec4 shadow_color : source_color = vec4(0.102, 0.031, 0.188, 1.0);
uniform vec4 deep_color : source_color = vec4(0.48, 0.06, 0.46, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.169, 0.839, 1.0);
uniform vec4 light_color : source_color = vec4(0.310, 0.969, 1.0, 1.0);
// Níveis: a cidade é noturna, então o branco do filtro fica bem abaixo de 1.
uniform float black_point : hint_range(0.0, 0.5) = 0.04;
uniform float white_point : hint_range(0.1, 1.0) = 0.5;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.85;
uniform float edge_threshold : hint_range(0.01, 0.5) = 0.08;
uniform float channel_offset : hint_range(3.0, 8.0) = 4.0;
uniform float channel_strength : hint_range(0.0, 1.0) = 0.5;
uniform float update_rate : hint_range(1.0, 30.0) = 12.0;
uniform float band_height : hint_range(8.0, 96.0) = 38.0;
uniform float band_chance : hint_range(0.0, 1.0) = 0.10;
uniform float band_offset : hint_range(0.0, 24.0) = 16.0;
uniform float block_chance : hint_range(0.0, 0.1) = 0.006;
uniform float block_width : hint_range(4.0, 96.0) = 30.0;
uniform float block_height : hint_range(2.0, 48.0) = 9.0;
uniform float block_offset : hint_range(0.0, 48.0) = 21.0;
uniform float scan_strength : hint_range(0.0, 0.3) = 0.06;
uniform float scan_spacing : hint_range(2.0, 8.0, 1.0) = 3.0;

float noise_at(vec2 key) {
	vec3 p = fract(key.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float luma_at(vec2 uv) {
	vec3 sample_color = texture(screen_texture, uv).rgb;
	return smoothstep(black_point, white_point, dot(sample_color, vec3(0.2126, 0.7152, 0.0722)));
}

// Quatro degraus de luz viram as quatro cores da paleta.
vec3 palette(float luma) {
	float step_index = floor(clamp(luma, 0.0, 0.999) * 4.0);
	if (step_index < 1.0) {
		return shadow_color.rgb;
	} else if (step_index < 2.0) {
		return deep_color.rgb;
	} else if (step_index < 3.0) {
		return mid_color.rgb;
	}
	return light_color.rgb;
}

void fragment() {
	float tick = floor(TIME * update_rate);
	vec2 pixel = SCREEN_UV / SCREEN_PIXEL_SIZE;

	// Cada faixa base é cortada em duas alturas diferentes e só algumas saem do lugar.
	float row = floor(pixel.y / band_height);
	float cut = mix(0.2, 0.8, noise_at(vec2(row, 27.0)));
	float band = row * 2.0 + step(cut, fract(pixel.y / band_height));
	vec2 band_key = vec2(band, tick);
	float shift = 0.0;
	if (noise_at(band_key + 11.0) < band_chance) {
		shift = (noise_at(band_key + 53.0) * 2.0 - 1.0) * band_offset;
	}

	// Poucos retângulos por quadro repetem um trecho da vizinhança.
	vec2 block = pixel / (vec2(block_width, block_height) * 4.0);
	vec2 block_key = floor(block) + vec2(tick * 17.0, tick * 29.0);
	vec2 block_uv = fract(block);
	if (noise_at(block_key + 107.0) < block_chance &&
			block_uv.x > 0.15 && block_uv.x < 0.4 && block_uv.y > 0.25 && block_uv.y < 0.5) {
		shift += mix(-block_offset, block_offset, step(0.5, noise_at(block_key + 71.0)));
	}

	vec2 uv = SCREEN_UV + vec2(shift * SCREEN_PIXEL_SIZE.x, 0.0);
	vec2 channel = vec2(channel_offset * SCREEN_PIXEL_SIZE.x, 0.0);
	float luma = luma_at(uv);
	vec3 color = palette(luma);
	// Canais desencontrados: o vermelho vem de um lado e o verde e o azul do outro,
	// o que deixa franjas magenta e ciano nas bordas.
	vec3 split = vec3(palette(luma_at(uv + channel)).r, palette(luma_at(uv - channel)).gb);
	color = mix(color, split, channel_strength);
	// Contorno: onde a luz muda de repente, traço escuro.
	vec2 px = SCREEN_PIXEL_SIZE;
	float edge = abs(luma_at(uv + vec2(px.x, 0.0)) - luma_at(uv - vec2(px.x, 0.0)))
		+ abs(luma_at(uv + vec2(0.0, px.y)) - luma_at(uv - vec2(0.0, px.y)));
	color = mix(color, shadow_color.rgb, edge_strength * step(edge_threshold, edge));
	float scanline = 1.0 - step(1.0, mod(floor(pixel.y), scan_spacing));
	COLOR = vec4(color * (1.0 - scan_strength * scanline), 1.0);
}
