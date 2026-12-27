shader_type spatial;
render_mode cull_disabled, shadows_disabled;    // its own shadow would only speckle it
// Stretched cloth over the stands. Light from above shows through it. UV in metres, UV2.x 0 at the back to 1 at the front.

uniform vec3 cloth : source_color = vec3(0.93, 0.90, 0.84);
uniform vec3 hem : source_color = vec3(0.90, 0.40, 0.25);

uniform float lit = 0.0;    // how much the floodlit ground shines back up at it

void fragment() {
	float edge = smoothstep(0.86, 0.885, UV2.x);
	vec3 colour = mix(cloth, hem, edge);
	float seam = smoothstep(0.03, 0.0, abs(fract(UV.x / 4.2) - 0.5) - 0.47);
	ALBEDO = colour * mix(0.8, 1.0, seam);
	ROUGHNESS = 0.7;
	EMISSION = colour * vec3(0.62, 0.70, 0.78) * lit * (0.22 + 0.25 * UV2.x);
	BACKLIGHT = colour * 0.55;
}
