shader_type spatial;
render_mode cull_disabled;

// Preserve the scanned base colour, baked occlusion and normal map. Sample
// dirt in object space so it travels with a chair or an opening drawer.
uniform sampler2D base_map : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D packed_map : hint_default_white,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grime : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tint : source_color = vec4(1.);
varying vec3 at;
varying vec3 face;
void vertex() {
	at = VERTEX;
	face = NORMAL;
}
void fragment() {
	vec3 orm = texture(packed_map,UV).rgb;
	vec3 base = texture(base_map,UV).rgb*tint.rgb;
	vec2 projection = abs(face.y) > .68 ? at.xz : vec2(at.x+at.z,at.y);
	float marks = texture(grime,projection*.82).g;
	float grime_mask = 1.-smoothstep(.04,.31,marks);
	float feet = 1.-smoothstep(.08,.48,at.y + .23*marks);
	float dust = smoothstep(.41,.94,face.y)*mix(.09,.28,grime_mask);
	vec3 discoloured = base*vec3(.81,.735,.574);
	discoloured *= mix(vec3(1.),vec3(.33,.34,.25),grime_mask*(.59+.39*feet));
	discoloured *= 1.-feet*.32;
	ALBEDO = mix(discoloured,vec3(.163,.134,.098),dust);
	AO = orm.r;
	ROUGHNESS = mix(orm.g,.92,.47+dust);
	METALLIC = orm.b;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL_MAP = texture(normal_map,UV).rgb;
}
