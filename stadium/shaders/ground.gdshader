shader_type spatial;
// The whole floor of the arena in one surface. Every line is worked out from TrackPlan's numbers, which stadium.gd
// passes in, and is softened by exactly one pixel, so lines stay clean at any distance.

const int MOST_LINES = 24;

uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable; // rubber, grass, sand, broad patches
uniform vec4 middle;        // x of the middle line, z of the finish, z of the south bend, bend radius
uniform vec4 lanes;         // count, width, line width, wall radius
uniform vec2 chute;         // z of the surface's two ends
uniform vec4 track_lines[MOST_LINES]; // from (x, z) to (x, z)
uniform int track_line_count = 0;
uniform vec4 long_jump;     // x, z of the line, half runway width, runway length
uniform vec4 vault;
uniform vec2 high_jump;    // x, z below the middle of the bar
uniform vec4 sand;          // smallest x and z, largest x and z
uniform vec4 javelin;       // x, z of the arc's middle, half runway width, runway length
uniform float javelin_arc = 8.0;
uniform vec4 shot;          // x, z, radius, half angle of the sector
uniform vec4 discus;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

uniform vec3 track_colour : source_color = vec3(0.10, 0.36, 0.50);
uniform vec3 apron_colour : source_color = vec3(0.16, 0.50, 0.56);
uniform vec3 surround_colour : source_color = vec3(0.13, 0.20, 0.30);
uniform vec3 runway_colour : source_color = vec3(0.86, 0.42, 0.27);
uniform vec3 grass_light : source_color = vec3(0.36, 0.52, 0.20);
uniform vec3 grass_dark : source_color = vec3(0.25, 0.42, 0.16);
uniform vec3 sand_colour : source_color = vec3(0.84, 0.73, 0.55);
uniform vec3 line_colour : source_color = vec3(0.95, 0.95, 0.93);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How much of this pixel lies where d is between low and high.
float band(float d, float low, float high) {
	float w = max(length(vec2(dFdx(d), dFdy(d))), 1e-5);
	return clamp((d - low) / w + 0.5, 0.0, 1.0) - clamp((d - high) / w + 0.5, 0.0, 1.0);
}

float over(float d) {
	return clamp(d / max(length(vec2(dFdx(d), dFdy(d))), 1e-5) + 0.5, 0.0, 1.0);
}

float box(vec2 p, vec2 low, vec2 high) {
	return band(p.x, low.x, high.x) * band(p.y, low.y, high.y);
}

// White edges of a runway that runs from z = 0 back to z = length.
float edges(vec2 p, float half_width, float len) {
	return band(p.y, 0.0, len) * max(band(abs(p.x), half_width, half_width + lanes.z), 0.0);
}

