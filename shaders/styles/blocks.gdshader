shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform vec4 shadow_color : source_color = vec4(0.22, 0.14, 0.35, 1.0);
uniform vec4 deep_color : source_color = vec4(0.43, 0.31, 0.60, 1.0);
uniform vec4 mid_color : source_color = vec4(0.73, 0.61, 0.91, 1.0);
uniform vec4 light_color : source_color = vec4(0.95, 0.93, 1.0, 1.0);
uniform vec4 joint_color : source_color = vec4(0.15, 0.10, 0.24, 1.0);
uniform vec4 grid_color : source_color = vec4(0.78, 0.66, 0.96, 1.0);
uniform float black_point : hint_range(0.0, 0.5) = 0.04;
uniform float white_point : hint_range(0.1, 1.0) = 0.54;
uniform float tint_amount : hint_range(0.0, 1.0) = 0.35;
uniform float block_size : hint_range(6.0, 64.0, 1.0) = 12.0;
uniform float stair_columns : hint_range(2.0, 12.0, 1.0) = 5.0;
uniform float stair_height : hint_range(0.0, 96.0, 1.0) = 12.0;
uniform float joint_width : hint_range(0.0, 2.0) = 0.0;
uniform float bevel_width : hint_range(1.0, 4.0) = 1.0;
uniform float bevel_strength : hint_range(0.0, 1.0) = 0.4;
uniform float grid_spacing : hint_range(2.0, 12.0, 1.0) = 8.0;
uniform float grid_width : hint_range(0.0, 3.0) = 1.0;
uniform float grid_strength : hint_range(0.0, 1.0) = 0.10;
uniform float jump_rate : hint_range(0.5, 6.0) = 2.0;
uniform float jump_count : hint_range(2.0, 4.0, 1.0) = 3.0;
uniform float jump_duration : hint_range(0.03, 0.5) = 0.12;
uniform float jump_height : hint_range(0.0, 1.0) = 0.5;

float noise_at(vec2 key) {
	vec3 p = fract(key.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 palette(float luma) {
	if (luma < 0.25) {
		return shadow_color.rgb;
	} else if (luma < 0.5) {
		return deep_color.rgb;
	} else if (luma < 0.75) {
		return mid_color.rgb;
	}
	return light_color.rgb;
}

void fragment() {
	vec2 pixel = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	float column = floor(pixel.x / block_size);
	float stair_shift = fract(column / stair_columns) * stair_height;
	float local_y = pixel.y - stair_shift;
	float row = floor(local_y / block_size);
	float display_y = local_y;
	bool open_slot = false;

	// Escolhe um bloco inteiro em cada faixa da tela. O salto cobre parte do vizinho de cima.
	float clock = TIME * jump_rate;
	float full_columns = floor(screen_size.x / block_size);
	if (fract(clock) / jump_rate < jump_duration && full_columns >= jump_count && column < full_columns) {
		float band = floor(column * jump_count / full_columns);
		float first_col = ceil(band * full_columns / jump_count);
		float next_col = ceil((band + 1.0) * full_columns / jump_count);
		float tick = floor(clock);
		float jump_col = first_col + floor(noise_at(vec2(band, tick)) * (next_col - first_col));
		if (column == jump_col) {
			float first_row = ceil(jump_height - stair_shift / block_size);
			float next_row = floor((screen_size.y - stair_shift) / block_size);
			if (next_row > first_row) {
				float jump_row = first_row + floor(noise_at(vec2(tick, band + 19.0)) * (next_row - first_row));
				float lifted_y = local_y + block_size * jump_height;
				if (floor(lifted_y / block_size) == jump_row) {
					row = jump_row;
					display_y = lifted_y;
				} else {
					open_slot = row == jump_row;
				}
			}
		}
	}

	vec2 center = (vec2(column, row) + 0.5) * block_size + vec2(0.0, stair_shift);
	vec3 sample_color = texture(screen_texture, center * SCREEN_PIXEL_SIZE).rgb;
	float luma = smoothstep(black_point, white_point, dot(sample_color, vec3(0.2126, 0.7152, 0.0722)));
	vec3 color = mix(palette(luma), sample_color, tint_amount);
	vec2 local = mod(vec2(pixel.x, display_y), block_size);
	float top_left = min(local.x, local.y);
	float bottom_right = block_size - max(local.x, local.y);
	// Relevo forte nos blocos claros e quase nenhum nos escuros: o chão de noite fica liso e
	// os prédios, letreiros e personagens saltam como peças de maquete.
	float bevel = bevel_strength * mix(0.15, 1.0, luma);
	if (open_slot || bottom_right < joint_width) {
		color = joint_color.rgb;
	} else if (bottom_right < joint_width + bevel_width) {
		color = mix(color, joint_color.rgb, bevel);
	} else if (top_left < bevel_width) {
		color = mix(color, light_color.rgb, bevel);
	}

	vec2 grid = mod(pixel, block_size * grid_spacing);
	color = mix(color, grid_color.rgb, grid_strength * (1.0 - step(grid_width, min(grid.x, grid.y))));
	COLOR = vec4(color, 1.0);
}
