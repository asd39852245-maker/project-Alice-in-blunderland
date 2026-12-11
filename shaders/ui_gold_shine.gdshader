shader_type canvas_item;
render_mode blend_add;
// แสงวาบวิ่งผ่านเส้นขอบทองของกรอบ UI + เส้นเรืองแสงเบา ๆ เป็นจังหวะหายใจ
// ใช้กับ scripts/ui_gold_shine.gd (สคริปต์จะส่งขนาดกรอบมาให้เอง)

uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float margin = 12.0;        // พื้นที่เผื่อรอบกรอบสำหรับแสงฟุ้ง (px)
uniform float radius = 14.0;        // มุมมนของกรอบ
uniform float border = 2.0;         // ความหนาเส้นขอบทอง
uniform vec4 shine_color : source_color = vec4(1.0, 0.86, 0.5, 1.0);
uniform float period = 3.8;         // วินาทีต่อหนึ่งรอบ (วาบ + พัก)
uniform float sweep_time = 1.15;    // วินาทีที่แสงวิ่งผ่านกรอบ
uniform float band = 0.09;          // ความกว้างของแสงวาบ (สัดส่วนของกรอบ)
uniform float breathe = 0.22;       // ความสว่างเส้นเรืองตอนพัก
uniform float time_offset = 0.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * rect_size - rect_size * 0.5;
	vec2 half_frame = max(rect_size * 0.5 - vec2(margin), vec2(1.0));
	float d = sd_round_box(p, half_frame, radius);
	float line_d = abs(d + border * 0.5) - border * 0.5;  // <= 0 บนเส้นขอบ
	float line = 1.0 - smoothstep(0.0, 1.2, line_d);
	float halo = exp(-max(line_d, 0.0) / 7.0);

	float t = mod(TIME + time_offset, period);
	vec2 q = (p + half_frame) / (2.0 * half_frame);
	float s = q.x * 0.78 + q.y * 0.22;  // แนวทแยง ซ้ายบน -> ขวาล่าง
	float pos = mix(-band * 3.0, 1.0 + band * 3.0, clamp(t / sweep_time, 0.0, 1.0));
	float glint = t < sweep_time ? exp(-pow((s - pos) / band, 2.0)) : 0.0;
	float pulse = breathe * (0.55 + 0.45 * sin((TIME + time_offset) * 2.1));

	float core = exp(-pow((s - pos) / (band * 0.35), 2.0)) * (t < sweep_time ? 1.0 : 0.0);  // แกนกลางแสงจ้า
	float a = line * (glint * 1.2 + core * 1.2 + pulse * 0.7) + halo * (glint * 0.85 + core * 0.6 + pulse * 0.22);
	COLOR = vec4(shine_color.rgb * shine_color.a * a, a);
}
