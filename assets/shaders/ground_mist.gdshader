shader_type fog;
// Mist lying low over the roads and the yard (owner, 4 Dec 2026: "enhance the
// graphics for the outside environment and make the vibe more spooky";
// tools/greybox/gen_street.py MIST). Patchy, thickest at the ground and gone
// by head height, drifting slowly along the street, so the sodium lamps and
// the torch light it in pools and banks. It adds to the level's volumetric
// fog (levels/part1/part1.tscn), which colours it; a FogVolume with negative
// density keeps it out of Maya's building.

uniform float density = 0.2;
uniform vec3 albedo : source_color = vec3(0.8, 0.84, 0.92);
// Fraction of the volume's height where the mist has thinned to nothing.
uniform float thin_by = 0.85;
// Metres of soft edge at the volume's sides.
uniform float edge_fade = 2.0;
// Noise features per metre, and how far the patches drift per second (m/s).
uniform float frequency = 0.3;
uniform vec3 drift = vec3(0.35, 0.0, 0.12);
// How much of the ground the mist covers (0 = clear, 1 = solid).
uniform float coverage : hint_range(0.0, 1.0) = 0.45;


float hash(ivec3 c) {
	uvec3 q = uvec3(c + ivec3(1 << 20));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u) ^ (q.z * 2798796415u);
	h = h * 747796405u + 2891336453u;
	h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
	h = (h >> 22u) ^ h;
	return float(h) * (1.0 / 4294967295.0);
}


float vnoise(vec3 p) {
	ivec3 i = ivec3(floor(p));
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float x00 = mix(hash(i), hash(i + ivec3(1, 0, 0)), u.x);
	float x10 = mix(hash(i + ivec3(0, 1, 0)), hash(i + ivec3(1, 1, 0)), u.x);
	float x01 = mix(hash(i + ivec3(0, 0, 1)), hash(i + ivec3(1, 0, 1)), u.x);
	float x11 = mix(hash(i + ivec3(0, 1, 1)), hash(i + ivec3(1, 1, 1)), u.x);
	return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}


void fog() {
	vec3 p = (WORLD_POSITION - drift * TIME) * frequency;
	p.y *= 2.5;                                    // banks are wider than they are tall
	float n = 0.65 * vnoise(p) + 0.35 * vnoise(p * 2.3 + vec3(5.2, 1.3, 7.9));
	float patches = smoothstep(1.0 - coverage - 0.2, 1.0 - coverage + 0.2, n);
	float height = 1.0 - smoothstep(0.0, thin_by, UVW.y);
	float edge = clamp(-SDF / max(edge_fade, 0.001), 0.0, 1.0);
	DENSITY = density * patches * height * height * edge;
	ALBEDO = albedo;
}
