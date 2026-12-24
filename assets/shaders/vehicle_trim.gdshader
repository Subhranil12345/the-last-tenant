shader_type spatial;
uniform sampler2D detail : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool lens;
uniform bool rubber;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec3 n = texture(detail, UV*3.).rgb;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = rubber ? .85 : .22;
	ALBEDO = vec3(.015,.021,.029);
	ROUGHNESS = .14;
	METALLIC = .48;
	if (rubber) {
		ALBEDO = vec3(.017)*(.65+n.g);
		ROUGHNESS = .56+.22*n.g;
		METALLIC = .0;
	} else if (lens) {
		float ribs = cos(local.z*820.)*.5+.5;
		ALBEDO = vec3(.24,.24,.21) + .24*ribs;
		ROUGHNESS = .18+.24*ribs;
	} else {
		float bead = smoothstep(.59,.72,n.g);
		ROUGHNESS += .22*bead;
		ALBEDO += .021*bead;
	}
}
