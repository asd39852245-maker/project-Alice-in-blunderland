shader_type canvas_item;
// ผิวทะเลพิกเซล: แถวน้ำขยับซ้ายขวาทีละพิกเซล กับประกายแสงบนทางแสงจันทร์/แสงอาทิตย์
// ภาพเรียง 8 เฟรมแนวตั้ง เฟรมละ 60 แถว แถวล่างๆ คือฟองคลื่น ไม่ขยับ

uniform vec4 spark : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float power = 1.0;
uniform float light_x = 206.0;
const float FRAME = 60.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	float row = mod(cell.y, FRAME);
	float calm = 1.0 - smoothstep(30.0, 38.0, row);
	float push = round(sin(row * 0.85 + TIME * 1.3) * (0.4 + row * 0.045) * calm);
	vec2 at = vec2(clamp(cell.x + push, 0.0, 1.0 / TEXTURE_PIXEL_SIZE.x - 1.0), cell.y);
	vec4 water = texture(TEXTURE, (at + 0.5) * TEXTURE_PIXEL_SIZE);
	float wide = 5.0 + row * 0.55;
	float path = 1.0 - smoothstep(wide * 0.5, wide, abs(cell.x - light_x));
	float far = hash(vec2(floor(cell.x / 2.0), row) + floor(TIME * 2.5 + hash(cell) * 2.0));
	float glint = step(0.985 - path * 0.16, far) * calm * (0.25 + 0.75 * path);
	water.rgb = mix(water.rgb, spark.rgb, glint * power * water.a);
	COLOR = water;
}
