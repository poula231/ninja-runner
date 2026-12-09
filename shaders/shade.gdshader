// Gives flat, vector-looking art some depth: a dark outline, light from above
// and a faint rim. Used on the bosses.
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.04, 0.02, 0.08, 1.0);
uniform float outline_size = 2.0;
uniform float top_light = 0.22;
uniform float bottom_dark = 0.30;
uniform vec4 rim_color : source_color = vec4(1.0, 0.9, 0.8, 1.0);
uniform float rim = 0.35;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * outline_size;
	vec4 c = texture(TEXTURE, UV);
	float around = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		around = max(around, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * px).a);
	}
	// brighter at the top, darker at the bottom
	float k = (0.5 - UV.y);
	vec3 col = c.rgb * (1.0 + k * top_light * 2.0 - smoothstep(0.55, 1.0, UV.y) * bottom_dark);
	// a thin light on the upper left edge
	float edge = c.a * (1.0 - texture(TEXTURE, UV + vec2(px.x, px.y) * 1.2).a);
	col += rim_color.rgb * edge * rim;
	vec4 body = vec4(col, c.a);
	COLOR = mix(vec4(outline_color.rgb, around * outline_color.a), body, c.a) * COLOR;
}
