shader_type spatial;
uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local_point;
varying flat float product;

void vertex() {
	local_point = VERTEX;
	product = INSTANCE_CUSTOM.x;
}

void fragment() {
	float u = .5 + atan(local_point.x, local_point.z) / 3.141593;
	float v = .5 - local_point.y;
	vec2 label = vec2((product + .01 + .98 * fract(u)) / 6., v);
	vec3 print_ink = texture(artwork, label).rgb;
	float rim = smoothstep(.44, .456, abs(local_point.y));
	ALBEDO = mix(print_ink, vec3(.66, .69, .72), rim);
	METALLIC = mix(.16, .8, rim);
	ROUGHNESS = .28;
	EMISSION = ALBEDO * (.32 + .26 * (1. - v));
}
