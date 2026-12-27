shader_type spatial;
render_mode cull_disabled;
// A flag on a stick. UV.x runs from the stick to the loose end. COLOR and INSTANCE_CUSTOM hold two colours and a
// private number in INSTANCE_CUSTOM.w; above 1 it is a flag on a pole, which only the wind moves.

uniform float excitement = 0.0;
uniform float clock = 0.0;
varying flat vec3 one;
varying flat vec3 two;
varying flat float design;

void vertex() {
	float own = fract(INSTANCE_CUSTOM.w);
	float held = INSTANCE_CUSTOM.w < 1.0 ? 1.0 : 0.0;
	float cloth = UV2.x;
	float t = clock * (4.0 + own) + own * 60.0;
	VERTEX.z += cloth * UV.x * (0.16 * sin(UV.x * 5.0 - t * 1.6) + 0.05 * sin(UV.x * 11.0 + VERTEX.y * 3.0 - t * 2.3));
	VERTEX.y += cloth * UV.x * UV.x * (-0.10 + 0.05 * sin(t));
	// Supporters swing theirs from the bottom of the stick.
	float swing = held * (0.18 + 0.55 * excitement) * sin(clock * (1.5 + own * 1.5 + 2.0 * excitement) + own * 40.0);
	float c = cos(swing);
	float s = sin(swing);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy;
	VERTEX.y -= held * (1.0 - smoothstep(0.0, 0.5, excitement + own * 0.35)) * 0.45;
	one = COLOR.rgb;
	two = INSTANCE_CUSTOM.rgb;
	design = floor(own * 4.0);
}

void fragment() {
	vec2 p = UV;
	float pick = design < 0.5 ? step(p.x * 0.6 + p.y, 0.8) : (design < 1.5 ? step(0.5, fract((p.x + p.y * 0.5) * 2.0))
		: (design < 2.5 ? step(length((p - 0.5) * vec2(1.5, 1.0)), 0.27) : step(abs(p.y - 0.5 - 0.2 * sin(p.x * 6.3)), 0.14)));
	ALBEDO = UV2.x > 0.5 ? mix(one, two, pick) : vec3(0.75);
	BACKLIGHT = ALBEDO * 0.4 * UV2.x;
	ROUGHNESS = 0.8;
}
