shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Maya's salwar kameez (owner, 3 Dec 2026: plain off-white; "Maya looks very
// funny" when it was clean and beige): the off-white cotton gone grey and
// old, grimy toward the hem, with damp, dirty patches. The garment's UVs are
// box-projected in metres (tools/blender/mpfb_kit.py box_uvs), so on its sides
// UV.y is the height above her feet. [How dirty she is: PROPOSED.]

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform float uv_scale = 3.7635;
uniform vec3 cloth : source_color = vec3(0.72, 0.71, 0.66);
uniform vec3 grime : source_color = vec3(0.3, 0.27, 0.22);
uniform vec3 stain : source_color = vec3(0.42, 0.34, 0.25);
uniform float grime_amount : hint_range(0.0, 1.0) = 0.6;
uniform float hem_height = 0.6;          // metres: dirtier below this
uniform float stain_amount : hint_range(0.0, 1.0) = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += value_noise(p) * amp;
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 weave = texture(albedo_texture, uv).rgb;
	vec3 base = vec3(dot(weave, vec3(0.299, 0.587, 0.114))) * 1.25 * cloth;   // the cotton's grey, not the texture's cream
	float n = fbm(UV * 5.0);
	// UV.y is the height only on the garment's sides (its top faces map x, z).
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float side = 1.0 - smoothstep(0.6, 0.85, abs(world_normal.y));
	float hem = (1.0 - smoothstep(0.08, hem_height, UV.y)) * side;
	float g = clamp(hem * 0.8 + (n - 0.42) * 1.3, 0.0, 1.0) * grime_amount;
	vec3 c = mix(base, base * grime * 1.9, g);
	float s = smoothstep(0.58, 0.72, fbm(UV * 2.6 + vec2(7.3, 1.9))) * stain_amount;
	c = mix(c, c * stain * 1.6, s);
	ALBEDO = c;
	NORMAL_MAP = texture(normal_texture, uv).rgb;
	ROUGHNESS = 0.93 - 0.2 * s;
}
