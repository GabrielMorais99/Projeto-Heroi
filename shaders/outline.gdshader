shader_type spatial;
render_mode cull_front, unshaded;

global uniform float outline_scale;
global uniform float silhouette_mode;
instance uniform float highlight : instance_index(0) = 0.0;

uniform float outline_width : hint_range(0.0, 0.2) = 0.03;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void vertex() {
	// A extrusão no espaço da câmera mantém a largura em metros mesmo com escala no modelo.
	vec4 position = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	position.xyz += normalize(MODELVIEW_NORMAL_MATRIX * NORMAL) * outline_width * outline_scale;
	POSITION = PROJECTION_MATRIX * position;
}

void fragment() {
	ALBEDO = silhouette_mode > 0.5 && highlight >= 0.5 ? vec3(1.0) : outline_color.rgb;
}
