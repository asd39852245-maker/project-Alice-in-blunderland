shader_type canvas_item;
// Tea room curtains: cloth is held at the rail and at the tie-back, so only the
// belly between them and the loose skirt below move. Whole-pixel steps keep it crisp.
uniform float amp = 3.0;
uniform float rail = 40.0;
uniform float tie = 190.0;
uniform float hem = 276.0;

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * size);
	float side = p.x < size.x * 0.5 ? 1.0 : -1.0;
	float inner = (side > 0.0 ? p.x : size.x - 1.0 - p.x) - 17.0; // distance from the outer edge
	float gust = 0.62 + 0.38 * sin(TIME * 0.31 + side);
	float w = 0.0;
	if (p.y > rail && p.y < tie) {
		w = sin((p.y - rail) / (tie - rail) * PI);
	} else if (p.y >= tie) {
		w = 1.5 * (p.y - tie) / (hem - tie);
	}
	float wave = sin(TIME * 1.15 - p.y * 0.030 + side * 0.8) + 0.45 * sin(TIME * 1.9 - p.y * 0.055);
	float off = floor(amp * gust * w * wave * clamp(inner / 34.0, 0.0, 1.0) + 0.5) * side;
	vec4 c = texture(TEXTURE, (vec2(p.x - off, p.y) + 0.5) / size);
	// folds catch the moon as they swing
	c.rgb *= 1.0 + 0.10 * w * gust * sin(p.x * 0.19 * side - TIME * 1.15 + p.y * 0.02);
	COLOR = c * COLOR;
}
