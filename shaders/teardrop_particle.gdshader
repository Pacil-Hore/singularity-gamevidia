shader_type canvas_item;

// Draws a procedural teardrop silhouette inside the particle quad (no external sprite needed).
// With CPUParticles2D flag_align_y = true, -Y (top) points along velocity.
uniform bool point_forward = true;
uniform float softness : hint_range(0.0, 0.2, 0.01) = 0.04;

void fragment() {
	float y = point_forward ? (1.0 - UV.y) : UV.y;
	float cy = 0.34;
	float r = 0.30;
	float aspect = TEXTURE_PIXEL_SIZE.x / max(TEXTURE_PIXEL_SIZE.y, 0.0001);

	float half_width = 0.0;
	if (y <= cy) {
		float dy = cy - y;
		half_width = sqrt(max(0.0, r * r - dy * dy)) * aspect;
	} else {
		float t = clamp((y - cy) / 0.61, 0.0, 1.0);
		half_width = r * pow(1.0 - t, 1.45) * aspect;
	}

	float dist = abs(UV.x - 0.5);
	float alpha = 1.0 - smoothstep(max(0.0, half_width - softness), half_width + softness, dist);
	COLOR = vec4(COLOR.rgb, COLOR.a * alpha);
}
