shader_type spatial;
// A shop mannequin's plastic (props/mannequin/mannequin.gd; owner, 21 Dec
// 2026: mannequins in the flooded generator room, "the black ghost can come
// out of one of the mannequin. It should take up the shape of that"). Pale,
// yellowed with age, dull with grime, a tide line where the flood has stood
// against its legs and the stain of it below; and, as it wakes, black
// spreading down it from the head (`blacken` 0..1), its edge crawling, wet.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 plastic : source_color = vec3(0.74, 0.7, 0.64);
uniform vec3 grime : source_color = vec3(0.42, 0.39, 0.33);
uniform vec3 stain : source_color = vec3(0.3, 0.27, 0.2);
// World heights: its feet, the top of its head, the water it stands in
// (-1000: none).
uniform float feet_y = 0.0;
uniform float head_y = 1.85;
uniform float water_y = -1000.0;
// How far the black has come down it (0: none, 1: all of it).
uniform float blacken : hint_range(0.0, 1.0) = 0.0;
uniform vec3 black : source_color = vec3(0.012, 0.012, 0.015);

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = world_pos.xz * 6.0 + vec2(world_pos.y * 3.0, world_pos.y * -2.0);
	float dirt = vnoise(q) * 0.6 + vnoise(q * 3.1) * 0.4;
	vec3 colour = mix(plastic, grime, smoothstep(0.45, 0.95, dirt) * 0.55);
	float rough = 0.38 + dirt * 0.25;
	// The flood against its legs: a tide line, and the stain under it.
	if (water_y > -999.0) {
		float above = world_pos.y - water_y;
		float tide = 1.0 - smoothstep(0.0, 0.06 + 0.04 * vnoise(world_pos.xz * 20.0), abs(above - 0.08));
		colour = mix(colour, stain, (1.0 - smoothstep(-0.02, 0.1, above)) * 0.75);
		colour = mix(colour, stain * 0.8, tide * 0.6);
		rough = mix(rough, 0.2, 1.0 - smoothstep(-0.02, 0.12, above));
	}
	// The black coming down from its head, its edge crawling.
	float height = head_y - feet_y;
	float edge = head_y + 0.08 - blacken * (height + 0.25);
	float wobble = (vnoise(world_pos.xz * 9.0 + world_pos.y * 4.0 + TIME * 0.6) - 0.5) * 0.12;
	float dark = smoothstep(edge + wobble - 0.03, edge + wobble + 0.03, world_pos.y);
	colour = mix(colour, black, dark);
	ALBEDO = colour;
	ROUGHNESS = mix(rough, 0.08, dark);                    // wet as it turns
	SPECULAR = mix(0.4, 0.75, dark);
}
