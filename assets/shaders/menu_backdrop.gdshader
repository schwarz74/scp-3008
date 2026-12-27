shader_type canvas_item;

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.45, 1.0));

	// Deep Scandinavian blueprint slate gradient
	vec3 col_top = vec3(0.032, 0.056, 0.112);
	vec3 col_bot = vec3(0.018, 0.030, 0.062);
	vec3 base = mix(col_top, col_bot, clamp(uv.y * 1.15, 0.0, 1.0));

	// Subtle architectural aisle blueprint grid (slow liminal drift)
	vec2 grid_uv = uv * vec2(32.0, 18.0) + vec2(TIME * 0.08, TIME * 0.04);
	vec2 f = abs(fract(grid_uv - 0.5) - 0.5) / fwidth(grid_uv);
	float minor_line = 1.0 - min(min(f.x, f.y), 1.0);

	vec2 maj_uv = uv * vec2(8.0, 4.5) + vec2(TIME * 0.02, TIME * 0.01);
	vec2 fm = abs(fract(maj_uv - 0.5) - 0.5) / fwidth(maj_uv);
	float major_line = 1.0 - min(min(fm.x, fm.y), 1.0);

	base += vec3(0.08, 0.18, 0.36) * minor_line * 0.14;
	base += vec3(0.18, 0.36, 0.68) * major_line * 0.18;

	// Soft overhead warm IKEA showroom light bloom + cool blue corner glow
	float warm_glow = exp(-length((uv - vec2(0.28, 0.20)) * vec2(1.4, 1.2)) * 2.6);
	float blue_glow = exp(-length((uv - vec2(0.78, 0.72)) * vec2(1.3, 1.2)) * 2.2);
	base += vec3(0.98, 0.84, 0.16) * warm_glow * (0.075 + 0.015 * sin(TIME * 1.4));
	base += vec3(0.06, 0.35, 0.82) * blue_glow * 0.12;

	// Subtle cinematic vignette
	float vig = smoothstep(0.38, 1.15, dist);
	base *= (1.0 - vig * 0.52);

	COLOR = vec4(base, 1.0);
}
