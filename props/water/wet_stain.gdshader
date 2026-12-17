shader_type spatial;
// A wet patch: a stain soaking through a ceiling, a puddle on a floor
// (props/water/ceiling_drip.gd). Drawn on a square plane, but only a soft,
// uneven round blot of it shows: darker and glossy where it is wettest, its
// edge wandering. `wet` 0..1 grows it.
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 colour : source_color = vec3(0.02, 0.022, 0.025);
uniform float opacity : hint_range(0.0, 1.0) = 0.75;
uniform float gloss : hint_range(0.0, 1.0) = 0.95;
uniform float seed = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	// The edge wanders with the angle (two octaves), the middle is wettest.
	float edge = 0.78 + 0.14 * noise(vec2(angle * 2.2 + seed, seed)) + 0.07 * noise(vec2(angle * 6.0 - seed, 1.7 * seed));
	float r = length(p) / edge;
	float a = 1.0 - smoothstep(0.82, 1.0, r);
	a *= 0.75 + 0.25 * (1.0 - smoothstep(0.0, 0.9, r));
	if (a < 0.02) {
		discard;
	}
	ALBEDO = colour;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = 0.85;
	ALPHA = a * opacity;
}
