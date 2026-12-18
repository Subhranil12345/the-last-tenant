shader_type spatial;
// The Occupant (docs/investigation/06 section 4: "faceless, near-black,
// light-absorbing, an unstable soft edge"). Near black and matte; the light
// that reaches it is mostly swallowed (light() keeps a fraction of it), so a
// torch or a lamp shows its shape by what it hides, not by its skin. Toward
// its outline (where the surface turns away from the eye) it frays: a slow,
// crawling noise in world space hashes the edge away, so its silhouette never
// holds still. Hashed alpha: no sorting, and its shadow frays with it.
//
// Menacing (owner, 18 Dec 2026: "the black ghost should look menacing"): it
// is wet. A slick, oily sheen catches a light in thin hard highlights, so a
// torch finds its shape in glints, not in colour; water runs down it in
// streaks (the sheen is strongest in them, and they crawl downward); its
// surface is not skin but a fine wet ripple, so a highlight breaks up as it
// moves. Its smoke is a second pass (occupant_smoke.gdshader).
render_mode cull_back;

uniform vec3 colour : source_color = vec3(0.006, 0.006, 0.008);
// What fraction of the light falling on it is reflected.
uniform float reflects : hint_range(0.0, 1.0) = 0.12;
// How far in from the outline it frays (0 none, 1 the whole figure).
uniform float fray : hint_range(0.0, 1.0) = 0.42;
uniform float crawl_scale = 7.0;
uniform float crawl_speed = 0.35;
// The wet sheen: how strong, how tight (higher: smaller, harder glints), its tint.
uniform float sheen : hint_range(0.0, 2.0) = 0.65;
uniform float sheen_tightness = 110.0;
uniform vec3 sheen_tint : source_color = vec3(0.62, 0.68, 0.76);
// Water running down it: streak width (higher: thinner) and how fast they crawl down.
uniform float streak_scale = 16.0;
uniform float streak_speed = 0.18;
// The wet ripple of its surface (0: smooth).
uniform float ripple : hint_range(0.0, 1.0) = 0.35;

varying float wet;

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

void fragment() {
	ALBEDO = colour;
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Streaks: noise drawn out long and thin downward, flowing down.
	vec3 s = vec3(world.x * streak_scale, world.y * 1.6 + TIME * streak_speed, world.z * streak_scale);
	wet = clamp(0.2 + 0.8 * smoothstep(0.42, 0.78, noise(s) * 0.7 + noise(s * 2.1 + 3.0) * 0.3), 0.0, 1.0);
	ROUGHNESS = mix(0.55, 0.12, wet);
	// The ripple, as a bump: derivatives of a height in world space bend the normal.
	float h = noise(world * 42.0 + vec3(0.0, TIME * 0.05, 0.0)) * 0.6 + noise(world * 110.0) * 0.4;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * n - grad * ripple * 0.012);
	float facing = clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0);
	float c = noise(world * crawl_scale + vec3(0.0, TIME * crawl_speed, TIME * crawl_speed * 0.6));
	c = 0.6 * c + 0.4 * noise(world * crawl_scale * 2.7 - vec3(TIME * crawl_speed * 1.7));
	// 1 well inside the outline, falling to 0 at it, pushed in and out by the noise.
	float edge = smoothstep(0.0, fray, facing - (c - 0.5) * fray * 0.9);
	ALPHA = edge;
	ALPHA_HASH_SCALE = 1.0;
}

void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * reflects / PI;
	// The slick: a hard glint where the light comes off it toward the eye,
	// stronger at a glancing angle (wet surfaces mirror more edge-on).
	vec3 half_vector = normalize(LIGHT + VIEW);
	float n_dot_h = max(dot(NORMAL, half_vector), 0.0);
	float n_dot_l = max(dot(NORMAL, LIGHT), 0.0);
	float fresnel = 0.25 + 0.75 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	SPECULAR_LIGHT += ATTENUATION * LIGHT_COLOR * sheen_tint * sheen * wet * fresnel
			* pow(n_dot_h, sheen_tightness) * n_dot_l * (sheen_tightness + 8.0) / (8.0 * PI);
}
