shader_type canvas_item;
// Lays the light of the hour over the painted day.
uniform vec4 tint = vec4(0.0);

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint.rgb, tint.a);
}
