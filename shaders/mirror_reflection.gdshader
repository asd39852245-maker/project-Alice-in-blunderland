shader_type canvas_item;
// วาดเงาสะท้อนเฉพาะในเนื้อกระจก (glass = ภาพหน้ากาก ส่วนที่ทึบคือกระจก)

uniform sampler2D glass : filter_nearest, repeat_disable;
uniform vec2 glass_pos;
uniform vec2 glass_size;
uniform vec4 tint : source_color = vec4(0.62, 0.68, 0.95, 0.9);

varying vec2 room_pos;

void vertex() {
	room_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 g = (room_pos - glass_pos) / glass_size;
	float inside = step(0.0, g.x) * step(g.x, 1.0) * step(0.0, g.y) * step(g.y, 1.0);
	COLOR *= tint;
	COLOR.a *= inside * texture(glass, g).a;
}
