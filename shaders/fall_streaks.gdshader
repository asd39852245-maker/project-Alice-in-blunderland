shader_type canvas_item;
// ร่วงลงไปในความว่างเปล่า: เส้นลมพุ่งขึ้น กับแสงรุ่งสางที่ใกล้เข้ามาจากข้างล่าง

uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform float speed = 1.0;
uniform vec4 deep : source_color = vec4(0.055, 0.047, 0.071, 1.0);
uniform vec4 streak : source_color = vec4(0.62, 0.56, 0.80, 1.0);
uniform vec4 glow : source_color = vec4(0.94, 0.62, 0.56, 1.0);
const vec2 GRID = vec2(240.0, 135.0);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void fragment() {
	vec2 cell = floor(UV * GRID);
	float dither = mod(cell.x + cell.y * 2.0, 4.0) / 4.0;
	float light = clamp((UV.y - 1.0 + dawn * 0.75) * 1.5, 0.0, 1.0);
	vec3 c = mix(deep.rgb, glow.rgb, floor(light * 7.0 + dither) / 7.0 * 0.75);
	for (int i = 0; i < 3; i++) {
		float layer = float(i);
		float seed = hash(cell.x + layer * 517.0);
		float len = 10.0 + seed * 26.0 + layer * 8.0;
		float run = 260.0 + hash(seed * 77.0) * 340.0;
		float at = mod(cell.y + floor(TIME * speed * (90.0 + 80.0 * layer + seed * 60.0)) + seed * 900.0, run);
		float on = step(at, len) * step(0.62, hash(cell.x * 1.7 + layer * 31.0));
		c = mix(c, streak.rgb, on * (0.16 + 0.17 * layer) * (1.0 - at / len * 0.6));
	}
	COLOR = vec4(c, 1.0);
}
