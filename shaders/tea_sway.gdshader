shader_type canvas_item;
// Flowers nodding above a fixed vase: rows above pin_y lean by whole pixels.
uniform float pin_y = 72.0;
uniform float amp = 1.7;

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * size);
	float k = clamp((pin_y - p.y) / pin_y, 0.0, 1.0);
	float off = floor(amp * pow(k, 1.4) * (sin(TIME * 0.9) + 0.4 * sin(TIME * 2.1 + 1.0)) + 0.5);
	COLOR = texture(TEXTURE, (vec2(p.x - off, p.y) + 0.5) / size) * COLOR;
}
