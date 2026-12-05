shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float transition_seed = 0.0;
uniform bool covering = true;
uniform vec4 ink_color : source_color = vec4(0.035, 0.035, 0.05, 1.0);
uniform vec4 spark_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 pixel_grid = SCREEN_PIXEL_SIZE * 20.0;
	vec2 cell = floor(SCREEN_UV / pixel_grid);
	float t = TIME;
	float cell_hash = hash21(cell + vec2(transition_seed, transition_seed * 0.73) + vec2(sin(t * 2.1), cos(t * 1.7)) * 0.8);
	float seed_phase = transition_seed * 0.013;
	float row_wave = sin(cell.y * 0.63 + t * 3.2 + seed_phase) * 0.045;
	float pixel_drift = sin(cell.x * 0.47 - cell.y * 0.31 + t * 4.0 + seed_phase * 1.7) * 0.035;
	float row_jitter = (hash21(vec2(cell.y + transition_seed, 17.0)) - 0.5) * 0.12 + row_wave;
	float threshold = clamp(SCREEN_UV.x + row_jitter + pixel_drift + (cell_hash - 0.5) * 0.06, 0.001, 0.999);
	float covered = covering ? step(threshold, progress) : step(progress, threshold);
	float edge_distance = abs(threshold - progress);
	float spark_seed = hash21(cell + vec2(transition_seed * 1.31, transition_seed * 0.47) + vec2(floor(t * 5.0) * 0.37, floor(t * 5.0) * 0.73));
	float spark_pulse = 0.72 + 0.28 * sin(t * 9.0 + cell.x * 1.7 + cell.y * 2.3 + seed_phase);
	float spark = step(0.84, spark_seed) * spark_pulse * (1.0 - smoothstep(0.025, 0.15, edge_distance));
	vec3 color = mix(ink_color.rgb, spark_color.rgb, spark);
	COLOR = vec4(color, covered);
}
