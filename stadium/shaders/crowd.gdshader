shader_type spatial;
render_mode cull_back;
// One spectator, drawn many thousands of times. The mesh holds three poses: sitting in VERTEX, standing in CUSTOM0
// and cheering in CUSTOM1. INSTANCE_CUSTOM: skin, hair, a private random number, how open the seat is to the sky.
// UV.x says which part this is: 0 skin, 1 top, 2 legs, 3 hair, 4 shoes.

uniform float excitement = 0.15;     // 0 seated and calm, 1 everyone up
uniform float clock = 0.0;           // seconds, set from outside so that the crowd can be held still
uniform float wave_at = -1.0;        // how far a wave has gone round, 0 to 1. Below 0 there is none

uniform float clapping = 0.0;        // overhead clapping in time, for a run-up
uniform float beat_at = 0.0;         // counts beats of that clapping
uniform float rain = 0.0;            // hoods and capes go on
uniform float flashes = 0.0;         // camera flashes after dark

varying flat vec3 tint;
varying flat float flash;
varying flat float open_sky;

float hash(float n) {
	return fract(sin(n * 91.7) * 4375.85);
}

void vertex() {
	float own = INSTANCE_CUSTOM.z;
	vec3 seat = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float up_at = 0.25 + 0.75 * hash(own);
	// People near each other get up together.
	float mood = excitement + 0.16 * sin(seat.x * 0.09 + clock * 0.31) * sin(seat.z * 0.07 - clock * 0.23);
	float stand = smoothstep(up_at - 0.12, up_at + 0.12, mood + 0.02);
	float around = fract(atan(seat.z + 57.8, seat.x + 41.4) / TAU + 1.0);
	float from_wave = abs(fract(around - wave_at + 0.5) - 0.5);
	float wave = wave_at < 0.0 ? 0.0 : smoothstep(0.035, 0.012, from_wave + own * 0.006);
	stand = max(stand, wave);
	float beat = 0.5 + 0.5 * sin(clock * (5.0 + 3.0 * hash(own + 0.3)) + own * 40.0);
	float cheer = max(stand * smoothstep(0.35, 0.8, excitement + 0.3 * (hash(own + 0.7) - 0.5)) * (0.45 + 0.55 * beat), wave);
	float together = clapping * step(hash(own + 0.21), 0.75);
	stand = max(stand, together * step(hash(own + 0.4), 0.4));
	cheer = max(cheer, together * (0.62 + 0.38 * cos(beat_at * TAU + own * 0.7)));
	if (INSTANCE_CUSTOM.w > 1.0) {    // working, not watching
		stand = 1.0;
		cheer = 0.0;
	}
	vec3 at = mix(VERTEX, CUSTOM0.xyz, stand);
	at = mix(at, CUSTOM1.xyz, cheer);
	at.y += 0.10 * cheer * beat;
	// Small shifts of weight.
	at.x += (0.02 + 0.03 * stand) * sin(clock * (0.6 + own) + own * 31.0) * clamp(at.y - 0.3, 0.0, 1.0);
	at.z += 0.02 * sin(clock * (0.5 + own * 0.7) + own * 17.0) * clamp(at.y - 0.3, 0.0, 1.0);
	VERTEX = at;

	vec3 skin = mix(vec3(0.60, 0.36, 0.24), mix(vec3(0.86, 0.62, 0.48), vec3(0.17, 0.09, 0.055), INSTANCE_CUSTOM.x), 0.8);
	vec3 hair = mix(vec3(0.03, 0.022, 0.018), vec3(0.42, 0.26, 0.12), INSTANCE_CUSTOM.y * INSTANCE_CUSTOM.y);
	if (hash(own + 0.11) > 0.72) {
		hair = COLOR.rgb * 0.8 + 0.1;    // a cap or a scarf
	}
	bool caped = hash(own + 0.63) < rain * 0.6;
	vec3 cape = 0.25 + 0.65 * vec3(hash(own + 0.8), 0.75 * hash(own + 0.85) + 0.2, hash(own + 0.9));
	if (caped) {
		hair = cape;
	}
	vec3 legs = mix(vec3(0.05, 0.06, 0.10), vec3(0.24, 0.21, 0.17), hash(own + 0.5));
	float part = floor(UV.x + 0.5);
	tint = part < 0.5 ? skin : (part < 1.5 ? (caped ? cape : COLOR.rgb) : (part < 2.5 ? legs : (part < 3.5 ? hair : vec3(0.05))));
	open_sky = INSTANCE_CUSTOM.w > 1.0 ? 1.0 : INSTANCE_CUSTOM.w;
	float tick = floor(clock * 14.0);
	flash = flashes * step(0.9997 - 0.0012 * excitement, fract(sin(tick * 0.137 + own * 913.7) * 43758.5)) * step(abs(part - 3.0), 0.5);
}

void fragment() {
	ALBEDO = tint;
	AO = open_sky * clamp(0.45 + UV.y * 0.6, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = vec3(9.0) * flash;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
