shader_type canvas_item;
// พื้นหลังการ์ดฉากจบ: แสงนุ่มหลังไพ่ ลายหมากรุกจาง ๆ ขอบจอมืด

uniform vec4 tint : source_color = vec4(0.4, 0.3, 0.62, 1.0);

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.47)) * vec2(1.78, 1.0);
	float glow = exp(-dot(p, p) * 3.2) * (0.92 + 0.08 * sin(TIME * 0.7));
	vec2 grid = UV * vec2(960.0, 540.0) + vec2(TIME * 3.0, -TIME * 3.0);
	vec2 cell = floor(vec2(grid.x + grid.y, grid.x - grid.y) / 68.0);
	float check = mod(cell.x + cell.y, 2.0);
	vec3 night = vec3(0.035, 0.024, 0.075);
	vec3 col = mix(night, tint.rgb * 0.42, glow);
	col *= 1.0 + (check - 0.5) * 0.16;
	col *= 1.0 - smoothstep(0.55, 1.15, length(p)) * 0.75;
	COLOR = vec4(col, 1.0);
}
