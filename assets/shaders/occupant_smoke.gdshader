shader_type spatial;
// The Occupant's smoke (owner, 18 Dec 2026: "the black ghost should look
// menacing"): a second pass over every surface of it, drawn a little outside
// its body (along the normal, after skinning), where dark wisps rise off its
// outline and thin away. Strongest edge-on, so its silhouette smoulders;
// nothing over the middle of it facing him. Unshaded black: it hides light,
// it gives none.
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;

uniform vec3 colour : source_color = vec3(0.0, 0.0, 0.004);
// How far out from its body the smoke starts (metres).
uniform float grow = 0.03;
uniform float density : hint_range(0.0, 1.0) = 0.85;
uniform float scale = 9.0;
uniform float rise_speed = 0.25;

varying vec3 world;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				   mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				   mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	VERTEX += NORMAL * grow;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec3 p = world * scale - vec3(0.0, TIME * rise_speed * scale, 0.0);
	float n = noise(p) * 0.55 + noise(p * 2.3 + vec3(7.0)) * 0.3 + noise(p * 5.1 - vec3(3.0)) * 0.15;
	ALBEDO = colour;
	ALPHA = smoothstep(0.38, 0.8, n) * pow(edge, 1.4) * density;
}
