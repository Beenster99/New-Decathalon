shader_type spatial;
// Sponsor boards. UV.x is metres along, UV.y 0 at the top to 1 at the bottom. Sixteen boards of 8 m share a picture.

uniform sampler2D boards : source_color, filter_linear_mipmap_anisotropic;
uniform float glow = 0.35;
uniform float step_by = 5.0;   // which board follows which

void fragment() {
	float n = floor(UV.x / 8.0);
	float row = mod(n * step_by, 16.0);
	vec2 at = vec2(fract(UV.x / 8.0), (row + clamp(UV.y, 0.03, 0.97)) / 16.0);
	vec3 colour = textureGrad(boards, at, vec2(dFdx(UV.x), dFdx(UV.y) / 2.0) / 8.0, vec2(dFdy(UV.x), dFdy(UV.y) / 2.0) / 8.0).rgb;
	float frame = step(0.985, abs(fract(UV.x / 8.0) - 0.5) * 2.0);
	ALBEDO = mix(colour, vec3(0.03), frame) * 0.7;
	EMISSION = colour * glow * (1.0 - frame);
	ROUGHNESS = 0.35;
}
