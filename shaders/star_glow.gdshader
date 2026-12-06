shader_type canvas_item;
render_mode blend_add;

uniform vec4 glow_color : source_color = vec4(1.0, 0.985, 0.92, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 0.58;
uniform float pulse : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);

	// Tight soft halo right around the star without flooding the screen.
	float radial = exp(-r * 5.2) * 0.52 + exp(-r * 2.9) * 0.24;

	// Subtle 4-way cardinal diffraction flare matching a 4-point celestial star.
	float flare_h = exp(-abs(p.y) * 20.0) * exp(-abs(p.x) * 3.8);
	float flare_v = exp(-abs(p.x) * 20.0) * exp(-abs(p.y) * 3.8);
	float flare = (flare_h + flare_v) * 0.18;

	float edge = smoothstep(1.0, 0.55, r);
	float alpha = clamp((radial + flare) * edge * intensity * pulse, 0.0, 0.85);
	COLOR = vec4(glow_color.rgb, glow_color.a * alpha);
}
