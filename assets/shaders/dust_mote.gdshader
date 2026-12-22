shader_type spatial;
// A speck of dust in a beam of light (owner, 22 Dec 2026: "the particles too are
// pixelated at some points we need to smoothen this things out"). They were
// plain squares 4 mm across: near the lens their corners showed, and past about
// 3 m each was one square pixel that jumped as he moved.
//   - soft and round, or a little drawn out like lint, each its own shape,
//     tumbling slowly and catching the light as it turns
//   - never drawn smaller than `least_pixels`: further off it keeps that size
//     and grows fainter instead, so it glides and does not flicker
//   - out of focus and faint right in front of the lens
//   - lit only by the lamps there are, most when they shine toward him through
//     it; no light of its own
// props/fx/airborne_dust.gd (motes in the air) and dust_puff.gd (shaken loose)
// draw it on small quads; COLOR (a puff's fade) multiplies it.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform vec4 dust : source_color = vec4(0.85, 0.82, 0.74, 0.7);
// The quad's side before the particle's own scale (metres).
uniform float quad_size = 0.008;
uniform float least_pixels = 4.0;
// Nearer the lens than `near_fade` it is not drawn, and it is whole from `near_full` (m).
uniform float near_fade = 0.12;
uniform float near_full = 0.7;

varying float v_strength;
varying float v_soft;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID % 4096);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float away = max(-centre.z, 0.01);
	// (abs: the projection is upside down under Vulkan.)
	float pixels = quad_size * size * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / away;
	float grow = max(1.0, least_pixels / max(pixels, 0.001));
	// Lint: up to twice as long as it is wide, turning over slowly.
	float lint = 1.0 + step(0.7, hash(id + 3.1)) * hash(id + 5.7);
	float turn = TAU * hash(id + 1.3) + TIME * (hash(id + 9.1) - 0.5) * 0.9;
	vec2 across = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (VERTEX.xy * vec2(lint, 1.0 / lint));
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(centre + vec3(across * size * grow, 0.0), 1.0)).xyz;
	NORMAL = normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	float glint = 0.65 + 0.35 * sin(TIME * (0.6 + hash(id + 2.9)) + TAU * hash(id + 4.3));
	v_strength = 1.7 * glint * mix(0.5, 1.0, hash(id + 6.1)) / grow * smoothstep(near_fade, near_full, away);
	v_soft = mix(1.0, 2.0, smoothstep(0.3, 1.4, away));      // near the lens a wide soft disc, further off a tight dot
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float body = pow(max(1.0 - r * r, 0.0), v_soft);
	ALBEDO = dust.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = clamp(body * v_strength * dust.a * COLOR.a, 0.0, 1.0);
}

void light() {
	// Dust throws light on, mostly the way it was going.
	float toward_him = max(dot(-LIGHT, VIEW), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.8 + 1.4 * toward_him * toward_him) / PI;
}
