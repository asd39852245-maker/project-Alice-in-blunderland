shader_type canvas_item;
// สีดำที่กลืนอลิซจากเท้าขึ้นหัว ใช้กับสไปรต์ผู้เล่นขนาด 64x64 (level 0 = ไม่มีเลย, 1 = มิดหัว)

uniform float level : hint_range(0.0, 1.0) = 0.0;
const float FEET = 46.0;
const float TOP = 12.0;

void fragment() {
	vec4 own = COLOR;
	if (level > 0.0 && own.a > 0.6) {
		vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
		float edge = mix(FEET, TOP - 4.0, level);
		// ขอบหยักเป็นเปลวช้า ๆ ทีละพิกเซล
		edge += floor(2.5 * sin(px.x * 1.9 + floor(TIME * 3.0) * 0.8) + 1.5 * sin(px.x * 0.7 - floor(TIME * 2.0)));
		if (px.y >= edge) {
			float light = dot(own.rgb, vec3(0.33));
			own.rgb = mix(vec3(0.03, 0.02, 0.06), vec3(0.13, 0.1, 0.19), light);
			if (px.y < edge + 1.0) {
				own.rgb = vec3(0.23, 0.12, 0.3);
			}
		}
	}
	COLOR = own;
}
