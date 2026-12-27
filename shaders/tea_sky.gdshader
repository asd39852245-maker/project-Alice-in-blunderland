shader_type canvas_item;
// Clouds drifting behind the window bars. TEXTURE = where the open sky is.
uniform sampler2D clouds : filter_nearest, repeat_enable;
uniform vec2 moon = vec2(64.0, 118.0);

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV * size / 2.0) * 2.0;
	vec2 cs = vec2(textureSize(clouds, 0));
	vec4 far = texture(clouds, vec2((p.x + floor(TIME * 1.5) * 2.0 + 180.0) / cs.x, clamp((p.y + 4.0) / cs.y, 0.0, 1.0)));
	vec4 near = texture(clouds, vec2((p.x + floor(TIME * 3.0) * 2.0) / cs.x, clamp((p.y - 40.0) / cs.y, 0.0, 1.0)));
	far.a *= 0.55;
	vec4 c = mix(far, near, near.a);
	c.a = 1.0 - (1.0 - far.a) * (1.0 - near.a);
	// lit from behind where they pass the moon
	float glow = 1.0 - smoothstep(18.0, 95.0, distance(p, moon));
	c.rgb = mix(c.rgb, vec3(0.93, 0.88, 1.0), glow * 0.55);
	COLOR = vec4(c.rgb, c.a * texture(TEXTURE, UV).a);
}
