shader_type canvas_item;

// Inspector-exposed parameters for the dotted paper pattern.
uniform float tile_size : hint_range(2.0, 64.0, 1.0) = 8.0;
uniform float dot_size : hint_range(1.0, 8.0, 1.0) = 1.0;
uniform vec4 background_color : source_color = vec4(0.97, 0.96, 0.94, 1.0);
uniform vec4 dot_color : source_color = vec4(0.75, 0.74, 0.72, 1.0);

varying vec2 world_pos;

void vertex() {
	// Transform vertex into world/canvas coordinates so dots stay aligned with the tile grid.
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 pixel = floor(world_pos);
	vec2 cell_pos = mod(pixel, tile_size);
	bool in_dot = cell_pos.x < dot_size && cell_pos.y < dot_size;
	COLOR = in_dot ? dot_color : background_color;
}
