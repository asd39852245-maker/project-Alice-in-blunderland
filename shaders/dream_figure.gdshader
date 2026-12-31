shader_type canvas_item;
// เงาคนในฝันเหนือผิวน้ำ: โปร่ง แถวพิกเซลไหวเบาๆ แล้วแตกเป็นเม็ดแสงลอยขึ้นเมื่อ gone ไป 1
// water = 1 ใช้กับเงาสะท้อนในน้ำ (ไหวแรงขึ้น จางลงตามความลึก)

uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float still : hint_range(0.0, 1.0) = 0.0;  // 1 = นิ่งสนิท
uniform float water : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
uniform vec4 light : source_color = vec4(0.86, 0.9, 1.0, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	float moving = (1.0 - still) * (0.75 + water * 1.6);
	float push = round(sin(cell.y * mix(0.28, 0.8, water) + TIME * 1.7 + phase) * moving);
	vec2 at = (cell + vec2(push, 0.0) + 0.5) * TEXTURE_PIXEL_SIZE;
	vec4 body = texture(TEXTURE, at);
	if (at.x < 0.0 || at.x > 1.0) {
		body.a = 0.0;
	}
	// สลายจากเท้าขึ้นหัว
	float order = hash(cell + phase) * 0.55 + (1.0 - UV.y) * 0.45;
	float edge = gone * 1.12 - 0.06;
	if (order < edge) {
		body.a = 0.0;
	} else if (gone > 0.0 && order < edge + 0.12) {
		body.rgb = mix(body.rgb, vec3(1.0, 0.98, 0.9), 0.85);
	}
	body.rgb = mix(body.rgb, light.rgb, 0.16 + 0.05 * sin(TIME * 1.1 + phase));
	float depth = mix(1.0, 0.55 * smoothstep(0.0, 0.75, UV.y), water);
	body.a *= mix(0.86, 1.0, still) * depth;
	COLOR = body * COLOR;
}
