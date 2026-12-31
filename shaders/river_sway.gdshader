shader_type canvas_item;
// ลมพัดกิ่งหลิวกับดอกไม้ริมน้ำ ขยับทีละพิกเซล
// hang = กิ่งห้อยลงจากแถว pin_y   ไม่ hang = ต้นที่งอกขึ้นจากแถว pin_y

uniform float pin_y = 100.0;
uniform float reach = 60.0;
uniform float amp = 2.0;
uniform bool hang = false;

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * size);
	float k = clamp((hang ? p.y - pin_y : pin_y - p.y) / reach, 0.0, 1.0);
	float wind = sin(TIME * 0.9 + p.x * 0.035) + 0.45 * sin(TIME * 2.1 + 1.0 + p.x * 0.09);
	float off = floor(amp * pow(k, 1.4) * wind + 0.5);
	COLOR = texture(TEXTURE, (vec2(p.x - off, p.y) + 0.5) / size) * COLOR;
}
