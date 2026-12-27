shader_type canvas_item;
// Draws one athlete in flat colour and ink. The meshes made by figure.gd are not pictures but recipes: a limb's vertices say how far
// along the limb and how far across it they lie, and the joints for this frame arrive as uniforms. So a limb bends as one smooth shape.
//
// Limbs: VERTEX (along, counted in joints; across, -1 to 1), UV (metres past the end, part), CUSTOM0 (half width sideways, to the front,
// to the back, ink), CUSTOM1 (ink direction across, along, share of full ink).
// Head: VERTEX the place seen from the front, CUSTOM0 from the side and from behind, CUSTOM1 what a smile, an open mouth and a blink move.

const int JOINTS = 42;
uniform vec4 joint_at[JOINTS];      // place in pixels, how far away its right and its front point
uniform vec4 joint_axes[JOINTS];    // its right and its front, in pixels a metre
uniform vec4 colours[16];
uniform float metre = 110.0;        // pixels
uniform float real_metre = 110.0;   // the same in pixels of the window, for lines drawn inside a shape
uniform vec4 head_at;               // place in pixels, up in pixels for one head height
uniform vec4 head_view = vec4(0.0, 1.0, 0.0, 1.0);    // shares of front, side and back; -1 to face left
uniform vec3 mood;                  // smile, open mouth, closed eyes
uniform int pattern = 0;
uniform int cut = 0;                // 0 singlet, 1 racer back, 2 short top, 3 sleeves
uniform float has_print = 0.0;
uniform sampler2D print_map : filter_linear_mipmap;
uniform sampler2D flag_map : filter_linear_mipmap;
uniform float flag_wide = 1.5;

const bool BENDS[JOINTS] = {false, true, true, false, false, false, false, true, false, false, true, false, false, true, false, false, true, false,
	false, true, false, false, true, false, false, true, false, false, true, false, false, true, true, false, false, false, false, false, false, false, false, false};
const float ROUND = 0.2;
const vec2 SUNWARD = vec2(0.62, -0.78);

varying flat float part;
varying flat float tone;
varying vec2 spot;          // along, across; or the place on the head
varying vec2 middle;        // sine and cosine of the angle round the limb that lies on its edge
varying vec2 nearer;        // which way round is towards us
varying float lit;
varying vec2 breadth;       // pixels from the middle of the limb, and to its edge: dividing them for each pixel keeps drawn lines smooth
varying vec2 from_head;     // in head heights, for the shadow under the chin

void vertex() {
	part = UV.y;
	tone = COLOR.r;
	if (UV.y > 9.5) {          // the head
		vec2 at = VERTEX * head_view.x + CUSTOM0.xy * head_view.y + CUSTOM0.zw * head_view.z;
		at.y += dot(CUSTOM1.xyz, mood);
		spot = at;
		vec2 up = head_at.zw;
		vec2 right = vec2(-up.y, up.x) * head_view.w;
		lit = 0.0;
		breadth = vec2(0.0, 1.0);
		from_head = vec2(0.0);
		middle = vec2(dot(SUNWARD, normalize(right)), dot(SUNWARD, normalize(up)));
		nearer = vec2(0.0);
		VERTEX = head_at.xy + right * at.x + up * at.y;
	} else {
		int i = int(floor(VERTEX.x));
		float t = VERTEX.x - float(i);
		vec2 a = joint_at[i].xy;
		vec2 b = joint_at[i + 1].xy;
		vec2 at = mix(a, b, t);
		vec2 way = b - a;
		int turn = t > 1.0 - ROUND && BENDS[i + 1] ? i + 1 : (t < ROUND && BENDS[i] ? i : -1);
		if (turn >= 0) {
			vec2 before = mix(joint_at[turn].xy, joint_at[turn - 1].xy, ROUND);
			vec2 after = mix(joint_at[turn].xy, joint_at[turn + 1].xy, ROUND);
			float s = turn == i ? 0.5 + t / ROUND * 0.5 : (t - 1.0 + ROUND) / ROUND * 0.5;
			vec2 one = mix(before, joint_at[turn].xy, s);
			vec2 two = mix(joint_at[turn].xy, after, s);
			at = mix(one, two, s);
			way = two - one;
		}
		way = normalize(way + vec2(0.0, 0.02));
		vec2 side = vec2(-way.y, way.x);
		float share = BENDS[i + 1] ? smoothstep(0.7, 1.0, t) : 0.0;
		vec4 axes = mix(joint_axes[i], joint_axes[i + 1], share);
		vec2 far = mix(joint_at[i].zw, joint_at[i + 1].zw, share);
		float across = dot(axes.xy, side);
		float ahead = dot(axes.zw, side);
		float deep = ahead * VERTEX.y > 0.0 ? CUSTOM0.y : CUSTOM0.z;
		float wide = length(vec2(CUSTOM0.x * across, deep * ahead));
		float even = (CUSTOM0.y + CUSTOM0.z) * 0.5;
		middle = vec2(CUSTOM0.x * across, even * ahead);
		middle /= max(length(middle), 0.0001);
		nearer = vec2(CUSTOM0.x * far.x, even * far.y);
		if (UV.y == 4.0) {      // of a shoe pointing at us we see the top
			nearer.y -= 0.3 * even;
		}
		lit = dot(side, SUNWARD);
		spot = VERTEX;
		breadth = vec2(VERTEX.y * wide, wide);
		from_head = at + side * VERTEX.y * wide - head_at.xy;
		VERTEX = at + side * (VERTEX.y * wide + CUSTOM1.x * CUSTOM0.w * metre) + way * (UV.x + CUSTOM1.y * CUSTOM0.w) * metre;
	}
}

