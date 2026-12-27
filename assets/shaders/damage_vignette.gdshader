shader_type canvas_item;

uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float dir_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float dir_angle : hint_range(-3.14159, 3.14159) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	vec2 aspect_uv = vec2(centered.x * 1.7777, centered.y);
	float dist = length(centered) * 1.42;

	// Organic edge breakup so the damage flash looks visceral rather than flat
	float n = noise2(UV * 12.0 + vec2(TIME * 0.6, -TIME * 0.4)) * 0.22;
	float edge_mask = smoothstep(0.32, 1.05, dist + n);

	// 1. Immediate hit flash (vivid crimson border + subtle full-screen red wash)
	float hit_alpha = flash_intensity * (edge_mask * 0.78 + 0.16);
	vec3 hit_col = vec3(0.88, 0.06, 0.05);

	// 2. Low-health heartbeat pulsing dark crimson border
	float pulse = 0.62 + 0.38 * sin(TIME * 5.2);
	float low_alpha = low_hp_intensity * pulse * smoothstep(0.42, 1.08, dist + n * 0.8) * 0.68;
	vec3 low_col = vec3(0.56, 0.02, 0.03);

	// 3. Directional hit arc around the center crosshair pointing toward attacker
	float arc_alpha = 0.0;
	if (dir_intensity > 0.001) {
		float r = length(aspect_uv);
		float ring = smoothstep(0.11, 0.145, r) * (1.0 - smoothstep(0.185, 0.23, r));
		// Convert UV direction so 0 rad = top (-Y), +PI/2 = right (+X), PI = bottom (+Y)
		float frag_angle = atan(aspect_uv.x, -aspect_uv.y);
		float diff = abs(atan(sin(frag_angle - dir_angle), cos(frag_angle - dir_angle)));
		float wedge = 1.0 - smoothstep(0.28, 0.78, diff);
		arc_alpha = ring * wedge * dir_intensity * 0.92;
	}
	vec3 arc_col = vec3(1.0, 0.16, 0.12);

	float total_alpha = clamp(hit_alpha + low_alpha + arc_alpha, 0.0, 0.92);
	vec3 blended = (hit_col * hit_alpha + low_col * low_alpha + arc_col * arc_alpha) / max(hit_alpha + low_alpha + arc_alpha, 0.0001);
	COLOR = vec4(blended, total_alpha);
}
