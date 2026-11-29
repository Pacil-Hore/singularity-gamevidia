shader_type canvas_item;

uniform float distortion : hint_range(0.0, 2.0, 0.05) = 0.25;
uniform float wave_scale : hint_range(0.5, 12.0, 0.1) = 3.5;
uniform float wave_speed : hint_range(0.0, 5.0, 0.05) = 0.85;
uniform float grain : hint_range(0.0, 1.0, 0.01) = 0.15;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 8.0, 0.5) = 2.0;
uniform bool outline_active = false;

void vertex() {
	if (outline_active && outline_width > 0.0) {
		float pad_px = outline_width + 1.0;
		vec2 dir = sign(UV - vec2(0.5));
		VERTEX += dir * pad_px;
		UV += dir * (pad_px * TEXTURE_PIXEL_SIZE);
	}
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec4 base = texture(TEXTURE, clamp(UV, vec2(0.0), vec2(1.0))) * COLOR;
	float t = TIME * wave_speed;

	vec2 sample_pos = UV * wave_scale + vec2(0.0, t * 0.85);
	float n1 = smooth_noise(sample_pos) * 2.0 - 1.0;
	float n2 = smooth_noise(sample_pos * 1.73 + vec2(4.1, -t * 0.47)) * 2.0 - 1.0;

	float wave_x = sin(UV.y * wave_scale * 2.1 + t * 1.13 + n1 * 1.6) * 0.65 + n2 * 0.35;
	float wave_y = cos(UV.x * wave_scale * 1.8 - t * 0.91 + n2 * 1.4) * 0.55 + n1 * 0.45;

	vec2 uv_offset = vec2(wave_x, wave_y) * (distortion * 0.032);
	vec2 warped_uv = UV + uv_offset;

	float in_body = step(0.0, warped_uv.x) * step(warped_uv.x, 1.0)
	              * step(0.0, warped_uv.y) * step(warped_uv.y, 1.0);

	vec2 border_uv = TEXTURE_PIXEL_SIZE * outline_width;
	float in_outer = step(-border_uv.x, warped_uv.x) * step(warped_uv.x, 1.0 + border_uv.x)
	               * step(-border_uv.y, warped_uv.y) * step(warped_uv.y, 1.0 + border_uv.y);

	bool show_outline = outline_active && outline_width > 0.0;
	float is_outline = show_outline ? (in_outer * (1.0 - in_body)) : 0.0;
	float shape_alpha = show_outline ? in_outer : in_body;

	float g = smooth_noise(UV * 16.0 + vec2(t * 0.35, t * 0.6)) - 0.5;
	vec3 body_rgb = clamp(base.rgb + vec3(g * grain * 0.08), vec3(0.0), vec3(1.0));
	vec3 final_rgb = mix(body_rgb, outline_color.rgb, is_outline);
	float final_alpha = mix(base.a, outline_color.a, is_outline) * shape_alpha;

	COLOR = vec4(final_rgb, final_alpha);
}
