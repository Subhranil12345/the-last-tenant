shader_type spatial;
// The Occupant (docs/investigation/06 section 4: "faceless, near-black,
// light-absorbing, an unstable soft edge"). Near black and matte; the light
// that reaches it is mostly swallowed (light() keeps a fraction of it), so a
// torch or a lamp shows its shape by what it hides, not by its skin. Toward
// its outline (where the surface turns away from the eye) it frays: a slow,
// crawling noise in world space hashes the edge away, so its silhouette never
// holds still. Hashed alpha: no sorting, and its shadow frays with it.
render_mode cull_back, specular_disabled;

uniform vec3 colour : source_color = vec3(0.006, 0.006, 0.008);
// What fraction of the light falling on it is reflected.
uniform float reflects : hint_range(0.0, 1.0) = 0.12;
// How far in from the outline it frays (0 none, 1 the whole figure).
uniform float fray : hint_range(0.0, 1.0) = 0.42;
uniform float crawl_scale = 7.0;
uniform float crawl_speed = 0.35;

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
	ROUGHNESS = 1.0;
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float n = noise(world * crawl_scale + vec3(0.0, TIME * crawl_speed, TIME * crawl_speed * 0.6));
	n = 0.6 * n + 0.4 * noise(world * crawl_scale * 2.7 - vec3(TIME * crawl_speed * 1.7));
	// 1 well inside the outline, falling to 0 at it, pushed in and out by the noise.
	float edge = smoothstep(0.0, fray, facing - (n - 0.5) * fray * 0.9);
	ALPHA = edge;
	ALPHA_HASH_SCALE = 1.0;
}

void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * reflects / PI;
}
