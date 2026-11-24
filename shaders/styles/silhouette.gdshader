shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform vec4 sky_sample : source_color = vec4(0.62, 0.75, 0.82, 1.0);
uniform vec4 background_color : source_color = vec4(0.98, 0.85, 0.68, 1.0);
uniform float sky_tolerance : hint_range(0.0, 0.5) = 0.10;

void fragment() {
	vec3 scene = texture(screen_texture, SCREEN_UV).rgb;
	// A cor de referência identifica o céu da arena sem consultar a profundidade.
	float sky = 1.0 - step(sky_tolerance, distance(scene, sky_sample.rgb));
	COLOR = vec4(mix(scene, background_color.rgb, sky), 1.0);
}
