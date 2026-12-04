// A drawn curtain that a lamp in the room shows through (owner, 4 Dec 2026:
// 307's bedroom, "a real curtain lit through the fabric"). The cloth is shaded
// like the kit's curtains (albedo, ORM and normal maps) and seen from both
// sides; light from behind comes through it (BACKLIGHT). From outside (the
// windows kit's curtains face out of the room, so outside is their front) it
// also glows with the lamp, in its own weave: `glow` is set by the lamp
// (PoweredLight.glow_through), 0 when it is off. From inside it is a curtain
// with a lamp in front of it, and does not glow.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 albedo_color : source_color = vec4(0.9, 0.86, 0.78, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(3.7635, 3.7635);
uniform vec4 backlight_color : source_color = vec4(0.62, 0.52, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.56, 1.0);
uniform float glow = 0.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 cloth = texture(albedo_texture, uv).rgb * albedo_color.rgb;
	vec3 orm = texture(orm_texture, uv).rgb;
	ALBEDO = cloth;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_texture, uv).rgb;
	BACKLIGHT = backlight_color.rgb;
	if (FRONT_FACING) {
		EMISSION = cloth * glow_color.rgb * glow;
	}
}
