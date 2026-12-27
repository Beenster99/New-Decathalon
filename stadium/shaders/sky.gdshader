shader_type sky;
// A clear late afternoon with drifting banks of cloud. Colours come from the light that stadium.gd sets.

uniform vec3 top : source_color = vec3(0.10, 0.34, 0.68);
uniform vec3 horizon : source_color = vec3(0.74, 0.84, 0.90);
uniform vec3 below : source_color = vec3(0.35, 0.36, 0.34);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.66, 0.74);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.80, 0.55);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.27;
uniform float stars : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

float clouds(vec2 p) {
	float n = texture(detail, p * 0.11).a * 0.55 + texture(detail, p * 0.29 + 0.3).a * 0.28 + texture(detail, p * 0.83 + 0.7).a * 0.17;
	return smoothstep(0.86 - cloud_cover * 0.72, 1.10 - cloud_cover * 0.72, n * 1.25);
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 colour = mix(horizon, top, pow(up, 0.42));
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, -1.0, 0.0);
	float near_sun = max(dot(d, sun), 0.0);
	colour += sun_glow * (pow(near_sun, 6.0) * 0.18 + pow(near_sun, 90.0) * 0.5);
	if (d.y > 0.0) {
		vec2 p = d.xz / (d.y + 0.16);
		float c = clouds(p);
		float thick = clouds(p + sun.xz * 0.12);
		vec3 body = mix(cloud_lit, cloud_shade, clamp(thick * 0.75 + (1.0 - up) * 0.1, 0.0, 1.0));
		body += sun_glow * pow(near_sun, 12.0) * 0.3;
		colour = mix(colour, mix(horizon, body, smoothstep(0.02, 0.22, d.y)), c * smoothstep(0.015, 0.14, d.y) * 0.9);
		if (stars > 0.0) {
			vec2 cell = floor(d.xz / (d.y + 0.4) * 160.0);
			float s = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
			colour += vec3(0.7, 0.75, 0.9) * step(0.9975, s) * stars * (1.0 - c) * smoothstep(0.1, 0.5, d.y) * fract(s * 7919.0);
		}
		if (!AT_CUBEMAP_PASS) {
			colour += LIGHT0_COLOR * LIGHT0_ENERGY * smoothstep(0.99985, 0.99994, near_sun) * 6.0 * (1.0 - c);
		}
	} else {
		colour = mix(horizon, below, smoothstep(0.0, 0.12, -d.y));
	}
	COLOR = colour;
}
