// Night breeze for the street trees (owner, 3 Dec 2026: "there should be some
// shaders applied to the leaves too which indicate wind"). Included by
// tree_foliage.gdshader (leaf cards) and tree_bark.gdshader (trunk and
// branches) so the whole tree bends as one: the leaves stay on their twigs.
//
// Shaders that include this use render_mode world_vertex_coords: VERTEX is in
// world space and NODE_POSITION_WORLD is the tree's foot.
//
//   bend     the crown leans downwind and rocks back, more the higher up
//            (height above bend_start, squared). Gusts come and go on slow,
//            irregular cycles, and each tree has its own phase.
//   branches smaller, quicker sways that differ along the crown, so limbs
//            don't move in lockstep.
//   (leaves  flutter: in tree_foliage.gdshader only.)
//
// Nothing below bend_start moves: the trunk the player can touch stays exactly
// where its collision is (the collision rule: within 1 cm of what is drawn).

uniform float wind_strength : hint_range(0.0, 2.0) = 1.0;
// Toward which the wind blows, world X and Z.
uniform vec2 wind_direction = vec2(0.8, 0.6);
// Metres above the tree's foot where bending starts, and over which it grows to full.
uniform float bend_start = 2.4;
uniform float bend_height = 4.8;
// How far the top of the crown moves in a strong gust, metres.
uniform float sway_amplitude = 0.22;
uniform float branch_amplitude = 0.05;

// 0.35 (lull) .. 1.0 (gust): two slow sines multiplied, so gusts are irregular.
float tree_gust(float time, float phase) {
	float g = sin(time * 0.23 + phase) * sin(time * 0.071 + phase * 2.3 + 1.0);
	return 0.35 + 0.65 * smoothstep(-0.35, 0.65, g);
}

float tree_phase(vec3 foot) {
	return dot(foot.xz, vec2(0.173, 0.291));
}

// Where a world-space vertex of a tree standing at `foot` is at `time`.
vec3 tree_wind_bend(vec3 v, vec3 foot, float time) {
	float h = max(v.y - foot.y - bend_start, 0.0) / bend_height;
	float phase = tree_phase(foot);
	float gust = tree_gust(time, phase) * wind_strength;
	vec3 dir = normalize(vec3(wind_direction.x, 0.0, wind_direction.y) + vec3(1e-4, 0.0, 0.0));
	vec3 across = vec3(-dir.z, 0.0, dir.x);
	// The crown: leans with the gust and rocks about the lean.
	float rock = 0.55 + 0.3 * sin(time * 0.93 + phase) + 0.15 * sin(time * 1.71 + phase * 1.7);
	vec3 offset = (dir * rock + across * 0.25 * sin(time * 0.61 + phase * 0.7)) * (h * h * sway_amplitude * gust);
	// Branches: a little sway of their own, out of step across the crown.
	float local = dot(v - foot, vec3(0.41, 0.23, 0.37));
	offset += (dir * sin(time * 1.9 + local + phase) + across * 0.6 * sin(time * 2.3 + local * 1.3))
		* (min(h, 1.2) * branch_amplitude * gust);
	// Bending keeps the limb's length: the tip dips a little as it swings.
	offset.y -= dot(offset.xz, offset.xz) / max(2.0 * (v.y - foot.y), 1.0);
	return v + offset;
}