void fragment() {
	vec2 p = world.xz;
	vec4 near = texture(detail, p * 0.5);
	vec4 fine = texture(detail, p * 1.7);
	vec4 far = texture(detail, p * 0.021);
	float along = p.y - clamp(p.y, middle.y, middle.z);
	float out_d = length(vec2(p.x - middle.x, along));      // from the middle line of the infield
	float outer = middle.w + lanes.x * lanes.y;
	float on_straight_x = p.x - (middle.x + middle.w);      // from the kerb of the home straight

	// Grass, mown in stripes across the infield.
	float stripe = smoothstep(-0.12, 0.12, sin(p.y * PI / 5.274));
	vec3 grass = mix(grass_dark, grass_light, stripe * 0.75 + (far.a - 0.5) * 0.9) * (0.45 + near.g * 1.15);
	float rough_grass = 0.9;

	vec3 rubber = vec3(0.74 + fine.r * 0.52) * (0.93 + far.a * 0.14);
	vec3 colour = grass;
	float roughness = rough_grass;
	float is_rubber = 0.0;

	// Bends inside the track.
	float apron = over(max(middle.y - p.y, p.y - middle.z)) * step(out_d, middle.w + 0.2);
	colour = mix(colour, apron_colour * rubber, apron);
	// A darker fan where high jumpers run up.
	vec2 hj = p - high_jump;
	float hj_r = length(hj * vec2(1.0, 1.0));
	float fan = over(20.5 - hj_r) * over(hj.y + 0.6) * apron;
	colour = mix(colour, track_colour * rubber, fan);
	is_rubber = max(is_rubber, apron);
	// Surround, then track over it.
	float surround = over(out_d - middle.w);
	colour = mix(colour, surround_colour * rubber, surround);
	is_rubber = max(is_rubber, surround);
	float lane_d = out_d - middle.w;
	float width = lanes.x * lanes.y;
	float oval = band(lane_d, 0.0, width + lanes.z);
	float straight = box(vec2(on_straight_x, p.y), vec2(0.0, chute.y), vec2(width + lanes.z, chute.x));
	float track = max(oval, straight);
	// Lanes take turns to be a shade lighter.
	float lane = max(straight, 0.0) > 0.5 && p.y > middle.z || (straight > 0.5 && p.y < middle.y && oval < 0.5) ? on_straight_x : lane_d;
	float shade = 0.94 + 0.12 * step(1.0, mod(lane / lanes.y, 2.0));
	// Rubber is worn and dusty along the middle of each lane.
	float worn = smoothstep(0.5, 0.0, abs(fract(lane / lanes.y) - 0.5)) * 0.03;
	colour = mix(colour, (track_colour * shade + worn) * rubber, track);

	// Runways.
	vec2 lj = p - long_jump.xy;
	vec2 pv = p - vault.xy;
	vec2 jt = p - javelin.xy;
	float jt_z = jt.y + (sqrt(max(javelin_arc * javelin_arc - jt.x * jt.x, 0.0)) - javelin_arc); // 0 along the arc
	float runway = max(box(lj, vec2(-long_jump.z, -abs(sand.w - long_jump.y)), vec2(long_jump.z, long_jump.w)),
			box(pv, vec2(-vault.z, 0.0), vec2(vault.z, vault.w)));
	float throwing = band(jt.x, -javelin.z, javelin.z) * band(jt_z, 0.0, 100.0) * band(jt.y, -10.0, javelin.w);
	runway = max(runway, throwing);
	colour = mix(colour, runway_colour * rubber, runway);
	is_rubber = max(is_rubber, runway);

	// The shot lands on fine cinder.
	vec2 sp = p - shot.xy;
	float sr = length(sp);
	float cinder = band(sr, 2.2, 25.0) * step(sp.y, 0.0) * over((shot.w - abs(atan(sp.x, -sp.y))) * sr) * over(middle.z - p.y);
	colour = mix(colour, vec3(0.30, 0.22, 0.17) * (0.7 + near.b * 0.7), cinder);
	roughness = mix(roughness, 0.95, cinder);

	// Sand with a rim.
	float rim = box(p, sand.xy - 0.12, sand.zw + 0.12);
	colour = mix(colour, vec3(0.80), rim);
	float in_sand = box(p, sand.xy, sand.zw);
	float dunes = texture(detail, p * 0.11).b;
	colour = mix(colour, sand_colour * (0.62 + near.b * 0.45 + dunes * 0.3), in_sand);

	// Concrete circles.
	vec2 dp = p - discus.xy;
	float dr = length(dp);
	float pad = max(over(2.3 - max(abs(sp.x), abs(sp.y))), over(2.6 - max(abs(dp.x), abs(dp.y))));
	colour = mix(colour, vec3(0.50, 0.50, 0.49) * (0.86 + far.a * 0.3), pad);
	float circles = max(over(shot.z - sr), over(discus.z - dr));
	colour = mix(colour, vec3(0.60, 0.60, 0.58) * (0.8 + texture(detail, p * 0.2).a * 0.4), circles);
	is_rubber = max(is_rubber * (1.0 - max(max(pad, in_sand), cinder)), 0.0);

	// White lines.
	float white = 0.0;
	white += track * max(band(abs(mod(lane + lanes.y * 0.5, lanes.y) - lanes.y * 0.5 - lanes.z * 0.5), -1.0, lanes.z * 0.5), 0.0);
	if (track > 0.0) {
		for (int i = 0; i < track_line_count; i++) {
			vec2 a = track_lines[i].xy;
			vec2 b = track_lines[i].zw;
			vec2 dir = normalize(b - a);
			vec2 q = p - a;
			white = max(white, band(dot(q, vec2(-dir.y, dir.x)), 0.0, lanes.z) * band(dot(q, dir), 0.0, distance(a, b)));
		}
	}
	white = max(white, band(hj_r, 20.5, 20.55) * over(hj.y + 0.6) * apron);
	white = max(white, edges(lj, long_jump.z, long_jump.w));
	white = max(white, edges(pv, vault.z, vault.w));
	white = max(white, edges(jt, javelin.z, javelin.w));
	white = max(white, band(jt_z, 0.0, 0.07) * band(jt.x, -javelin.z - 0.75, javelin.z + 0.75));
	white = max(white, band(sr, shot.z, shot.z + 0.06));
	white = max(white, band(dr, discus.z, discus.z + 0.06));
	white = max(white, band(abs(sp.y), -1.0, 0.025) * band(abs(sp.x), shot.z, shot.z + 0.75));
	white = max(white, band(abs(dp.y), -1.0, 0.025) * band(abs(dp.x), discus.z, discus.z + 0.75));
	white = clamp(white, 0.0, 1.0);
	colour = mix(colour, line_colour * (0.86 + fine.r * 0.2), white * 0.96);

	// The long jump board.
	float board = box(lj, vec2(-long_jump.z, 0.0), vec2(long_jump.z, 0.2));
	colour = mix(colour, vec3(0.93), board);
	float edge = box(lj, vec2(-long_jump.z, -0.1), vec2(long_jump.z, 0.0));
	colour = mix(colour, vec3(0.75, 0.06, 0.05), edge);

	// Small bumps, only where they are close enough to see.
	float close = 1.0 - smoothstep(4.0, 26.0, length(VERTEX));
	if (close > 0.0) {
		float e = 0.004;
		vec4 pick = vec4(is_rubber, (1.0 - is_rubber) * (1.0 - clamp(in_sand + cinder + pad, 0.0, 1.0)), clamp(in_sand + cinder, 0.0, 1.0), 0.0);
		float s = mix(0.5, 1.7, is_rubber);
		float h0 = dot(texture(detail, p * s), pick);
		float hx = dot(texture(detail, (p + vec2(e, 0.0)) * s), pick);
		float hz = dot(texture(detail, (p + vec2(0.0, e)) * s), pick);
		float strength = (0.0016 * is_rubber + 0.0035 * pick.y + 0.004 * pick.z) * close;
		vec3 bumped = normalize(vec3((h0 - hx) / e * strength, 1.0, (h0 - hz) / e * strength));
		NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	}
	float puddles = smoothstep(0.50, 0.85, far.a * 0.7 + texture(detail, p * 0.13).a * 0.3) * is_rubber;
	colour *= mix(1.0, 0.62, wetness * max(is_rubber, 0.5));
	ALBEDO = colour;
	ROUGHNESS = mix(mix(roughness, 0.82, is_rubber), mix(0.42, 0.14, puddles), wetness * is_rubber);
	SPECULAR = mix(0.25, 0.4, is_rubber);
	if (box(p, vault.xy - vec2(0.3, 0.0), vault.xy + vec2(0.3, 1.0)) > 0.5) {
		discard;    // the vault box is a hole
	}
}
