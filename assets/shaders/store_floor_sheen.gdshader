shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo_tint : source_color = vec4(0.75, 0.75, 0.75, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.28;
uniform float base_roughness : hint_range(0.05, 1.0) = 0.48;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.85;
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_pos_v;

void vertex() {
	world_pos_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wuv = world_pos_v.xz * uv_scale;
	vec3 tex_col = texture(albedo_tex, wuv).rgb;
	float r_tex = texture(roughness_tex, wuv).r;

	// Subtle large-scale store floor scuff / polish variation across aisles
	float macro_var = 0.94 + 0.06 * sin(world_pos_v.x * 0.22 + sin(world_pos_v.z * 0.19));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	ALBEDO = tex_col * albedo_tint.rgb * macro_var;
	NORMAL_MAP = texture(normal_tex, wuv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	// Overhead lights reflect softly across waxed tiles & polished store floors at grazing angles
	ROUGHNESS = clamp(mix(base_roughness, base_roughness * r_tex * 1.25, 0.65) - fres * sheen_strength * 0.22, 0.14, 0.96);
	SPECULAR = 0.52 + sheen_strength * 0.25;
}
