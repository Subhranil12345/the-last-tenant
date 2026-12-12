shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, alpha_to_coverage;
// Hair, brows and lashes on cards (MetaHuman's groom cards, fitted to each
// head by tools/blender/mh_kit.py fit_to_head; colour and coverage from the
// groom's card atlas, tools/textures/make_people_maps.py). Cut out where the
// strands are not, the cut's edge smoothed by alpha to coverage (MSAA is on
// in project.godot); the light runs along the strands (anisotropy across
// the cards' U: the atlas's strands run along V). The far side of a card
// is a little darker (hair shades itself).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.42;
uniform float specular : hint_range(0.0, 1.0) = 0.45;
uniform float anisotropy_amount : hint_range(-1.0, 1.0) = 0.65;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.33;
uniform float back_darken : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec4 c = texture(albedo_texture, UV);
	vec3 albedo = c.rgb * tint;
	if (!FRONT_FACING) {
		albedo *= 1.0 - back_darken;
	}
	ALBEDO = albedo;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = alpha_cut;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_texture, 0));
	ROUGHNESS = roughness;
	SPECULAR = specular;
	ANISOTROPY = anisotropy_amount;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
}
