shader_type canvas_item;

// Architectural drafting-paper grid with minor tile dots and subtle major crosshairs.
uniform float tile_size : hint_range(2.0, 128.0, 1.0) = 32.0;
uniform float dot_size : hint_range(1.0, 8.0, 0.5) = 2.0;
uniform float major_interval : hint_range(2.0, 16.0, 1.0) = 4.0;
uniform vec4 background_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 dot_color : source_color = vec4(0.28, 0.26, 0.22, 0.32);
uniform vec4 major_line_color : source_color = vec4(0.24, 0.22, 0.18, 0.06);
uniform vec4 crosshair_color : source_color = vec4(0.22, 0.20, 0.16, 0.36);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 grid_dist = abs(mod(world_pos + tile_size * 0.5, tile_size) - tile_size * 0.5);
	float half_dot = dot_size * 0.5;
	bool in_dot = grid_dist.x < half_dot && grid_dist.y < half_dot;

	float major_step = tile_size * major_interval;
	vec2 major_dist = abs(mod(world_pos + major_step * 0.5, major_step) - major_step * 0.5);
	bool on_major_line = major_dist.x < 0.65 || major_dist.y < 0.65;
	bool in_crosshair = (major_dist.x < 4.0 && major_dist.y < 0.85) || (major_dist.y < 4.0 && major_dist.x < 0.85);

	vec4 col = background_color;
	if (on_major_line) {
		col = mix(col, major_line_color, major_line_color.a);
	}
	if (in_dot) {
		col = dot_color;
	}
	if (in_crosshair) {
		col = crosshair_color;
	}
	COLOR = col;
}
