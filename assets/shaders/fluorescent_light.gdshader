shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 tube_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 2.6;
uniform float flicker_strength : hint_range(0.0, 1.0) = 0.0;
uniform float phase_offset = 0.0;

void fragment() {
	// Subtle realistic 60Hz fluorescent ballast shimmer + dusk sputtering
	float hum = 0.97 + 0.03 * sin(TIME * 38.0 + phase_offset);
	float sputter = 1.0;
	if (flicker_strength > 0.01) {
		float w = sin(TIME * 27.0 + phase_offset * 3.1) * sin(TIME * 11.3 + phase_offset);
		sputter = mix(1.0, step(-0.25, w) * 0.78 + 0.22, flicker_strength);
	}
	// Brighter center core along tube curvature (Fresnel falloff)
	float fres = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.6);
	float tube_profile = 0.65 + 0.35 * fres;

	ALBEDO = mix(vec3(0.42, 0.44, 0.46), vec3(0.96, 0.97, 0.99), clamp(emission_energy * 0.5, 0.0, 1.0));
	ROUGHNESS = 0.18;
	EMISSION = tube_color.rgb * emission_energy * hum * sputter * tube_profile;
}
