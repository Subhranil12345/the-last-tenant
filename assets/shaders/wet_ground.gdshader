shader_type spatial;
// Outdoor ground after the evening's rain (owner, 4 Dec 2026: "enhance the
// graphics for the outside environment and make the vibe more spooky"): the
// road and the pavements dark with wet, and water standing in their low
// places, flat and shining, so the sodium lamps, the lit windows and the moon
// lie in it. Written by tools/textures/fetch_polyhaven.py (WET); the dry
// surface is exactly the ORMMaterial3D it replaces: a CC0 Poly Haven set
// projected in world space (uv1_world_triplanar), albedo x tint, roughness
// from the ORM's green channel, no metal, the normal map at full strength.
//
// The water: a warped fbm over the ground's world XZ; where it rises past
// `puddle_level` the ground is under water. A pool has a shoreline, not a
// gradient (its edge is under a centimetre wide, wider only where a pixel
// covers more), the ground seen through it is darker the deeper it stands, and
// its surface is flat and nearly a mirror. Round it the ground is wetter for a
// hand's width. Only on surfaces facing up (not kerb faces).
//
// Drizzle (owner, 5 Dec 2026: "cloudy and rainy or rather drizzles"):
// rain_ripples > 0 rings the pools with falling drops, small rings spreading
// and fading, two staggered layers of them (ripple_density drops' places per
// metre, each struck ripple_rate times a second). 0 = still water, as before.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 albedo_tint : source_color = vec3(1.0);
// Texture repeats per metre (the set's real-world size: 1 / size_m).
uniform float texture_scale = 0.3333;

// 0 = dry, 1 = soaked: how dark and how glossy the whole surface is.
uniform float dampness : hint_range(0.0, 1.0) = 0.6;
// Where the water stands: 0 = nowhere, ~0.5 = a few pools, 1 = flooded.
uniform float puddles : hint_range(0.0, 1.0) = 0.35;
// Pool size: noise features per metre (lower = bigger pools).
uniform float puddle_frequency = 0.32;
// Moves the pattern, so two materials' pools do not line up.
uniform vec2 puddle_seed = vec2(0.0, 0.0);
// Rain-darkened colour of the ground seen through deep water.
uniform vec3 water_murk : source_color = vec3(0.045, 0.045, 0.05);
// How strongly the drizzle rings the pools (0 = still).
uniform float rain_ripples : hint_range(0.0, 1.0) = 0.0;
uniform float ripple_density = 5.0;
uniform float ripple_rate = 0.8;

varying vec3 triplanar_pos;
varying vec3 power_normal;
varying vec3 world_pos;
varying vec3 world_nrm;


void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	world_nrm = n;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// As BaseMaterial3D does for uv1_world_triplanar (blend sharpness 1).
	TANGENT = vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z);
	TANGENT = inverse(MODEL_NORMAL_MATRIX) * normalize(TANGENT);
	BINORMAL = vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z);
	BINORMAL = inverse(MODEL_NORMAL_MATRIX) * normalize(BINORMAL);
	power_normal = abs(n);
	power_normal /= dot(power_normal, vec3(1.0));
	triplanar_pos = world_pos * texture_scale * vec3(1.0, -1.0, 1.0);
}


vec4 triplanar(sampler2D tex) {
	return texture(tex, triplanar_pos.xy) * power_normal.z
			+ texture(tex, triplanar_pos.xz) * power_normal.y
			+ texture(tex, triplanar_pos.zy * vec2(-1.0, 1.0)) * power_normal.x;
}


// Integer hash of a lattice point (as in weathered_plaster.gdshader: a float
// hash shows square seams at large coordinates).
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + ivec2(1 << 20));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = h * 747796405u + 2891336453u;
	h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
	h = (h >> 22u) ^ h;
	return float(h) * (1.0 / 4294967295.0);
}


float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}


float fbm(vec2 p) {
	const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		p = R * p * 2.03 + vec2(17.1, 9.7);
		amp *= 0.5;
	}
	return sum / 0.9375;
}


// The slope (d height / d x, d height / d z) of the rings at `p` (in drop
// places): each place has one drop, struck once per cycle at its own moment,
// whose ring spreads to half a place and fades.
vec2 ripple(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 d = fract(p) - 0.5 - (vec2(hash(cell + 13.0), hash(cell + 29.0)) - 0.5) * 0.4;
	float phase = fract(t + hash(cell + 71.0));
	float r = max(length(d), 1e-4);
	float x = r - phase * 0.45;
	float slope = cos(x * 62.8) * smoothstep(0.06, 0.0, abs(x)) * (1.0 - phase) * (1.0 - phase);
	return d / r * slope;
}


float warped(vec2 p, float warp) {
	vec2 w = vec2(vnoise(p * 0.7 + 3.3), vnoise(p * 0.7 + vec2(41.7, 8.1))) - 0.5;
	return fbm(p + w * warp);
}


void fragment() {
	vec3 albedo = triplanar(albedo_texture).rgb * albedo_tint;
	vec3 orm = triplanar(orm_texture).rgb;
	vec3 nmap = triplanar(normal_texture).rgb;
	float rough = orm.g;

	// Rained on: porous ground darkens and takes a sheen.
	albedo *= mix(1.0, 0.62, dampness);
	rough = mix(rough, rough * 0.45 + 0.08, dampness);

	float up = smoothstep(0.8, 0.95, world_nrm.y);
	if (puddles > 0.0 && up > 0.0) {
		vec2 p = world_pos.xz * puddle_frequency + puddle_seed;
		// The texture's own cavities (its AO) hold water first.
		float low = warped(p, 2.0) + 0.06 * (1.0 - orm.r);
		float lim = 0.66 - 0.22 * puddles;
		float shore = max(0.002, fwidth(low));
		float pool = smoothstep(lim - 0.5 * shore, lim + 0.5 * shore, low) * up;
		float depth = smoothstep(lim, lim + 0.08, low);
		float rim = smoothstep(lim - 0.03, lim, low) * (1.0 - pool) * up;
		albedo *= 1.0 - 0.25 * rim;
		rough = mix(rough, rough * 0.6, rim);
		albedo = mix(albedo, mix(albedo * 0.5, water_murk, 0.3 + 0.5 * depth), pool);
		rough = mix(rough, 0.03, pool);
		nmap = mix(nmap, vec3(0.5, 0.5, 1.0), pool);         // the water's surface is flat
		if (rain_ripples > 0.0 && pool > 0.0) {
			vec2 q = world_pos.xz * ripple_density;
			float t = TIME * ripple_rate;
			vec2 g = ripple(q, t) + ripple(q * 1.37 + vec2(5.3, 2.9), t * 1.13 + 0.5);
			nmap.xy += vec2(g.x, -g.y) * 0.35 * rain_ripples * pool;
		}
	}

	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = 1.0;
}
