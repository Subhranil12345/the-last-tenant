shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Short coat for the street dogs (owner, 3 Dec 2026: "the dogs need more
// remodelling"): one shell of fur. dog_coat.tres draws the skin and chains
// SHELLS of these as next_pass materials, each a little further out along the
// normal (shell = 1/SHELLS .. 1). A strand is a cell of the mesh's metre UVs
// that is "on" up to its own random height, so the coat thins toward the tips
// and the silhouette goes soft. Skinning happens before vertex(), so the
// shells follow the animation.
//
// Vertex colour is the coat's colour (tools/blender/build_dog.py).

uniform float shell : hint_range(0.0, 1.0) = 0.5;      // this shell's height, 0 = skin, 1 = tips
uniform float fur_length = 0.016;                        // metres at the tips
uniform float strand_density = 520.0;                    // strands per metre of UV
uniform float root_darkening : hint_range(0.0, 1.0) = 0.22;
uniform float droop = 0.004;                              // tips settle downward (metres)

varying float v_shell;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	VERTEX += NORMAL * fur_length * shell;
	VERTEX.y -= droop * shell * shell;
	v_shell = shell;
}

void fragment() {
	// Two layers of strands on staggered grids, each strand at a random spot in
	// its cell with a random thickness, so no grid shows (the coat would read
	// as knitted).
	float on = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		vec2 uv = UV * strand_density * (layer == 0 ? 1.0 : 1.37) + float(layer) * vec2(0.37, 0.61);
		vec2 cell = floor(uv);
		float height = 0.35 + 0.65 * hash(cell + 17.0 * float(layer));      // this strand's length
		vec2 centre = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.6 + 0.2;  // where in its cell
		float thick = 0.28 + 0.22 * hash(cell + 11.3);
		float radius = thick * (1.0 - v_shell / max(height, 0.01));          // tapers to a point
		on = max(on, step(v_shell, height) * step(length(fract(uv) - centre), radius));
	}
	if (on < 0.5) {
		discard;
	}
	vec3 coat = COLOR.rgb;
	ALBEDO = coat * mix(1.0 - root_darkening, 1.0, v_shell);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	BACKLIGHT = coat * 0.25;
}
