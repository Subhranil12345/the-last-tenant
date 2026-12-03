shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Maya's ghost (owner, 3 Dec 2026: "pale skin"): MakeHuman's skin texture
// drained of its colour and cooled, with a faint cold rim that keeps her
// outline in the dark without her glowing. Her eyes use it too, whitened
// (milky, dead eyes). [Her look beyond the approved pale skin, black hair and
// off-white salwar kameez is PROPOSED.]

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

void fragment() {
	vec3 c = texture(albedo_texture, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desaturate);
	c = mix(c, vec3(1.0), whiten);
	ALBEDO = c * tint * brightness;
	ROUGHNESS = roughness;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color * rim * rim_strength + ALBEDO * glow;
}