vec3 paint(int i) {
	return colours[i].rgb;
}

float edge(float x) {       // 1 where x is above 0, with a soft pixel between
	return clamp(x / max(fwidth(x), 0.0001) + 0.5, 0.0, 1.0);
}

float line(float x, float wide) {      // a drawn line where x is 0
	return clamp(wide * real_metre * 0.5 - abs(x) / max(fwidth(x), 0.0001) + 0.5, 0.0, 1.0);
}

// Colours: 0 ink, 1 skin, 2 kit, 3 trim, 4 third, 5 shorts, 6 shoe, 7 shoe trim, 8 hair, 9 band, 10 white, 11 iris, 12 lips, 13 stubble, 14 mouth, 15 short hair
vec3 vest(float u, vec2 round_at) {
	vec3 out_colour = paint(2);
	float s = abs(round_at.x);
	if (pattern == 0) {                                    // side panels
		out_colour = mix(out_colour, paint(3), edge(s - 0.86));
	} else if (pattern == 1) {                             // one band round the chest
		out_colour = mix(out_colour, paint(3), edge(0.13 - abs(u - 1.62)));
		out_colour = mix(out_colour, paint(4), edge(0.045 - abs(u - 1.62)));
	} else if (pattern == 2) {                             // a sash
		out_colour = mix(out_colour, paint(3), edge(0.2 - abs(u - 1.75 - round_at.x * 0.7)));
		out_colour = mix(out_colour, paint(4), edge(0.07 - abs(u - 1.55 - round_at.x * 0.7)));
	} else if (pattern == 3) {                             // broad upright stripes
		out_colour = mix(out_colour, paint(3), edge(sin(round_at.x * 11.0 + 1.6)));
	} else if (pattern == 4) {                             // the lower half
		out_colour = mix(out_colour, paint(3), edge(1.42 - u));
		out_colour = mix(out_colour, paint(4), edge(0.05 - abs(u - 1.42)));
	} else if (pattern == 5) {                             // shoulders
		out_colour = mix(out_colour, paint(3), edge(u - 2.32));
		out_colour = mix(out_colour, paint(4), edge(0.04 - abs(u - 2.3)));
	} else if (pattern == 6) {                             // hoops
		out_colour = mix(out_colour, paint(3), edge(sin(u * 12.0) - 0.35));
	} else if (pattern == 7) {                             // an arrowhead
		float v = u - 1.55 - s * 0.75;
		out_colour = mix(out_colour, paint(3), edge(0.14 - abs(v)));
		out_colour = mix(out_colour, paint(4), edge(0.05 - abs(v + 0.24)));
	} else {                                               // three colours, one above the other
		out_colour = mix(paint(4), mix(paint(3), paint(2), edge(u - 1.75)), edge(u - 1.4));
	}
	return out_colour;
}

vec3 over(vec4 top, vec3 under) {
	return mix(under, top.rgb, top.a);
}

// The chin's own shape, thrown a little down and back onto throat and chest.
float chin_shadow() {
	vec2 up = head_at.zw / dot(head_at.zw, head_at.zw);
	vec2 at = vec2(dot(from_head, vec2(-up.y, up.x)) * head_view.w, dot(from_head, up));
	vec2 off = (at - vec2(0.09 * head_view.y, -0.2)) / vec2(0.3, 0.375);
	return 0.55 * edge(1.0 - length(off));      // fainter than the shade on a limb: it must not part head from neck
}

