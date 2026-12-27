shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Netting. UV in metres. Far away the cords blend into an even haze instead of flickering.

uniform vec3 cord : source_color = vec3(0.90, 0.92, 0.92);
uniform float mesh_m = 0.10;
uniform float cord_m = 0.007;

float cords(float d) {
	float w = max(fwidth(d), 1e-5);
	float across = abs(fract(d / mesh_m) - 0.5) * mesh_m;
	return clamp((cord_m * 0.5 - (mesh_m * 0.5 - across)) / w + 0.5, 0.0, 1.0) * clamp(cord_m / w * 1.5, 0.0, 1.0) + smoothstep(0.02, 0.08, w) * cord_m / mesh_m;
}

void fragment() {
	ALBEDO = cord;
	ALPHA = clamp(cords(UV.x + UV.y) + cords(UV.x - UV.y), 0.0, 1.0) * 0.85;
	ROUGHNESS = 0.9;
}
