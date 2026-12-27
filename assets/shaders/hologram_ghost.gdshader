shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 tint_color : source_color = vec4(0.20, 0.92, 0.48, 0.45);

void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float scan = 0.5 + 0.5 * sin(FRAGCOORD.y * 0.45 - TIME * 7.5);
	float pulse = 0.86 + 0.14 * sin(TIME * 4.2);
	float alpha = clamp(tint_color.a * (0.48 + 0.32 * scan + 0.85 * fresnel) * pulse, 0.12, 0.88);
	ALBEDO = tint_color.rgb * (1.0 + fresnel * 1.1 + scan * 0.15);
	ALPHA = alpha;
}
