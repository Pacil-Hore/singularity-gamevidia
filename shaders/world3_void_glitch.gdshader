shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.22;
uniform float glitch_intensity : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float glitch_seed : hint_range(0.0, 1000.0, 0.1) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = textureLod(screen_texture, uv, 0.0).rgb;

	if (glitch_intensity > 0.001) {
		// Pixelated mosaic block quantization on selected bands
		float band = floor(uv.y * 16.0);
		float band_r = hash11(band * 5.7 + glitch_seed * 11.3);
		vec2 sample_uv = uv;
		if (band_r > 0.58) {
			vec2 grid = vec2(60.0, 34.0);
			sample_uv = floor(uv * grid) / grid;
			float tear = (hash11(band * 2.9 + glitch_seed) - 0.5) * 0.05 * glitch_intensity;
			sample_uv.x = clamp(sample_uv.x + tear, 0.0, 1.0);
		}
		col = textureLod(screen_texture, sample_uv, 0.0).rgb;

		// Black/white mosaic block corruption & tiny purple/gold sparks
		vec2 cell = floor(uv * vec2(60.0, 34.0));
		float cell_r = hash21(cell + vec2(glitch_seed, glitch_seed * 0.7));
		if (cell_r > 0.965) {
			col = mix(col, vec3(0.02, 0.02, 0.03), 0.9 * glitch_intensity);
		} else if (cell_r > 0.945) {
			col = mix(col, vec3(0.96, 0.95, 0.92), 0.75 * glitch_intensity);
		} else if (cell_r > 0.936) {
			vec3 spark = step(0.9405, cell_r) > 0.5 ? vec3(1.0, 0.82, 0.40) : vec3(0.62, 0.31, 0.87);
			col = mix(col, spark, 0.85 * glitch_intensity);
		}
	}

	vec2 centered = (uv - vec2(0.5)) * vec2(1.3, 1.15);
	float dist = length(centered);
	float vig = smoothstep(0.45, 0.98, dist) * vignette_strength;
	col = mix(col, vec3(0.015, 0.012, 0.025), clamp(vig, 0.0, 0.6));

	COLOR = vec4(col, 1.0);
}
