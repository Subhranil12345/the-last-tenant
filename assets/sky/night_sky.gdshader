shader_type sky;
// Night sky over the Scene 0 street: full moon, stars, clouds and the orange
// haze of sodium streetlights on the horizon.
//
// The moon is drawn where the first DirectionalLight3D (the Moonlight) comes
// from, so the moon in the sky and the moonlit shadows always agree.
// Static (no TIME): the sky's radiance never has to be re-rendered each frame.
//
// Lightning (owner, 5 Dec 2026: "cloudy and ... drizzles ... with lightnings
// and thunder here and there in the sky"): levels/part1/lightning_storm.gd sets
// lightning_flash (0..1, only during a strike, so the radiance is redrawn only
// then) and lightning_dir: the clouds light up from inside, brightest on the
// strike's side, and a bolt forks down from the cloud base to the horizon.
// cloud_glow: the city's sodium light on the underside of low cloud, near the
// horizon (an overcast night over a town is never black).

uniform vec3 zenith_color : source_color = vec3(0.006, 0.009, 0.022);
uniform vec3 horizon_color : source_color = vec3(0.065, 0.042, 0.032);
uniform vec3 ground_color : source_color = vec3(0.01, 0.008, 0.007);

uniform float moon_size_degrees = 2.0;   // ~4x the real moon, reads as a full moon on screen
uniform vec3 moon_color : source_color = vec3(1.0, 0.97, 0.9);
uniform float moon_energy = 3.0;
uniform float halo_energy = 0.3;

uniform float star_density = 0.05;       // fraction of grid cells holding a star
uniform float star_brightness = 1.6;

uniform float cloud_cover = 0.46;        // 0 = clear, 1 = overcast; ~0.45 = slight hints
uniform float cloud_opacity = 0.8;
uniform vec3 cloud_color : source_color = vec3(0.05, 0.055, 0.072);
uniform vec3 cloud_glow : source_color = vec3(0.0, 0.0, 0.0);
// Cloud shape: noise scale (lower = bigger masses), edge softness, how much
// darker a thick core is than a thin edge, and the moon's silver lining.
uniform float cloud_scale = 0.55;
uniform float cloud_softness = 0.28;
uniform float cloud_core_dark = 1.0;
uniform float cloud_moon_lining = 0.5;
// Where the thick cores start past the soft edge, and over how much of the
// noise they darken: an overcast deck (cover near 1) has no edges, so its
// cores are pushed into the middle of the noise to keep the underside patchy.
uniform float cloud_core_offset = 0.0;
uniform float cloud_core_width = 0.25;
// The moon's diffuse spot through thin cloud (0: none, as with gaps it shows).
uniform float cloud_moon_glow = 0.0;
// Haze low over the horizon, the colour of the fog (see the cloud block).
uniform vec3 haze_color : source_color = vec3(0.0);
uniform float haze_strength = 0.0;
uniform float haze_height = 0.3;

uniform float lightning_flash = 0.0;
uniform vec3 lightning_dir = vec3(0.0, 1.0, 0.0);
uniform float lightning_seed = 0.0;
uniform vec3 lightning_color : source_color = vec3(0.8, 0.86, 1.0);
uniform float bolt_energy = 9.0;

