shader_type spatial;
render_mode world_vertex_coords, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Leaf cards of the street trees (tools/blender/build_tree.py): crossed cards
// carrying renders of the real jacaranda leaves, cut out by their alpha.
//
// The canopy shades as one volume: every card vertex has a normal pointing out
// of the crown (set in Blender), and both faces of a card use that same normal.
// (A double-sided material otherwise turns the normal round on a card's back
// face, so half the cards shade as if facing into the tree: the patchwork,
// "camouflage" look the trees had before, 3 Dec 2026.)
//
// Vertex colour, per card (written by build_tree.py):
//   r  a random number: the card's flutter phase and its slight tint
//   g  how much it flutters (1 at the crown's edge, less deep inside)
//   b  how open it is: 1 at the crown's skin, lower deep inside (darker there)

#include "res://assets/shaders/tree_wind.gdshaderinc"

uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0, 1.04, 0.95, 1.0);
// Cards a little greener or a little more yellow, at random.
uniform float tint_variation : hint_range(0.0, 0.5) = 0.18;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.42;
// How dark the deepest leaves get (0 = no darkening).
uniform float depth_shading : hint_range(0.0, 1.0) = 0.6;
// Light coming through thin leaves when they are lit from behind (a lamp above
// the crown shows through to the player standing under it).
uniform float translucency : hint_range(0.0, 1.0) = 0.55;
// Light reaching round to leaves turned a little away from it: a crown is
// many small leaves at every angle, not one hard surface.
uniform float wrap : hint_range(0.0, 1.0) = 0.55;
uniform float flutter_amplitude = 0.03;
uniform float flutter_speed = 5.5;

varying float v_random;
varying float v_open;

void vertex() {
	vec3 foot = NODE_POSITION_WORLD;
	vec3 v = tree_wind_bend(VERTEX, foot, TIME);
	// Flutter: each corner of each card on its own quick cycle, so cards twist.
	float gust = tree_gust(TIME, tree_phase(foot)) * wind_strength;
	float wobble = sin(TIME * flutter_speed + COLOR.r * 6.2832 + dot(VERTEX, vec3(3.1, 2.7, 3.7)));
	v += NORMAL * (wobble * flutter_amplitude * COLOR.g * gust);
	VERTEX = v;
	v_random = COLOR.r;
	v_open = COLOR.b;
}

void fragment() {
	vec4 leaves = texture(leaf_atlas, UV);
	vec3 colour = leaves.rgb * tint.rgb;
	colour *= mix(vec3(1.0 - tint_variation, 1.0, 1.0 - tint_variation * 0.6),
		vec3(1.0 + tint_variation * 0.5, 1.0, 1.0 - tint_variation), v_random);
	colour *= mix(1.0, v_open, depth_shading);
	ALBEDO = colour;
	ALPHA = leaves.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	// Alpha to coverage (the project uses MSAA): soft leaf edges, no crawling.
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf_atlas, 0));
	// Both faces of a card shade with the crown's outward normal.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.82;
	SPECULAR = 0.2;
}

// Foliage lighting: wrapped diffuse, plus what shows through from behind
// (ATTENUATION carries the shadow, so leaves under other leaves stay dark).
// No specular: matt leaves, at night.
void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = max((facing + wrap) / (1.0 + wrap), 0.0);
	float through = max(-facing, 0.0) * translucency;
	DIFFUSE_LIGHT += (lit + through) * ATTENUATION * LIGHT_COLOR / PI;
}
