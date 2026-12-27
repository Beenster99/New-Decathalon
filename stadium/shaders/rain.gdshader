shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Streaks that fall through a box round the viewer. The box moves with the view, the streaks stay in the world.

uniform float level = 0.0;
uniform float clock = 0.0;
uniform vec3 tint : source_color = vec3(0.80, 0.86, 0.92);
const vec3 BOX = vec3(26.0, 14.0, 26.0);
varying float fade;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float speed = 9.0 + 3.0 * INSTANCE_CUSTOM.w;
	vec3 wind = vec3(-1.1, 0.0, 0.7);
	vec3 at = seed * BOX + vec3(wind.x, -speed, wind.z) * clock;
	at = mod(at - CAMERA_POSITION_WORLD + BOX * 0.5, BOX) - BOX * 0.5 + CAMERA_POSITION_WORLD;
	vec3 fall = normalize(vec3(wind.x, -speed, wind.z));
	vec3 side = normalize(cross(fall, at - CAMERA_POSITION_WORLD));
	float away = distance(at, CAMERA_POSITION_WORLD);
	vec3 p = at + fall * (UV.y - 0.5) * 0.55 + side * (UV.x - 0.5) * max(0.006, away * 0.0013);
	fade = step(INSTANCE_CUSTOM.w, level) * smoothstep(0.8, 2.5, away) * smoothstep(13.0, 7.0, away) * step(0.0, p.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = tint;
	ALPHA = fade * 0.42 * sin(UV.y * PI) * (1.0 - abs(UV.x * 2.0 - 1.0));
}
