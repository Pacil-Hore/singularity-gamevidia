shader_type canvas_item;

// Inspector-exposed parameters for the dotted paper pattern.
uniform float tile_size : hint_range(2.0, 128.0, 1.0) = 32.0;
uniform float dot_size : hint_range(1.0, 8.0, 0.5) = 2.0;
uniform vec4 background_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 dot_color : source_color = vec4(0.5, 0.5, 0.5, 0.25);

varying vec2 world_pos;

void vertex() {
	// Transform vertex into world/canvas coordinates so dots stay aligned with the tile grid.
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Center each dot symmetrically on exact tile corners (0, 0), (tile_size, 0), etc.
	vec2 grid_dist = abs(mod(world_pos + tile_size * 0.5, tile_size) - tile_size * 0.5);
	float half_dot = dot_size * 0.5;
	bool in_dot = grid_dist.x < half_dot && grid_dist.y < half_dot;
	COLOR = in_dot ? dot_color : background_color;
}
