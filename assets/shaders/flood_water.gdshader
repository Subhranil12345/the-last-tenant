// Standing flood water (the generator room, owner 6 Dec 2026: "submerged in
// water"; 21 Dec 2026: "the ripples ... is weird. It should match ... The
// water has very low graphics ... make the water kind of dirty"). Silty and
// dark; a matte scum gathered along its walls and round the columns and
// drifting in patches, with dust specks floating on it; slicks of oil that
// show their colours at a slant; a fine roughness; and small ripples the way
// shin-deep water makes them: short trains of 5-6 cm waves running out at a
// third of a metre a second from each leg as it moves, and a ring where each
// foot comes down (props/water/flood_room.gd sets `now`, `ripples`: x, z in
// world metres, the time it began, its strength; 0 = none).
// Underground, so no light from the sky: ambient light is off (it made it a
// pale floor). Lamps and torches still shine on it, and screen-space
// reflections show what is lit around it.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx, ambient_light_disabled;

uniform sampler2D mirror_map : source_color, filter_linear, repeat_disable, hint_default_black;
uniform mat4 mirror_vp;
uniform bool mirror_active = false;
uniform vec3 murk : source_color = vec3(0.15, 0.14, 0.1);      // the water itself: silty, dark
uniform vec3 silt : source_color = vec3(0.2, 0.17, 0.11);      // where the silt is thicker
uniform vec3 scum : source_color = vec3(0.36, 0.33, 0.25);     // the film floating on it
uniform float roughness_base : hint_range(0.0, 1.0) = 0.07;
uniform float now = 0.0;
uniform vec4 ripples[32];
uniform float ripple_speed = 0.34;      // metres a second
uniform float ripple_life = 2.6;        // seconds
uniform float ripple_wavelength = 0.055;
// The water's middle and half size (world x, z): the scum gathers at its walls.
uniform vec2 room_centre = vec2(0.0);
uniform vec2 room_half = vec2(12.0, 6.0);
// Columns standing in it (x, z, radius): the scum gathers round them too.
uniform vec4 posts[8];
uniform int post_count = 0;

varying vec3 world_pos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return sum;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 drift = vec2(now * 0.012, now * 0.004);          // everything floating on it creeps along
	// The film: along the walls, round the columns, and in drifting patches.
	vec2 local = p - room_centre;
	float to_wall = min(room_half.x - abs(local.x), room_half.y - abs(local.y));
	float gathered = 1.0 - smoothstep(0.0, 1.3, to_wall);
	for (int i = 0; i < post_count; i++) {
		float d = length(p - posts[i].xy);
		gathered = max(gathered, 1.0 - smoothstep(posts[i].z, posts[i].z + 0.7, d));
	}
	float patches = smoothstep(0.52, 0.72, fbm(p * 0.55 + drift));
	float film = clamp(max(gathered * 0.9, patches) * (0.55 + 0.45 * fbm(p * 3.1 + drift * 2.0)), 0.0, 1.0);
	// Specks: a few small round flecks, mostly in the film.
	vec2 cell = (p + drift * 2.0) * 45.0;
	vec2 jitter = vec2(hash(floor(cell) + 3.1), hash(floor(cell) + 7.7)) - 0.5;
	float fleck = 1.0 - smoothstep(0.12, 0.22, length(fract(cell) - 0.5 - jitter * 0.5));
	float specks = fleck * step(0.965, hash(floor(cell))) * (0.3 + 0.7 * film);
	// The surface: a slow swell, a fine roughness (less where the film lies).
	vec2 slope = 0.005 * vec2(cos(p.x * 1.7 + now * 0.5 + p.y * 0.4), cos(p.y * 2.1 - now * 0.4 + p.x * 0.3));
	vec2 q = p * 11.0 + drift * 4.0;
	float h0 = fbm(q);
	slope += (1.0 - film * 0.7) * 0.0035 * vec2(fbm(q + vec2(0.35, 0.0)) - h0, fbm(q + vec2(0.0, 0.35)) - h0) / 0.035;
	// The ripples: a short train of small waves, widening as it runs out.
	float k = 6.2831853 / ripple_wavelength;
	for (int i = 0; i < 32; i++) {
		vec4 r = ripples[i];
		float age = now - r.z;
		if (r.w <= 0.0 || age < 0.0 || age > ripple_life) {
			continue;
		}
		vec2 d = p - r.xy;
		float dist = max(length(d), 0.0001);
		float x = dist - age * ripple_speed;
		float spread = 0.012 + 0.03 * age;
		float ring = exp(-x * x / spread) * sin(x * k);
		float fade = 1.0 - age / ripple_life;
		slope += r.w * 0.16 * fade * fade / (1.0 + dist * 3.0) * ring * (d / dist) * (1.0 - film * 0.5);
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Colour: the silt, the film, the specks; oil showing its colours at a slant.
	vec3 colour = mix(murk, silt, fbm(p * 0.35) * 0.55);
	colour = mix(colour, scum, film * 0.85);
	colour = mix(colour, scum * 1.35, specks * 0.7);
	float oil = smoothstep(0.6, 0.8, fbm(p * 0.85 - drift * 0.6 + vec2(7.3, 2.1))) * (1.0 - film);
	float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 thin = 0.5 + 0.5 * cos(6.2831853 * (vec3(0.0, 0.33, 0.67) + fbm(p * 2.2) * 2.0 + slant * 1.6));
	colour += thin * oil * (0.04 + 0.1 * slant);
	// A grazing view picks up objects outside the screen-space reflection.
	if (mirror_active) {
		vec4 clip = mirror_vp*vec4(world_pos,1.);
		vec2 uv = clip.xy/clip.w * vec2(.5,-.5) + .5;
		uv += slope * vec2(.095,.19) * (1.+slant);
		vec2 margin = min(uv,1.-uv);
		float mask = smoothstep(.0,.018,min(margin.x,margin.y)) * (1.-film*.91);
		float fresnel = .088 + .73*slant;
		vec2 jitter_uv = vec2(.00156,.00312)*(.35+film);
		vec3 reflected = texture(mirror_map,uv).rgb*.5
			+ .25*texture(mirror_map,uv+jitter_uv).rgb
			+ .25*texture(mirror_map,uv-jitter_uv).rgb;
		EMISSION = reflected * mask * fresnel;
	}
	ALBEDO = colour;
	ROUGHNESS = mix(roughness_base, 0.65, film);
	METALLIC = 0.0;
	SPECULAR = mix(0.65, 0.3, film);
}
