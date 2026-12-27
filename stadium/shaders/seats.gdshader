shader_type spatial;
render_mode cull_disabled;
// One strip along each row. UV.x is metres along the row, UV.y 0 at the front edge to 1 at the top of the backrest,
// UV2.x metres from the nearest stairs, UV2.y a number for the block. COLOR.a is how open the place is to the sky.

const float SEAT = 0.55;

uniform vec3 colour_a : source_color = vec3(0.07, 0.30, 0.38);
uniform vec3 colour_b : source_color = vec3(0.88, 0.42, 0.26);
uniform vec3 colour_c : source_color = vec3(0.93, 0.85, 0.70);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55);
}

void fragment() {
	float n = floor(UV.x / SEAT);
	float across = abs(fract(UV.x / SEAT) - 0.5);
	float w = fwidth(UV.x / SEAT);
	float gap = smoothstep(0.43 - w * 0.5, 0.43 + w * 0.5, across) * clamp(0.5 / max(w, 0.001), 0.0, 1.0);
	// A pattern that drifts from deep teal at the front to coral and sand at the back.
	float r = hash(vec2(n, COLOR.r * 97.0));
	float height = COLOR.g + (r - 0.5) * 0.55;
	vec3 colour = height < 0.55 ? colour_a : (height < 0.86 ? colour_b : colour_c);
	colour = mix(colour, mix(mix(colour_a, colour_b, smoothstep(0.4, 0.75, COLOR.g)), colour_c, smoothstep(0.8, 1.0, COLOR.g)), clamp(w * 1.2 - 0.2, 0.0, 1.0));
	colour *= 1.0 - gap * 0.75;
	float stairs = 1.0 - step(0.62, UV2.x);
	if (stairs > 0.5) {
		discard;
	}
	ALBEDO = colour * mix(0.55, 1.0, UV.y);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.55;
}
