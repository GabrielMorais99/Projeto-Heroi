shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform vec4 sky_sample : source_color = vec4(0.62, 0.75, 0.82, 1.0);
uniform vec4 background_color : source_color = vec4(0.98, 0.85, 0.68, 1.0);
uniform float sky_tolerance : hint_range(0.0, 0.5) = 0.10;
uniform float min_saturation : hint_range(0.0, 1.0) = 0.48;
uniform float min_brightness : hint_range(0.0, 1.0) = 0.30;
uniform float accent_gain : hint_range(1.0, 3.0) = 1.3;

void fragment() {
	vec3 scene = texture(screen_texture, SCREEN_UV).rgb;
	float peak = max(max(scene.r, scene.g), scene.b);
	float chroma = peak - min(min(scene.r, scene.g), scene.b);
	float accent = step(min_saturation, chroma / max(peak, 0.001)) * step(min_brightness, peak);
	vec3 ink = accent * min(scene * accent_gain, vec3(1.0));
	// A cor de referência identifica o céu da arena sem consultar a profundidade.
	float sky = 1.0 - step(sky_tolerance, distance(scene, sky_sample.rgb));
	COLOR = vec4(mix(ink, background_color.rgb, sky), 1.0);
}
