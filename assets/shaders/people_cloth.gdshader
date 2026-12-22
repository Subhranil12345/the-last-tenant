shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// The people's clothes (MetaHuman rebuild, owner 12 Dec 2026: "as realistic
// as possible"; tools/blender/mh_clothes.py makes the garments). A Poly Haven
// fabric (CC0: assets/textures/cloth_*) tiled at its real size over the
// garment's metre UVs. Its colour is the material's: `tint` with the fabric's
// own light and dark (its weave, its wear) laid over it, so one fabric serves
// any colour; `keep_colour` keeps the fabric's own colour (denim).
// The garments are single shells (not thickened), so both sides are drawn,
// the inside darker. `wet`: rain soaked in (darker, glossier).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Repeats per metre (1 / the texture's real size).
uniform float uv_scale = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool keep_colour = false;
// The fabric texture's mean brightness: tint * (texel / mean) keeps its
// variation round the tint (tools/godot/write_people_materials.py measures it).
uniform float texture_mean = 0.5;
uniform float variation : hint_range(0.0, 1.5) = 1.0;
uniform float roughness_scale = 1.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float inside_darken : hint_range(0.0, 1.0) = 0.6;
// How much it shines (Godot's default 0.5). Dark, dull cloth needs less, or
// its sheen outweighs its colour and it reads as satin (the Occupant's clothes,
// 13 Dec 2026).
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
// Moves the shell out (+) or in (-) along its normals, in metres: layers posed
// away from the pose they were fitted in poke through one another
// (props/mannequin/mannequin.gd LAYERS).
uniform float swell = 0.0;

void vertex() {
	VERTEX += NORMAL * swell;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 t = texture(albedo_texture, uv).rgb;
	vec3 c;
	if (keep_colour) {
		c = t * tint;
	} else {
		float l = dot(t, vec3(0.2126, 0.7152, 0.0722));
		c = tint * mix(1.0, clamp(l / max(texture_mean, 0.01), 0.3, 2.0), variation);
	}
	vec3 orm = texture(orm_texture, uv).rgb;
	float rough = clamp(orm.g * roughness_scale, 0.04, 1.0);
	c *= mix(1.0, 0.62, wet);
	rough = mix(rough, 0.22, wet);
	if (!FRONT_FACING) {
		c *= 1.0 - inside_darken;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = specular_amount;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = texture(normal_texture, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
}
