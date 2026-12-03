shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float distortion : hint_range(0.0, 2.0, 0.05) = 0.25;
uniform float wave_scale : hint_range(0.5, 20.0, 0.1) = 4.0;
uniform float wave_speed : hint_range(0.0, 5.0, 0.05) = 0.75;
uniform float grain : hint_range(0.0, 1.0, 0.01) = 0.08;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.18;
uniform float slowmo_mix : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec2 world_view_size = vec2(800.0, 450.0);
uniform vec2 camera_pos = vec2(16.0, 16.0);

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
	vec2 world_coord = (SCREEN_UV - vec2(0.5)) * world_view_size + camera_pos;
	float t = TIME * wave_speed;

	vec2 sample_pos = (world_coord / 32.0) * (wave_scale * 0.5) + vec2(0.0, t * 0.65);
	float n1 = smooth_noise(sample_pos) * 2.0 - 1.0;
	float n2 = smooth_noise(sample_pos * 1.73 + vec2(4.1, -t * 0.43)) * 2.0 - 1.0;

	float wx = sin(sample_pos.y * 1.9 + t * 1.13 + n1 * 1.5) * 0.65 + n2 * 0.35;
	float wy = cos(sample_pos.x * 1.7 - t * 0.89 + n2 * 1.3) * 0.55 + n1 * 0.45;

	vec2 shift_world = vec2(wx, wy) * (distortion * 1.5);
	vec2 distorted_uv = clamp(SCREEN_UV + shift_world / world_view_size, vec2(0.0), vec2(1.0));

	vec4 col = textureLod(screen_texture, distorted_uv, 0.0);
	float g = smooth_noise(world_coord * 0.35 + vec2(t * 0.35, t * 0.6)) - 0.5;
	col.rgb = clamp(col.rgb + vec3(g * grain * 0.055), vec3(0.0), vec3(1.0));

	// Warm architectural ink vignette around screen edges, deepening during bullet-time.
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist_edge = length(centered * vec2(1.15, 1.0));
	float vig = smoothstep(0.38, 0.88, dist_edge) * (vignette_strength + slowmo_mix * 0.18);
	vec3 vig_tint = mix(vec3(0.10, 0.09, 0.07), vec3(0.08, 0.18, 0.38), slowmo_mix);
	col.rgb = mix(col.rgb, vig_tint, clamp(vig, 0.0, 0.45));

	// Blueprint indigo tint & fine horizontal scanlines during draw bullet-time.
	if (slowmo_mix > 0.005) {
		float scan = 0.5 + 0.5 * sin(SCREEN_UV.y * 270.0 * 3.14159);
		vec3 blueprint_tint = vec3(0.84, 0.90, 0.99);
		col.rgb = mix(col.rgb, col.rgb * blueprint_tint, slowmo_mix * 0.42);
		col.rgb -= vec3(0.025 * scan * slowmo_mix);
	}

	// Brief bright paper flash for heavy kills or spell casts.
	if (flash_amount > 0.005) {
		col.rgb = mix(col.rgb, vec3(0.99, 0.98, 0.94), clamp(flash_amount * 0.55, 0.0, 0.65));
	}

	COLOR = col;
}
