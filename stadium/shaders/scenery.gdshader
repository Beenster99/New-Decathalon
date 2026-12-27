shader_type spatial;
// Hills and trees. Vertex colours carry the ground; haze takes over with distance so that the hills sit far away.

uniform vec3 haze : source_color = vec3(0.78, 0.80, 0.82);
uniform float haze_from = 180.0;
uniform float haze_to = 2600.0;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float lamps = 0.0;     // windows lit in the town
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float patches = texture(detail, world.xz * 0.004).a * 0.6 + texture(detail, world.xz * 0.03).a * 0.4;
	float far = pow(smoothstep(haze_from, haze_to, length(VERTEX)), 0.6);
	ALBEDO = COLOR.rgb * (0.6 + patches * 0.8) * (1.0 - far);
	EMISSION = haze * far * 0.8;
	EMISSION += vec3(1.0, 0.62, 0.28) * lamps * (1.0 - COLOR.a) * 2.2;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1 * (1.0 - far);
}
