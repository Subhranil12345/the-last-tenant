// Standing flood water (the generator room, owner 6 Dec 2026: "submerged in
// water"): dark and murky, a slow drift on its surface, and rings spreading
// from each step taken in it (props/water/flood_room.gd sets `now` and
// `ripples`: x, z in world metres, the time it began, its strength; 0 = none).
// Underground, so no light from the sky: the environment's ambient light and
// sky reflections are off (they made it a pale floor). Lamps and torches
// still shine on it, and screen-space reflections show what is lit around it.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx, ambient_light_disabled;

uniform vec3 murk : source_color = vec3(0.16, 0.15, 0.12);   // silty floodwater: dark, but a torch or the infrared lamp shows it
uniform float roughness_base : hint_range(0.0, 1.0) = 0.1;
uniform float now = 0.0;
uniform vec4 ripples[12];
uniform float ripple_speed = 0.85;     // metres a second
uniform float ripple_life = 2.8;       // seconds

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 slope = 0.010 * vec2(cos(p.x * 1.7 + now * 0.5 + p.y * 0.4), cos(p.y * 2.1 - now * 0.4 + p.x * 0.3));
	slope += 0.005 * vec2(cos(p.x * 4.3 - now * 0.9), cos(p.y * 3.7 + now * 0.7));
	for (int i = 0; i < 12; i++) {
		vec4 r = ripples[i];
		float age = now - r.z;
		if (r.w <= 0.0 || age < 0.0 || age > ripple_life) {
			continue;
		}
		vec2 d = p - r.xy;
		float dist = max(length(d), 0.0001);
		float x = dist - age * ripple_speed;
		float ring = exp(-x * x * 14.0) * sin(x * 26.0);   // a short train of waves at the front
		float fade = 1.0 - age / ripple_life;
		slope += r.w * 0.4 * fade * fade / (1.0 + dist * 1.0) * ring * (d / dist);
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = murk;
	ROUGHNESS = roughness_base;
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
