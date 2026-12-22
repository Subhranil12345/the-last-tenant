shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D linen : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dye : source_color;
uniform float blacken = 0.0;

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	vec2 cloth = p * vec2(2.4, 4.6);
	vec3 yarn = texture(linen, cloth).rgb;
	float wear = texture(linen, cloth * 0.26 + 0.42).g;
	vec3 fabric = dye * (0.29 + yarn * 1.6);
	float hem = min(0.5 - abs(p.x), min(p.y, 1.0 - p.y) * 2.0);
	float pocket = max(abs(p.x - 0.15) - 0.19, (abs(p.y - 0.32) - 0.115) * 1.9);
	float seam = min(abs(hem - 0.028), abs(pocket));
	fabric *= (0.74 + 0.26 * smoothstep(0.0, 0.012, abs(pocket))) * (0.62 + 0.38 * smoothstep(0.035, 0.05, hem));
	float piping = 1.0 - smoothstep(0.002, 0.006, seam);
	float belt = 1.0 - smoothstep(0.024, 0.031, abs(p.y - 0.507));
	fabric *= 1.0 + 0.8 * piping - 0.43 * belt;
	float mottle = texture(linen, p * vec2(0.6, 1.2) + 0.7).r;
	float grime = smoothstep(0.29, 0.77, mottle + 0.45 * wear - 0.7 * p.y);
	fabric = mix(fabric, fabric * vec3(0.4, 0.31, 0.25), grime);
	float soak = smoothstep(1.065 - blacken * 1.24, 1.18 - blacken * 1.24, p.y + (wear - 0.5) * 0.095);
	ALBEDO = mix(fabric, vec3(0.002), soak);
	NORMAL_MAP = texture(weave, cloth).rgb;
	ROUGHNESS = mix(0.9, 0.34, soak);
	SPECULAR = 0.12;
}
