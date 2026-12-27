shader_type spatial;
render_mode cull_disabled;
// Hair. Layers over the scalp: UV and UV2.x are the place on the head, UV2.y the height from 0 to 1. Locks have UV2.x below -90
// and UV along and around them. COLOR: r shade, g distance from the hairline, b length.
uniform vec3 hair : source_color = vec3(0.05, 0.035, 0.025);
uniform vec3 band : source_color = vec3(0.9, 0.2, 0.15);
uniform float curl = 0.0;              // 0 straight strands, 1 small coils
uniform float strands = 34.0;          // to a decimetre
uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 c = hair;
	float shade = COLOR.r;
	if (UV2.x > -90.0) {
		vec3 p = vec3(UV, UV2.x);
		float h = UV2.y;
		vec3 wave = vec3(sin(p.y * 9.0 + h * 5.0), sin(p.z * 9.0 + h * 5.0), sin(p.x * 9.0 + h * 4.0)) * curl * 0.05;
		vec3 g = (p + wave) * mix(strands, strands * 0.45, curl);
		vec3 cell = floor(g), f = fract(g);
		float best = 9.0, id = 0.0;
		for (int i = 0; i < 8; i++) {
			vec3 o = vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1)) + floor(f + 0.5) - 1.0;
			vec3 r = cell + o;
			vec3 at = o + 0.2 + 0.6 * vec3(hash(r), hash(r + 7.1), hash(r + 13.7));
			float d = distance(at, f);
			if (d < best) { best = d; id = hash(r + 3.3); }
		}
		float tall = mix(0.75, 1.0, id);
		float width = mix(0.9, 0.42, h / tall);
		if (h > tall || best > width) discard;
		c *= mix(0.75, 1.3, id);
		shade *= mix(0.55, 1.0, h);
	} else {
		float s = texture(grain, vec2(UV.y * 1.7, UV.x * 0.06)).r;
		c *= mix(0.45, 1.6, s);
		if (COLOR.a > 0.5 && COLOR.g < 0.01 && COLOR.b > 0.9) c = band;
	}
	ALBEDO = c * shade;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	ANISOTROPY = 0.4;
	RIM = 0.2;
	RIM_TINT = 0.8;
}
