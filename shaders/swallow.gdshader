shader_type canvas_item;
// สีดำที่กลืนอลิซจากเท้าขึ้นหัว ใช้กับสไปรต์ผู้เล่นขนาด 64x64 (level 0 = ไม่มีเลย, 1 = มิดหัว)
// hands = สีดำที่ติดมือกับผ้ากันเปื้อนหลังฆ่าเงา

uniform float level : hint_range(0.0, 1.0) = 0.0;
uniform float hands : hint_range(0.0, 1.0) = 0.0;
const float FEET = 46.0;
const float TOP = 8.0;
const vec3 INK = vec3(0.07, 0.04, 0.12);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 own = COLOR;
	float solid = texture(TEXTURE, UV).a; // ความทึบของภาพเอง ไม่ขึ้นกับตอนอลิซโปร่ง
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
	if (hands > 0.0 && solid > 0.6 && px.y >= 35.0 && px.y <= 41.0) {
		vec3 raw = texture(TEXTURE, UV).rgb;
		// เริ่มแถว 36 ไม่ให้โดนคาง เฉดที่สามเป็นเงาบนมือ เทียบแคบไว้ไม่ให้ติดสีผม
		bool skin = px.y >= 36.0 && (distance(raw, vec3(1.0, 0.953, 0.914)) < 0.06 || distance(raw, vec3(0.737, 0.682, 0.584)) < 0.06 || distance(raw, vec3(0.922, 0.824, 0.741)) < 0.03
			|| distance(raw, vec3(1.0, 0.886, 0.784)) < 0.03);
		// มือด้านข้างครึ่งหลังสีเดียวกับผม นับเฉพาะที่ติดกับผิวทางซ้าย
		if (px.y >= 36.0 && distance(raw, vec3(0.953, 0.784, 0.631)) < 0.03) {
			vec4 beside = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0));
			skin = skin || (beside.a > 0.6 && distance(beside.rgb, vec3(0.957, 0.941, 0.929)) < 0.03);
		}
		bool apron = min(raw.r, min(raw.g, raw.b)) > 0.8 && raw.b >= raw.r;
		if (skin || (apron && px.y >= 38.0 && abs(px.x - 31.5) > 1.5 && hash(px) < 0.42)) {
			own.rgb = mix(own.rgb, INK, hands);
		}
	}
	if (level > 0.0 && solid > 0.6) {
		// ขอบเรียบ ขยับทีละพิกเซลช้า ๆ เหมือนน้ำหมึกซึมขึ้นผ้า
		float edge = floor(mix(FEET, TOP, level) + 0.5);
		edge += step(0.6, hash(vec2(px.x, floor(TIME * 1.2 + hash(vec2(px.x, 3.0)))))) ;
		if (px.y >= edge) {
			// เก็บแสงเงาเดิมไว้ ให้ยังเห็นว่าเป็นหน้า แขน และกระโปรง
			float light = smoothstep(0.1, 1.0, dot(own.rgb, vec3(0.33)));
			own.rgb = mix(vec3(0.03, 0.02, 0.06), vec3(0.22, 0.17, 0.32), light);
			if (px.y < edge + 1.0) {
				own.rgb = mix(own.rgb, vec3(0.3, 0.2, 0.4), 0.5);
			}
		}
	}
	COLOR = own;
}
