shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform int levels = 5;
uniform float saturation = 1.25;

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
	vec3 saturated = clamp(mix(vec3(luminance), color, saturation), 0.0, 1.0);
	float steps = float(max(levels - 1, 1));
	COLOR = vec4(round(saturated * steps) / steps, 1.0);
}
