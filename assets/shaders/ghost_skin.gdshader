shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, sss_mode_skin;
// Maya's ghost (owner, 3 Dec 2026: "pale skin"): her skin texture
// drained of its colour and cooled, with a faint cold rim that keeps her
// outline in the dark without her glowing. Her black eyes use a separate
// unshaded material.
// Detail pass (owner, 11 Dec 2026: "high quality and detailed"): the skin's
// own normal and roughness maps (MetaHuman's, tools/textures/make_people_maps.py), pores
// tiled over them, and light scattered under the skin. Every one of them is
// neutral by default.
// Also the living skins: Maya alive (maya_alive_skin) and the investigator
// (protagonist_skin), with no tint, pallor or rim.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.86, 0.9, 0.96);
uniform float desaturate : hint_range(0.0, 1.0) = 0.8;
uniform float whiten : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.05;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform vec3 rim_color : source_color = vec3(0.55, 0.65, 0.8);
uniform float rim_strength = 0.2;
uniform float rim_power = 3.0;
// A little light of her own, so the dark never quite hides her.
uniform float glow = 0.0;
// The baked detail (normal: OpenGL, Y up; roughness: grey, multiplies `roughness` x 1.7).
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform bool use_roughness_texture = false;
// Pores: a small normal map repeated `pore_scale` times across the UVs.
uniform sampler2D pore_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float pore_scale = 28.0;
uniform float pore_strength : hint_range(0.0, 1.0) = 0.0;
// Light scattered under the skin (0 none).
uniform float sss_strength : hint_range(0.0, 1.0) = 0.0;

vec3 unpack(vec3 n, float k) {
	vec3 t = n * 2.0 - 1.0;
	t.xy *= k;
	return t;
}

void fragment() {
	vec3 c = texture(albedo_texture, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desaturate);
	c = mix(c, vec3(1.0), whiten);
	ALBEDO = c * tint * brightness;
	float r = roughness;
	if (use_roughness_texture) {
		r = clamp(texture(roughness_texture, UV).r * roughness * 1.7, 0.05, 1.0);
	}
	ROUGHNESS = r;
	vec3 base = unpack(texture(normal_texture, UV).rgb, normal_strength);
	vec3 pore = unpack(texture(pore_texture, UV * pore_scale).rgb, pore_strength);
	vec3 n = normalize(vec3(base.xy + pore.xy, base.z * pore.z));      // whiteout blend
	NORMAL_MAP = n * 0.5 + 0.5;
	// Preserve the dark makeup and recesses while scattering light on pale skin.
	SSS_STRENGTH = sss_strength * mix(.52,1.,smoothstep(.055,.42,l));
	vec3 skin_normal = normalize(TANGENT*n.x + BINORMAL*n.y + NORMAL*n.z);
	float rim = pow(1.0 - clamp(dot(normalize(mix(NORMAL,skin_normal,.25)), VIEW), 0.0, 1.0), rim_power);
	// No rim where the skin is painted dark under her hair (the scalp seen
	// from above is all grazing angles: it lit up grey, 11 Dec 2026).
	rim *= smoothstep(0.08, 0.3, l);
	EMISSION = rim_color * rim * rim_strength + ALBEDO * glow;
}
