shader_type sky;

global uniform float silhouette_mode;

uniform vec4 sky_top : source_color;
uniform vec4 sky_middle : source_color;
uniform vec4 sky_horizon : source_color;
uniform vec4 cloud_base : source_color;
uniform vec4 cloud_rim : source_color;
uniform vec4 moon_color : source_color;
uniform float moon_radius;
uniform float moon_halo;
uniform float star_density;
uniform float star_brightness;
uniform vec4 paper_color : source_color = vec4(0.70, 0.67, 1.0, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float smooth_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float bottom = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), local.x);
	float top = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), local.x);
	return mix(bottom, top, local.y);
}

float cloud_shape(vec2 p) {
	return smooth_noise(p) * 0.65 + smooth_noise(p * 2.1 + 17.0) * 0.35;
}

float stars(vec2 uv, float height, float time) {
	vec2 grid = uv * vec2(300.0, 150.0);
	vec2 cell = floor(grid);
	float seed = hash(cell);
	vec2 center = vec2(hash(cell + 23.0), hash(cell + 57.0)) * 0.55 + 0.225;
	float radius = mix(0.07, 0.16, hash(cell + 17.0));
	float point = 1.0 - smoothstep(radius * 0.35, radius, length(fract(grid) - center));
	float flicker = mix(1.0, 0.72 + 0.28 * sin(time * 1.3 + seed * 239.0), step(0.65, hash(cell + 41.0)));
	return point * flicker * step(1.0 - star_density, seed)
			* smoothstep(0.22, 0.40, height) * (1.0 - smoothstep(0.97, 1.0, height));
}

void sky() {
	if (silhouette_mode > 0.5) {
		COLOR = paper_color.rgb;
	} else {
		float height = EYEDIR.y;
		vec3 color = mix(sky_horizon.rgb, sky_middle.rgb, smoothstep(0.0, 0.32, height));
		color = mix(color, sky_top.rgb, smoothstep(0.22, 0.92, height));

		if (!AT_CUBEMAP_PASS && height > 0.0) {
			color = mix(color, moon_color.rgb, star_brightness * stars(SKY_COORDS, height, TIME));
			if (LIGHT0_ENABLED) {
				float moon_distance = distance(EYEDIR, LIGHT0_DIRECTION);
				float disk = 1.0 - smoothstep(moon_radius * 0.96, moon_radius * 1.04, moon_distance);
				float halo = 1.0 - smoothstep(moon_radius, moon_radius * 4.0, moon_distance);
				color = mix(color, moon_color.rgb, max(disk, halo * moon_halo));
			}

			// Nuvens num "teto" plano visto em perspectiva: faixas largas, esticadas num
			// eixo, com recorte limpo e uma segunda cor numa das bordas.
			vec2 plane = EYEDIR.xz / (height + 0.12);
			vec2 cloud_pos = plane * vec2(1.1, 3.2) + vec2(TIME * 0.03, TIME * 0.008);
			float cloud = smoothstep(0.56, 0.59, cloud_shape(cloud_pos));
			float rim = cloud * (1.0 - smoothstep(0.56, 0.59, cloud_shape(cloud_pos + vec2(0.0, 0.22))));
			float cloud_zone = smoothstep(0.02, 0.10, height) * (1.0 - smoothstep(0.80, 0.97, height));
			color = mix(color, mix(cloud_base.rgb, cloud_rim.rgb, rim), cloud * cloud_zone);
		}
		COLOR = color;
	}
}
