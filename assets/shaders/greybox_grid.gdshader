// World-space grid for greybox geometry. 1 grid square = grid_size metres,
// so scale and distances read correctly before real art exists.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.5);
uniform vec3 line_color : source_color = vec3(0.32);
uniform float grid_size = 1.0;
uniform float line_width = 0.015;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = world_pos.xy;
	if (n.x > n.y && n.x > n.z) {
		uv = world_pos.zy;
	} else if (n.y > n.z) {
		uv = world_pos.xz;
	}
	vec2 dist = abs(fract(uv / grid_size - 0.5) - 0.5) * grid_size;
	float line = 1.0 - smoothstep(0.0, line_width, min(dist.x, dist.y));
	ALBEDO = mix(base_color, line_color, line);
	ROUGHNESS = roughness_value;
}
