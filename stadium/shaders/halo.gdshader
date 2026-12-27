shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The glare round a bank of floodlights. Always faces the viewer, and is strongest when the lamps point their way.

uniform float strength = 0.0;
uniform float size = 5.5;

varying float facing;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 way = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	facing = smoothstep(-0.1, 0.9, dot(way, normalize(-centre)));
	vec2 corner = UV * 2.0 - 1.0;
	centre.xy += corner * size * strength;
	POSITION = PROJECTION_MATRIX * vec4(centre, 1.0);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float core = pow(max(1.0 - r, 0.0), 3.0);
	float ray = pow(max(1.0 - abs(d.y) * 9.0, 0.0), 2.0) * pow(max(1.0 - abs(d.x), 0.0), 2.0);
	ALBEDO = vec3(0.80, 0.90, 1.0) * (core * 0.5 + ray * 0.28) * facing * strength;
}
