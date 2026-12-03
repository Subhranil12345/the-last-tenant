shader_type spatial;
render_mode world_vertex_coords, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Trunk and branches of the street trees: the Poly Haven bark set (albedo,
// ORM, normal map), bent by the same wind as the leaf cards
// (tree_wind.gdshaderinc) so leaves and branches move together. Below the
// wind's bend_start (2.4 m) nothing moves, so the trunk's collision still
// matches what is drawn.

#include "res://assets/shaders/tree_wind.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_colour : source_color = vec4(1.0);

void vertex() {
	VERTEX = tree_wind_bend(VERTEX, NODE_POSITION_WORLD, TIME);
}

void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb * albedo_colour.rgb;
	vec3 orm = texture(orm_texture, UV).rgb;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
}
