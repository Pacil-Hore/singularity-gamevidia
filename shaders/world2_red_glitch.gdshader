shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float scanline_alpha : hint_range(0.0, 0.3, 0.01) = 0.06;
uniform float glitch_intensity : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float glitch_seed : hint_range(0.0, 1000.0, 0.1) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = textureLod(screen_texture, uv, 0.0).rgb;

	if (glitch_intensity > 0.001) {
		float slice_id = floor(uv.y * 18.0);
		float slice_rand = hash11(slice_id + glitch_seed * 13.7);
		float tear_active = step(0.68, slice_rand);
		float tear_offset = (hash11(slice_id * 3.1 + glitch_seed) - 0.5) * 0.045 * glitch_intensity * tear_active;
		vec2 torn_uv = clamp(vec2(uv.x + tear_offset, uv.y), vec2(0.0), vec2(1.0));

		float chroma = 0.008 * glitch_intensity;
		vec2 red_uv = clamp(torn_uv + vec2(chroma, 0.0), vec2(0.0), vec2(1.0));
		vec2 blue_uv = clamp(torn_uv - vec2(chroma, 0.0), vec2(0.0), vec2(1.0));
		col.r = textureLod(screen_texture, red_uv, 0.0).r;
		col.g = textureLod(screen_texture, torn_uv, 0.0).g;
		col.b = textureLod(screen_texture, blue_uv, 0.0).b;

		float bar_id = floor(uv.y * 42.0);
		float bar_rand = hash11(bar_id * 7.3 + glitch_seed * 5.1);
		if (bar_rand > 0.92) {
			float use_crimson = step(0.96, bar_rand);
			vec3 bar_col = mix(vec3(0.07, 0.04, 0.05), vec3(0.78, 0.16, 0.25), use_crimson);
			col = mix(col, bar_col, 0.55 * glitch_intensity);
		}
	}

	float scan = sin(uv.y * 270.0 * 3.14159265) * 0.5 + 0.5;
	col *= 1.0 - (scan * scanline_alpha);

	vec2 centered = (uv - vec2(0.5)) * vec2(1.35, 1.15);
	float dist = length(centered);
	float vig = smoothstep(0.42, 0.96, dist) * vignette_strength;
	col = mix(col, vec3(0.32, 0.04, 0.09), clamp(vig, 0.0, 0.65));

	COLOR = vec4(col, 1.0);
}
