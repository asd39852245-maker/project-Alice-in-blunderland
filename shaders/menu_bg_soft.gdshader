shader_type canvas_item;
// เบลอฉากหลังเมนูนิด ๆ ให้ดูเหมือนกล้องโฟกัสที่ตัวละคร (ฉากหลังนุ่ม ตัวละครคม)

uniform float blur_px : hint_range(0.0, 4.0) = 1.2;

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * blur_px;
	vec4 c = texture(TEXTURE, UV) * 0.25;
	c += (texture(TEXTURE, UV + vec2(px.x, 0.0)) + texture(TEXTURE, UV - vec2(px.x, 0.0))
		+ texture(TEXTURE, UV + vec2(0.0, px.y)) + texture(TEXTURE, UV - vec2(0.0, px.y))) * 0.125;
	c += (texture(TEXTURE, UV + px) + texture(TEXTURE, UV - px)
		+ texture(TEXTURE, UV + vec2(px.x, -px.y)) + texture(TEXTURE, UV + vec2(-px.x, px.y))) * 0.0625;
	COLOR = c * COLOR;
}
