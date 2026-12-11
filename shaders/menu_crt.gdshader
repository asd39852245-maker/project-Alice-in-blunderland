shader_type canvas_item;
// Main menu screen filter: soft scanlines, film grain, dark rounded vignette,
// short glitch bursts (colour split + torn lines) and a "TV switching off" exit.
// All values are driven from scripts/main_menu.gd.

// filter_linear (no mipmaps): mipmaps cost ~4.5 ms per frame on the menu.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.16;
uniform float scanline_count = 270.0;
uniform float grain : hint_range(0.0, 0.3) = 0.05;
uniform float vignette : hint_range(0.0, 2.0) = 0.9;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float shutdown : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.96, 0.98, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// --- TV switch-off: squash to a bright line, then to a dot ---
	float band_h = 1.0;
	float band_w = 1.0;
	if (shutdown > 0.0) {
		band_h = max(1.0 - smoothstep(0.0, 0.6, shutdown), 0.004);
		band_w = 1.0 - smoothstep(0.6, 1.0, shutdown) * 0.995;
	}
	vec2 c = uv - 0.5;
	bool inside = abs(c.y) <= band_h * 0.5 && abs(c.x) <= band_w * 0.5;
	vec2 suv = vec2(0.5 + c.x / band_w, 0.5 + c.y / band_h);

	// --- glitch: horizontal tearing of random strips ---
	float t = floor(TIME * 24.0);
	float strip = floor(suv.y * 36.0);
	float tear = step(1.0 - glitch * 0.55, hash(vec2(strip, t))) * (hash(vec2(t, strip)) - 0.5) * 0.08 * glitch;
	suv.x += tear;
	float split = 0.0012 + glitch * 0.012;
	vec3 col;
	col.r = texture(screen_tex, suv + vec2(split, 0.0)).r;
	col.g = texture(screen_tex, suv).g;
	col.b = texture(screen_tex, suv - vec2(split, 0.0)).b;

	// --- scanlines + grain ---
	float sl = 0.5 + 0.5 * sin(suv.y * scanline_count * 6.28318);
	col *= 1.0 - scanline_strength * (1.0 - sl);
	col += (hash(uv * 512.0 + fract(TIME) * 37.0) - 0.5) * (grain + glitch * 0.12);
	col *= tint.rgb;

	// --- rounded dark vignette (old CRT edge) ---
	vec2 v = c * vec2(1.0, 0.9);
	float d = length(v * 1.45);
	col *= 1.0 - smoothstep(0.55, 1.15, d) * vignette;

	if (shutdown > 0.0) {
		col += vec3(smoothstep(0.3, 0.6, shutdown) * 0.6);
		if (!inside) {
			col = vec3(0.0);
		}
		col *= 1.0 - smoothstep(0.92, 1.0, shutdown);
	}
	COLOR = vec4(col, 1.0);
}
