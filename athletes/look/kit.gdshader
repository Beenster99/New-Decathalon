shader_type spatial;
// Kit and shoes. UV2.y says which: 0 top, 1 shorts, 2 socks, 3 shoes. For cloth, UV is the place on the body in decimetres
// and UV2.x the depth, front above 0. For shoes UV is along the foot and around it.
uniform vec3 kit : source_color = vec3(0.95, 0.35, 0.16);
uniform vec3 trim : source_color = vec3(1.0);
uniform vec3 third : source_color = vec3(0.1);
uniform vec3 shoe : source_color = vec3(0.9, 0.95, 0.2);
uniform vec3 shoe_trim : source_color = vec3(0.08);
uniform vec3 shorts : source_color = vec3(0.1);
uniform int pattern = 0;               // 0 side panels, 1 sash, 2 chest band, 3 hoops, 4 halves, 5 chevron, 6 pinstripe, 7 shoulders, 8 fade
uniform sampler2D bib : hint_default_transparent, source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D badge : hint_default_transparent, source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float bib_shown = 0.0;
uniform vec4 bib_front = vec4(0.0, 3.55, 1.35, 0.95);   // middle, then size
uniform vec4 bib_back = vec4(0.0, 3.75, 1.35, 0.95);
uniform vec4 badge_at = vec4(0.42, 4.55, 0.42, 0.28);
uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;

float band(float x, float a, float b) {
	float w = max(fwidth(x), 1e-4);
	return smoothstep(a - w, a + w, x) * (1.0 - smoothstep(b - w, b + w, x));
}

vec4 stuck(sampler2D what, vec2 p, vec4 place, float way) {
	vec2 q = (p - place.xy) / place.zw * vec2(way, -1.0) + 0.5;
	vec4 c = texture(what, q);
	return (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(1.0)))) ? c : vec4(0.0);
}

void fragment() {
	int part = int(UV2.y + 0.5);
	vec2 p = UV;
	float side = abs(p.x);
	bool front = UV2.x > 0.25;
	float weave = texture(grain, p * 2.6).r;
	vec3 c = kit;
	float rough = 0.72;
	if (part == 0) {
		float m = 0.0;
		if (pattern == 0) m = band(abs(UV2.x - 0.38), -1.0, 0.36) * step(0.7, side);
		else if (pattern == 1) m = band(p.x * 0.85 + p.y - 3.4, -0.32, 0.32);
		else if (pattern == 2) m = band(p.y, 4.05, 4.75);
		else if (pattern == 3) m = band(fract(p.y * 1.1), 0.5, 1.0);
		else if (pattern == 4) m = band(p.x, 0.0, 9.0);
		else if (pattern == 5) m = band(p.y - side * 0.7, 3.35, 3.8);
		else if (pattern == 6) m = band(fract(p.x * 2.6 + 0.5), 0.42, 0.58);
		else if (pattern == 7) m = band(p.y + side * 0.25, 5.0, 9.0);
		else if (pattern == 8) m = smoothstep(4.6, 1.2, p.y + (texture(grain, p * 0.35).r - 0.5) * 1.6);
		c = mix(c, trim, m);
		c = mix(c, third, 1.0 - smoothstep(0.52, 0.62, COLOR.g));
		if (front) {
			vec4 mark = stuck(badge, p, badge_at, -1.0);
			c = mix(c, mark.rgb, mark.a);
		}
		vec4 paper = front ? stuck(bib, p, bib_front, -1.0) : stuck(bib, p, bib_back, 1.0);
		c = mix(c, paper.rgb, paper.a * bib_shown);
		rough = mix(rough, 0.55, paper.a * bib_shown);
	} else if (part == 1) {
		c = mix(shorts, trim, band(abs(UV2.x - 0.22), -1.0, 0.27) * step(1.0, side));
		c = mix(c, trim, (1.0 - smoothstep(0.4, 0.5, COLOR.g)) * step(p.y, 0.8));
	} else if (part == 2) {
		c = mix(vec3(0.92), trim, band(p.y, -7.05, -6.95));
	} else {
		float around = abs(UV.y);
		c = mix(shoe, shoe_trim, band(UV.x - around * 0.35, 0.12, 0.17) + band(UV.x - around * 0.35, 0.22, 0.27));
		// laces
		float lace = band(UV.x, 0.42, 0.72) * smoothstep(0.86, 0.9, around);
		c = mix(c, mix(shoe_trim, vec3(0.95), band(fract(UV.x * 26.0), 0.3, 0.7)), lace);
		c = mix(c, vec3(0.93), band(around, 0.3, 0.42));
		c = mix(c, shoe_trim, 1.0 - step(0.3, around));
		c = mix(c, vec3(0.03), smoothstep(0.965, 0.98, around) * band(UV.x, -1.0, 0.44));
		rough = 0.5;
	}
	if (!FRONT_FACING) c *= 0.4;
	ALBEDO = c * mix(0.9, 1.04, weave) * mix(0.5, 1.0, smoothstep(0.0, 0.8, COLOR.r));
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	RIM = part < 2 ? 0.25 : 0.0;
	RIM_TINT = 0.7;
	AO = mix(0.4, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.2;
}
