// Repaints a character as the Hollow: dark violet body, pale violet highlights.
shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(vec3(0.09, 0.0, 0.18), vec3(0.62, 0.22, 0.9), smoothstep(0.05, 0.45, l));
	col = mix(col, vec3(1.0, 0.86, 1.0), smoothstep(0.5, 0.95, l));
	float pulse = 0.9 + 0.1 * sin(TIME * 5.0 + UV.y * 40.0);
	COLOR = vec4(col * pulse, c.a) * tint;
}
