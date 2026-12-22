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
uniform bool cast_face = false;
uniform float batch = 0.0;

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

// Millimetres on the mould, not screen coordinates: the paint goes with
// the face as the neck rotates. The hairline fracture forks at the socket.
void paint_cast(inout vec3 colour, inout float rough, vec2 p) {
	float aa = max(0.18, fwidth(p.x) * 0.6 + fwidth(p.y) * 0.35);
	float side = sign(p.x);
	float x = abs(p.x) - 32.0;
	float y = p.y - 48.0 - 0.12 * x;
	float socket = length(vec2(x / 24.0, y / 14.0));
	colour *= 0.25 + 0.75 * smoothstep(0.48, 1.18, socket);
	float lid = abs(y) + 0.024 * x * x;
	float opening = 1.0 - smoothstep(5.6 - aa, 5.6 + aa, lid);
	float liner = 1.0 - smoothstep(6.4 - aa, 6.75 + aa, lid);
	colour = mix(colour, vec3(0.032, 0.023, 0.019), liner);
	float gaze = (batch - 1.5) * 1.35;
	vec2 eye = vec2(x - side * gaze, y - 0.65);
	float iris = length(eye);
	vec3 enamel = mix(vec3(0.017, 0.024, 0.021), vec3(0.17, 0.148, 0.108), smoothstep(5.0 - aa, 5.6 + aa, iris));
	enamel *= 0.11 + 0.89 * smoothstep(2.6 - aa, 2.75 + aa, iris);
	if (batch > 2.5 && side < 0.0) {
		enamel = vec3(0.125, 0.105, 0.076);
	}
	colour = mix(colour, enamel, opening);
	rough = mix(rough, 0.13, opening);
	float brow = abs(y - 16.5 + 0.011 * x * x + x * 0.16);
	float paint = (1.0 - smoothstep(1.0, 1.9 + aa, brow)) * (1.0 - smoothstep(14.0, 22.0, abs(x)));
	// Hand-painted once: most of it has rubbed away.
	colour *= 1.0 - 0.62 * paint * smoothstep(0.22, 0.7, vnoise(p * vec2(0.42, 0.9) + batch * 7.0));
	float nostril = length(vec2((abs(p.x) - 8.0) * 0.68, p.y - 2.0));
	colour *= 0.08 + 0.92 * smoothstep(0.6, 2.2 + aa, nostril);
	colour *= 0.88 + 0.12 * smoothstep(2.0, 6.0, abs(abs(p.x) - 9.0)) + 0.12 * smoothstep(4.0, 25.0, abs(p.y - 22.0));
	float line = p.y + 23.0 + 0.002 * p.x * p.x;
	float mouth = abs(line) + 0.011 * p.x * p.x;
	float wear = vnoise(p * 1.7 + batch);
	colour = mix(colour, vec3(0.123, 0.032, 0.026), (1.0 - smoothstep(4.5, 6.8 + aa, mouth)) * (0.55 + wear * 0.4));
	colour *= 1.0 - 0.82 * (1.0 - smoothstep(0.0, 0.75 + aa, abs(line))) * (1.0 - smoothstep(18.0, 24.0, abs(p.x)));
	float cheek = (batch == 1.0 ? -p.x : p.x);
	float fault = cheek - 46.0 - 0.22 * (48.0 - p.y) + 5.0 * vnoise(vec2(batch, p.y * 0.13)) + wear;
	float branch = fault + 0.52 * (23.0 - p.y);
	float crack = min(abs(fault), abs(branch) + max(p.y - 23.0, 0.0));
	float chip = (1.0 - smoothstep(0.1, 0.46 + aa, crack)) * smoothstep(-18.0, 6.0, p.y)
			* (1.0 - smoothstep(42.0, 48.0, p.y));
	colour *= 1.0 - 0.84 * chip;
	rough += chip * 0.26;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 180.0, (1.0 - UV.y) * 230.0 - 80.0);
	vec2 q = (cast_face ? p * 0.038 : UV * 19.0) + vec2(14.7, 8.9) * batch;
	float dirt = vnoise(q) * 0.6 + vnoise(q * 3.1) * 0.4;
	vec3 colour = mix(plastic, grime, smoothstep(0.45, 0.95, dirt) * 0.55);
	float rough = 0.38 + dirt * 0.25;
	float scuff = smoothstep(0.68, 0.91, vnoise(q * 8.0)) * smoothstep(0.38, 0.67, dirt);
	colour *= 1.0 - scuff * 0.46;
	rough += 0.2 * scuff;
	if (cast_face) {
		paint_cast(colour, rough, p);
	}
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
