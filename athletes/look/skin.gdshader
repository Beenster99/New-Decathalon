shader_type spatial;
// Skin. COLOR: r how open the place is, g scalp hair, b beard, a nails. UV2 is the place on the face, for brows and lips.
uniform vec3 skin : source_color = vec3(0.55, 0.36, 0.25);
uniform vec3 hair : source_color = vec3(0.05, 0.035, 0.025);
uniform float scalp_hair = 0.8;        // 0 bald, 1 hair right to the skin
uniform float stubble = 0.0;
uniform float brow = 1.0;
uniform float freckles = 0.0;
uniform float sweat = 0.35;
uniform sampler2D face_map : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying float ahead;

void vertex() {
	ahead = -NORMAL.z;
}

void fragment() {
	vec2 at = (UV2 - vec2(-0.95, 6.15)) / vec2(1.9, 2.4);
	vec4 face = texture(face_map, vec2(at.x, 1.0 - at.y)) * smoothstep(-0.1, 0.25, ahead) * step(6.15, UV2.y);
	float speck = texture(grain, UV * 26.0).r;
	float patch_ = texture(grain, UV * 3.1).g;
	float dark = 1.0 - clamp(dot(skin, vec3(0.3, 0.6, 0.1)) * 1.7, 0.0, 1.0);
	vec3 c = skin * mix(0.9, 1.08, patch_) * mix(0.96, 1.03, speck);
	// blood under the skin, stronger in light skin
	c = mix(c, c * vec3(1.12, 0.84, 0.8), face.b * (1.0 - dark * 0.6));
	c = mix(c, c * mix(vec3(0.95, 0.62, 0.6), vec3(0.85, 0.66, 0.66), dark), face.r * 0.85);
	c = mix(c, c * 0.75, freckles * smoothstep(0.62, 0.75, texture(grain, UV * 11.0).b) * face.b);
	c = mix(c, mix(c * 1.25, vec3(0.9, 0.72, 0.68), 0.25), COLOR.a * 0.6);
	c *= mix(vec3(0.42, 0.3, 0.28), vec3(1.0), smoothstep(0.05, 0.85, COLOR.r));
	float strands = texture(grain, UV * vec2(60.0, 60.0)).r;
	float top = smoothstep(0.45, 0.68, COLOR.g + (strands - 0.5) * 0.12) * scalp_hair;
	float chin = smoothstep(0.42, 0.66, COLOR.b + (strands - 0.5) * 0.2) * stubble;
	c = mix(c, hair * mix(0.7, 1.3, strands), clamp(max(top, chin), 0.0, 1.0) * 0.92);
	c = mix(c, hair * 0.8, clamp(face.g * brow * mix(0.95, 1.25, strands), 0.0, 0.96));
	c = mix(c, c * 0.35, face.a);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.62, 0.42, sweat), 0.36, face.r * 0.6) + (speck - 0.5) * 0.12 + top * 0.3;
	SPECULAR = 0.42;
	NORMAL_MAP = texture(grain_normal, UV * 26.0).rgb;
	NORMAL_MAP_DEPTH = 0.35;
	SSS_STRENGTH = 0.16;
	AO = mix(0.35, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.25;
	RIM = 0.12;
	RIM_TINT = 0.6;
}