float hash3(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

// Integer hash of a lattice point (as in weathered_plaster.gdshader). A float
// hash rounds differently when the compiler folds `i + 1` into it, so
// neighbouring cells disagree about their shared corner and the clouds showed
// hard square blocks.
float hash_lattice(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + ivec2(1 << 20));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = h * 747796405u + 2891336453u;
	h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
	h = (h >> 22u) ^ h;
	return float(h) * (1.0 / 4294967295.0);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash_lattice(i);
	float b = hash_lattice(i + vec2(1.0, 0.0));
	float c = hash_lattice(i + vec2(0.0, 1.0));
	float d = hash_lattice(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Octaves are rotated, so no axis-aligned structure shows.
float fbm(vec2 p) {
	const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += amp * noise2(p);
		p = R * p * 2.03 + vec2(17.1, 9.3);
		amp *= 0.5;
	}
	return v;
}

float stars(vec3 dir) {
	vec3 p = dir * 220.0;
	vec3 cell = floor(p);
	float h = hash3(cell);
	if (h > star_density) {
		return 0.0;
	}
	vec3 centre = vec3(hash3(cell + 1.7), hash3(cell + 3.1), hash3(cell + 5.9)) * 0.6 + 0.2;
	float d = length(fract(p) - centre);
	float size = 0.06 + 0.1 * hash3(cell + 7.3);
	return smoothstep(size, 0.0, d) * (0.35 + 0.65 * hash3(cell + 11.1));
}

// A bolt from the cloud base (at lightning_dir's height) down to the horizon,
// on lightning_dir's side: a jagged line (noise in four octaves) with a glow.
float bolt(vec3 dir) {
	vec2 ld = normalize(lightning_dir.xz + vec2(1e-4, 0.0));
	float az = atan(dot(dir.xz, vec2(-ld.y, ld.x)), dot(dir.xz, ld));
	float el = asin(clamp(dir.y, -1.0, 1.0));
	float top = asin(clamp(lightning_dir.y, 0.05, 1.0));
	if (el < 0.0 || el > top || abs(az) > 0.4) {
		return 0.0;
	}
	float v = el / top;                     // 0 at the horizon .. 1 at the cloud base
	float x = 0.0;
	float amp = 0.06 * top;
	float f = 3.0;
	for (int i = 0; i < 4; i++) {
		x += amp * (noise2(vec2(v * f, lightning_seed + float(i) * 7.3)) - 0.5) * 2.0;
		amp *= 0.5;
		f *= 2.3;
	}
	float d = abs(az - x);
	float core = smoothstep(0.0012 + 0.0008 * v, 0.0, d);
	float glow = exp(-d / 0.012) * 0.2;
	return (core + glow) * smoothstep(0.0, 0.12, v);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 col = mix(horizon_color, zenith_color, smoothstep(0.0, 0.5, h));
	col = mix(col, ground_color, smoothstep(0.0, -0.08, h));

	// Moon (and how close we are to it, for the halo / cloud lining).
	float moon_angle = 3.14159;
	float disc = 0.0;
	vec3 moon_surface = vec3(0.0);
	if (LIGHT0_ENABLED) {
		vec3 m = normalize(LIGHT0_DIRECTION);
		moon_angle = acos(clamp(dot(dir, m), -1.0, 1.0));
		float r = radians(moon_size_degrees) * 0.5;
		disc = smoothstep(r, r * 0.9, moon_angle);
		if (disc > 0.0) {
			vec3 t1 = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
			vec3 t2 = cross(t1, m);
			vec2 uv = vec2(dot(dir, t1), dot(dir, t2)) / r;
			float maria = smoothstep(0.45, 0.75, fbm(uv * 2.2 + 3.0));
			float limb = 1.0 - 0.3 * dot(uv, uv);
			moon_surface = moon_color * moon_energy * limb * (1.0 - 0.32 * maria);
		}
	}
	float halo = halo_energy * (exp(-moon_angle * 22.0) + 0.06 * exp(-moon_angle * 5.0));

	if (!AT_CUBEMAP_PASS) {
		float star_fade = smoothstep(0.06, 0.4, h) * (1.0 - smoothstep(0.0, 0.08, halo));
		col += vec3(0.85, 0.9, 1.0) * stars(dir) * star_brightness * star_fade;
	}
	col += moon_color * halo * smoothstep(-0.05, 0.1, h);
	col = mix(col, moon_surface, disc);

	// Clouds on a plane overhead (owner, 5 Dec 2026: "its raining but i do not
	// see any clouds in the sky"): big masses with ragged edges (domain-warped
	// noise). The thin parts catch the moon (a silver lining near it) and, low
	// down, the city's glow; the thick cores are darker, so each mass has a
	// shape. cloud_cover ~0.5 leaves dark sky in the gaps; near 1 (Part 1, owner
	// 5 Dec 2026: "the sky should be completely cloudy") it is an overcast deck,
	// no gaps, its underside patchy light and dark, the moon only a glow in it.
	float c = 0.0;
	float core = 0.0;
	if (h > 0.0) {
		vec2 cuv = dir.xz / (h + 0.12) * cloud_scale;
		vec2 warp = vec2(fbm(cuv * 0.9 + vec2(11.0, 3.0)), fbm(cuv * 0.9 + vec2(2.0, 19.0))) - 0.5;
		float n = fbm(cuv * 1.4 + warp * 1.2 + vec2(4.0, 1.0)) * 0.72 + fbm(cuv * 4.3 + warp) * 0.28;
		float lim = 1.0 - cloud_cover;
		c = smoothstep(lim, lim + cloud_softness, n) * cloud_opacity * smoothstep(0.0, 0.2, h);
		float core_from = lim + cloud_softness + cloud_core_offset;
		core = smoothstep(core_from, core_from + cloud_core_width, n);   // 0 edge .. 1 thick
		vec3 lit = cloud_color * mix(1.0, cloud_core_dark, core);
		lit += moon_color * cloud_moon_lining * exp(-moon_angle * 3.0) * (1.0 - 0.7 * core);
		lit += moon_color * cloud_moon_glow * exp(-moon_angle * 9.0) * (1.0 - 0.6 * core);
		lit += cloud_glow * (1.0 - smoothstep(0.0, 0.45, h));
		col = mix(col, lit, c);
	}
	// The level's Environment fogs the sky only lightly, so the clouds show;
	// this haze, the colour of the fog, keeps the far rooflines melting into
	// the night low down instead of standing against a dark slab.
	col = mix(col, haze_color, haze_strength * (1.0 - smoothstep(0.0, haze_height, h)));
	if (lightning_flash > 0.0) {
		float toward = acos(clamp(dot(dir, normalize(lightning_dir)), -1.0, 1.0));
		float inside = 0.25 + 1.6 * exp(-toward * 2.2);          // the clouds light from inside
		// The clouds light up, the gaps between them much less; the thick cores
		// a little less than the thin parts, so the deck's shapes show in a flash.
		col += lightning_color * lightning_flash * inside * smoothstep(-0.05, 0.2, h) * 1.4 * (0.2 + 0.8 * c)
			* (1.0 - 0.4 * core);
		col += lightning_color * bolt(dir) * bolt_energy * min(lightning_flash * 1.5, 1.0);
	}
	COLOR = col;
}
