shader_type sky;
// Night sky over the Scene 0 street: full moon, stars, a few thin clouds and
// the orange haze of sodium streetlights on the horizon.
//
// The moon is drawn where the first DirectionalLight3D (the Moonlight) comes
// from, so the moon in the sky and the moonlit shadows always agree.
// Static (no TIME): the sky's radiance never has to be re-rendered each frame.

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

float hash3(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash3(vec3(i, 0.0));
	float b = hash3(vec3(i + vec2(1.0, 0.0), 0.0));
	float c = hash3(vec3(i + vec2(0.0, 1.0), 0.0));
	float d = hash3(vec3(i + vec2(1.0, 1.0), 0.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += amp * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.3);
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

	// Thin clouds on a plane overhead; silver lining near the moon.
	if (h > 0.0) {
		vec2 cuv = dir.xz / (h + 0.12) * 0.55;
		float n = fbm(cuv * 1.4 + vec2(4.0, 1.0)) * 0.7 + fbm(cuv * 4.3) * 0.3;
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n) * cloud_opacity * smoothstep(0.0, 0.25, h);
		vec3 lit = cloud_color + moon_color * 0.5 * exp(-moon_angle * 4.0);
		col = mix(col, lit, c);
	}
	COLOR = col;
}
