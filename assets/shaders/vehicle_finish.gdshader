shader_type spatial;

uniform vec4 paint : source_color;
uniform sampler2D wear : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying float elevation;

void vertex() {
	elevation = VERTEX.y;
}

void fragment() {
	vec3 scuff = texture(wear,UV*1.42).rgb;
	float grit = (1.0-smoothstep(0.14,0.68,elevation)) * (1.0-scuff.r);
	float chips = 1.0-smoothstep(0.04,0.23,scuff.g);
	ALBEDO = mix(paint.rgb * (0.68+0.42*scuff.r), scuff * 0.29, 0.48*chips);
	ALBEDO = mix(ALBEDO,vec3(.052,.041,.031),grit*.75);
	NORMAL_MAP = texture(grain, UV*1.42).rgb;
	NORMAL_MAP_DEPTH = .47;
	METALLIC = .26;
	ROUGHNESS = .21 + .23*chips + .24*grit;
	CLEARCOAT = .53;
	CLEARCOAT_ROUGHNESS = .18;
}
