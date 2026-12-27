shader_type spatial;
render_mode cull_disabled;
// UV2.y says which: 0 eyeball (UV is the place on it in decimetres), 1 lashes, 2 teeth, 3 tongue.
uniform vec3 iris : source_color = vec3(0.16, 0.08, 0.04);
uniform vec3 hair : source_color = vec3(0.05, 0.035, 0.025);

void fragment() {
	int part = int(UV2.y + 0.5);
	vec3 c;
	ROUGHNESS = 0.5;
	if (part == 0) {
		float r = length(UV - vec2(0.004, 0.0));
		float a = atan(UV.y, UV.x);
		float w = fwidth(r) + 0.002;
		vec3 ring = iris * mix(1.7, 0.45, smoothstep(0.025, 0.066, r)) * (0.85 + 0.25 * sin(a * 23.0) * sin(a * 9.0 + 1.0));
		c = mix(vec3(0.84, 0.8, 0.77), vec3(0.75, 0.5, 0.45), smoothstep(0.08, 0.16, r) * 0.5);
		c = UV2.x > 0.0 ? mix(ring, c, smoothstep(0.064 - w, 0.064 + w, r)) : c;
		c = UV2.x > 0.0 ? mix(vec3(0.004), c, smoothstep(0.026 - w, 0.026 + w, r)) : c;
		ROUGHNESS = 0.06;
		SPECULAR = 0.6;
		c *= 0.92;
	} else if (part == 1) {
		c = hair * 0.3;
	} else if (part == 2) {
		c = vec3(0.82, 0.78, 0.7);
		ROUGHNESS = 0.25;
	} else {
		c = vec3(0.5, 0.2, 0.19);
	}
	ALBEDO = c;
}