vec3 torso(vec2 round_at, out float bare) {
	float u = spot.x;
	float s = abs(round_at.x);
	float c = round_at.y;
	vec3 out_colour = vest(u, round_at);
	if (has_print > 0.5) {
		vec2 at = vec2(0.5 - round_at.x * sign(c) * 0.72, 0.0);
		if (u > 1.98) {
			at.y = (2.52 - u) / 0.54 * 0.5;
			if (c < 0.0) { at.y = -1.0; }
		} else {
			at.y = 0.5 + (1.95 - u) / 0.62 * 0.5;
		}
		if (at.y > 0.01 && at.y < 0.99 && at.x > 0.0 && at.x < 1.0) {
			out_colour = over(textureLod(print_map, at, clamp(log2(512.0 / (0.3 * real_metre)), 0.0, 5.0)), out_colour);
			if (u < 1.96 && textureLod(print_map, vec2(0.5, 0.95), 0.0).a > 0.5 && (at.y > 0.975 || abs(at.x - 0.5) > 0.485)) {      // the number is a sheet of paper with an edge
				out_colour = paint(0);
			}
		}
	}
	// Bare skin: above the neckline, inside the arm holes, and below a short top.
	float neck = c > 0.0 ? 2.96 - 0.42 * c * c : 2.96 - (cut == 1 ? 0.1 : 0.25) * c * c;
	float skin = u - neck;
	if (cut != 3) {
		float hole = cut == 1 ? mix(0.42, 0.7, smoothstep(-0.5, 0.3, c)) : 0.7;
		skin = max(skin, min(s - mix(1.05, hole, smoothstep(2.1, 2.7, u)), u - 2.1));
	}
	if (cut == 2) {
		skin = max(skin, 1.38 - u);
	}
	bare = edge(skin) * step(2.0, u);
	out_colour = mix(out_colour, paint(1), edge(skin));
	out_colour = mix(out_colour, paint(0), line(skin, 0.012));
	float belt = 0.62 - u;
	out_colour = mix(out_colour, paint(5), edge(belt));
	return mix(out_colour, paint(0), line(belt, 0.012));
}

void fragment() {
	int kind = int(part + 0.5);
	int i = int(tone * 255.0 + 0.5);
	vec3 out_colour = paint(i);
	float dark = 0.0;
	if (kind == 1 || kind == 11) {
		dark = 0.0;
	} else if (kind >= 10) {
		if (kind == 10) {
			dark = edge(-spot.x * middle.x / 0.62 - 0.22);
		}
	} else {
		float f = clamp(breadth.x / max(breadth.y, 0.001), -1.0, 1.0);
		vec2 off = vec2(-middle.y, middle.x);
		vec2 round_at = middle * f + off * sqrt(1.0 - f * f) * (dot(off, nearer) < 0.0 ? 1.0 : -1.0);
		dark = edge(-lit * f - 0.42);
		if (kind == 2) {
			float bare;
			out_colour = torso(round_at, bare);
			dark = max(dark * (1.0 - bare), chin_shadow());
		} else if (kind == 3) {                    // shorts: a stripe down the side and the nation's flag on the thigh
			float along = fract(spot.x);
			float outer = round_at.x * (spot.x < 11.0 ? -1.0 : 1.0);
			if (outer > 0.0) {
				out_colour = mix(out_colour, paint(3), edge(0.16 - abs(round_at.y + 0.72)));
				vec2 at = vec2(0.5 + round_at.y * (spot.x < 11.0 ? -1.0 : 1.0) * 0.088 / (0.08 * flag_wide), (along - 0.14) * 0.46 / 0.08);
				if (has_print > 0.5 && at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0) {
					vec4 flag = textureLod(flag_map, at, clamp(log2(144.0 / (0.08 * real_metre)), 0.0, 5.0));
					if (abs(at.x - 0.5) > 0.47 || abs(at.y - 0.5) > 0.455) {      // stitched round, so that white shows on white
						flag.rgb = mix(flag.rgb, paint(0), 0.7);
					}
					out_colour = over(flag, out_colour);
				}
			}
		} else if (kind == 5) {
			dark = chin_shadow();      // throat and shoulders are one surface
		} else if (kind == 4) {                    // shoe: a pale sole and a flash of colour
			float down = -round_at.y;
			out_colour = mix(out_colour, paint(7), edge(0.17 - abs(spot.x - floor(spot.x / 3.0) * 3.0 - 0.62 - round_at.y * 0.35)));
			out_colour = mix(out_colour, paint(10), edge(down - 0.5));
			out_colour = mix(out_colour, paint(0), line(down - 0.5, 0.007));
		}
	}
	out_colour = mix(out_colour, mix(out_colour, paint(0), 0.24), dark);
	COLOR = vec4(out_colour, 1.0);
}
