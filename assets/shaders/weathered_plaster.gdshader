shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Monsoon-weathered cement plaster for the building greybox (CSG), the
// compound walls and the facade kit. Textures are CC0 Poly Haven sets
// (assets/textures/CREDITS.md), projected in world space along each face's
// dominant axis (every surface here is axis-aligned), so they flow across
// boxes and kit pieces with no seams. The weathering is procedural and also
// world-space, so it lines up across pieces too.
//
// Built to avoid the "procedural" look (repeats, regular rows, hard edges):
//   - no visible tiling: textures are sampled stochastically (hex tiling: each
//     cell of a jittered triangle grid reads the texture at a random offset and
//     the cells blend), except tile/brick/slab patterns, whose grid must stay
//   - large-scale variation: a ~20 m "dirt" field makes some stretches of wall
//     much cleaner than others, and the paint fades unevenly and bleaches higher up
//   - everything organic is domain-warped noise with soft, uneven edges
//
//   outside faces  rain runoff below the slab edges and the top of the wall,
//                  only where water spills (long dirty stretches, clean gaps):
//                  broad faint washes plus meandering, broken runs of varying
//                  length; rising damp with a ragged top, a dirty green algae
//                  film in it and moss thickest at the foot; flaked paint in
//                  clusters; grime
//   inside faces   oil-paint dado, rising damp tide marks (worst in the
//                  basement; upper_damp sets how much the floors above get),
//                  seepage stains under the ceiling with soft concentric tide
//                  rings, little peel; on a floor with leaking pipes, dirty
//                  water runs down from the ceiling (interior_streaks), black
//                  mould spreads from the skirting and the ceiling line with a
//                  white salt bloom at the foot (mould) and water stands on
//                  the tiles (puddles)
//   up faces       the material's floor/top set (tiles, concrete) or plaster,
//                  with moss and algae where it is outside
//   down faces     ceiling plaster with seepage stains
//
// Paint wear is small flakes: mostly the grey plaster under the paint, the
// damaged texture (brick, cracks) only in part of each flake (under_mix), with
// little relief (under_relief). Options: a stone plinth along the foot of
// outside walls (plinth_height), and the top set on vertical faces too
// (top_on_vertical: stone stair risers).
//
// "Outside" = all_exterior (facade kit, compound walls), or a face on the
// building's envelope (envelope_min/max, world space) that faces out of it.

group_uniforms paint;
uniform vec4 paint_color : source_color = vec4(0.9, 0.84, 0.68, 1.0);
uniform vec4 interior_color : source_color = vec4(0.86, 0.88, 0.8, 1.0);
uniform sampler2D plaster_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float plaster_size_m = 2.0;
// Hex-tile the plaster (off for patterns with a grid: brick courses).
uniform bool plaster_stochastic = true;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

group_uniforms exposed;
// What shows where the paint and plaster have come away (brick and cement).
uniform sampler2D under_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D under_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float under_size_m = 2.0;
// Share of each patch that shows the damaged texture (brick, cracks); the rest
// is the plain unpainted plaster, so patches read as flaked paint, not holes.
uniform float under_mix : hint_range(0.0, 1.0) = 0.3;
// How much relief (normal map) the exposed patches get.
uniform float under_relief : hint_range(0.0, 1.0) = 0.3;
uniform float peel_amount : hint_range(0.0, 1.0) = 0.12;
uniform float neglect : hint_range(0.0, 1.0) = 0.0;
uniform float interior_peel : hint_range(0.0, 1.0) = 0.05;

group_uniforms moss;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float moss_size_m = 2.0;
uniform float moss_strength : hint_range(0.0, 1.0) = 0.85;
uniform float damp_height = 1.1;

group_uniforms top;
uniform bool use_top_texture = false;
uniform vec4 top_color : source_color = vec4(1.0);
uniform sampler2D top_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D top_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D top_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float top_size_m = 2.0;
// Hex-tile the top set (concrete: yes; floor tiles and stone slabs: no).
uniform bool top_stochastic = false;
// Use the top set on vertical faces too (stone stair risers and landing edges).
uniform bool top_on_vertical = false;

group_uniforms plinth;
// Stone cladding along the foot of outside walls, up to plinth_height (0 = none).
uniform float plinth_height = 0.0;
uniform vec4 plinth_color : source_color = vec4(1.0);
uniform sampler2D plinth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plinth_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plinth_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float plinth_size_m = 2.0;

group_uniforms weathering;
uniform bool all_exterior = false;
uniform vec3 envelope_min = vec3(-1e6);
uniform vec3 envelope_max = vec3(1e6);
uniform float ground_y = 0.0;
uniform float storey_height = 3.0;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.9;
uniform float streak_density = 2.2;
uniform float streak_length = 2.6;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.35;

group_uniforms interior;
uniform bool dado_enabled = true;
uniform vec4 dado_color : source_color = vec4(0.22, 0.36, 0.33, 1.0);
uniform float dado_height = 1.05;
uniform float interior_damp : hint_range(0.0, 1.0) = 0.6;
uniform float seepage : hint_range(0.0, 1.0) = 0.6;
// Share of the rising damp that the floors above the ground floor get.
uniform float upper_damp : hint_range(0.0, 1.0) = 0.35;
// Dirty water running down inside walls from the ceiling (0 = none).
uniform float interior_streaks : hint_range(0.0, 1.0) = 0.0;
// Black mould where inside walls stay wet (the foot and the ceiling line)
// and the white salts the damp leaves at the foot (0 = none).
uniform float mould : hint_range(0.0, 1.0) = 0.0;
// Standing water on inside floors that use the top set (0 = none).
uniform float puddles : hint_range(0.0, 1.0) = 0.0;
// Grime on inside faces. Below 0 = the same as grime_strength. A zone sets
// this, not grime_strength, so the outside of its walls stays as it was.
uniform float interior_grime : hint_range(-1.0, 1.0) = -1.0;
// Positive only on the generator room's cast concrete.
uniform float flood_depth = 0.0;
uniform bool warning_band = false;

// hash() of the lattice points, baked (tools/textures/make_hash_lattice.py;
// project.godot [shader_globals]).
global uniform sampler2D hash_lattice : filter_nearest, repeat_enable;
const float LATTICE = 1024.0;

varying vec3 world_pos;
varying vec3 world_nrm;

const vec3 LUMA = vec3(0.3, 0.59, 0.11);


// Integer hash of a lattice point. (A float hash rounds differently when the
// compiler folds `i + 1` into it, so neighbouring cells disagree about their
// shared corner and the noise shows hard square edges at large coordinates.)
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + ivec2(1 << 20));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = h * 747796405u + 2891336453u;
	h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
	h = (h >> 22u) ^ h;
	return float(h) * (1.0 / 4294967295.0);
}


// Value noise: the cell's four corners in one fetch. (Hashed here, four times a
// lookup and fifty lookups a pixel, it was over half of an indoor frame.)
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec4 c = textureGather(hash_lattice, (i + 1.0) / LATTICE);   // (0,1) (1,1) (1,0) (0,0)
	return mix(mix(c.w, c.z, u.x), mix(c.x, c.y, u.x), u.y);
}


// Roughly 0..1, mean 0.5. Octaves are rotated so no axis-aligned structure shows.
float fbm(vec2 p) {
	const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		p = R * p * 2.03 + vec2(17.1, 9.7);
		amp *= 0.5;
	}
	return sum / 0.9375;
}


// fbm for a mark that only shows where it rises over `least`: it stops as soon
// as the octaves left could not lift it there, and returns something lower.
// The same picture as fbm, since what it leaves out would have drawn nothing.
float fbm_over(vec2 p, float least) {
	const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	float needed = least * 0.9375;
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		if (sum + amp - 0.0625 < needed) {
			return min(sum / 0.9375, least);
		}
		p = R * p * 2.03 + vec2(17.1, 9.7);
		amp *= 0.5;
	}
	return sum / 0.9375;
}


vec2 bend(vec2 p, float warp) {
	return p + (vec2(vnoise(p * 0.7 + 3.3), vnoise(p * 0.7 + vec2(41.7, 8.1))) - 0.5) * warp;
}


// fbm with its domain bent by another noise: organic, flowing shapes instead
// of round blobs.
float warped(vec2 p, float warp) {
	return fbm(bend(p, warp));
}


float warped_over(vec2 p, float warp, float least) {
	return fbm_over(bend(p, warp), least);
}


vec3 decode_normal(vec4 t) {
	vec2 xy = (t.rg * 2.0 - 1.0) * normal_strength;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}


// --- Stochastic (hex) tiling -------------------------------------------------
// A triangle grid over the texture coordinates; each grid vertex reads the
// texture at its own random offset, and a pixel blends its triangle's three
// vertices. Offsets only (no rotation), so normal maps stay valid. Sampled
// with the coordinates' own derivatives so the offsets never break the mips.

struct Hex {
	vec2 st;
	vec2 o1;
	vec2 o2;
	vec2 o3;
	vec3 w;
	vec2 dx;
	vec2 dy;
};


Hex hex_tiles(vec2 st, float salt) {
	Hex h;
	h.st = st;
	h.dx = dFdx(st);
	h.dy = dFdy(st);
	// About 0.6 of a texture tile per cell; the grid itself is warped a little
	// so the cell pattern is not a regular lattice either.
	vec2 g = st * 2.0 + 0.35 * (vec2(vnoise(st * 1.3 + salt), vnoise(st * 1.3 + salt + 17.0)) - 0.5);
	vec2 sk = vec2(g.x, -0.57735027 * g.x + 1.15470054 * g.y);
	vec2 base = floor(sk);
	vec2 f = sk - base;
	float z = 1.0 - f.x - f.y;
	vec2 v1;
	vec2 v2;
	vec2 v3;
	if (z > 0.0) {
		h.w = vec3(z, f.y, f.x);
		v1 = base;
		v2 = base + vec2(0.0, 1.0);
		v3 = base + vec2(1.0, 0.0);
	} else {
		h.w = vec3(-z, 1.0 - f.y, 1.0 - f.x);
		v1 = base + vec2(1.0, 1.0);
		v2 = base + vec2(1.0, 0.0);
		v3 = base + vec2(0.0, 1.0);
	}
	h.w = h.w * h.w * h.w;
	// A cell with next to no say here (under 1.5 %) is not read at all: over
	// half the pixels need two readings of each map, not three.
	h.w = max(h.w / (h.w.x + h.w.y + h.w.z) - 0.015, vec3(0.0));
	h.w /= h.w.x + h.w.y + h.w.z;
	h.o1 = vec2(hash(v1 + vec2(salt, 0.0)), hash(v1 + vec2(salt + 71.0, 13.0)));
	h.o2 = vec2(hash(v2 + vec2(salt, 0.0)), hash(v2 + vec2(salt + 71.0, 13.0)));
	h.o3 = vec2(hash(v3 + vec2(salt, 0.0)), hash(v3 + vec2(salt + 71.0, 13.0)));
	return h;
}


vec4 hex_sample(sampler2D tex, Hex h) {
	vec4 c = vec4(0.0);
	if (h.w.x > 0.0) {
		c += textureGrad(tex, h.st + h.o1, h.dx, h.dy) * h.w.x;
	}
	if (h.w.y > 0.0) {
		c += textureGrad(tex, h.st + h.o2, h.dx, h.dy) * h.w.y;
	}
	if (h.w.z > 0.0) {
		c += textureGrad(tex, h.st + h.o3, h.dx, h.dy) * h.w.z;
	}
	return c;
}


// Colour version: blending three samples flattens the texture where cells
// meet, so the contrast around the texture's mean is restored.
vec3 hex_albedo(sampler2D tex, Hex h) {
	vec3 mean = textureLod(tex, vec2(0.5), 12.0).rgb;
	vec3 c = hex_sample(tex, h).rgb;
	float gain = min(inversesqrt(dot(h.w, h.w)), 1.4);
	return max(mean + (c - mean) * gain, vec3(0.0));
}


bool is_outside(vec3 p, vec3 n) {
	if (all_exterior) {
		return true;
	}
	// Below ground there is no outside: a basement may reach past the
	// footprint of the storeys above it (Maya's hall runs under the back
	// yard), and what is buried is never seen.
	if (p.y < ground_y - 0.1) {
		return false;
	}
	const float EPS = 0.03;
	if (any(greaterThan(p.xz, envelope_max.xz + EPS)) || any(lessThan(p.xz, envelope_min.xz - EPS))) {
		return true;
	}
	return (p.x >= envelope_max.x - EPS && n.x > 0.5) || (p.x <= envelope_min.x + EPS && n.x < -0.5)
			|| (p.z >= envelope_max.z - EPS && n.z > 0.5) || (p.z <= envelope_min.z + EPS && n.z < -0.5)
			|| (p.y >= envelope_max.y - EPS && n.y > 0.5);
}


// Rain runoff below a horizontal edge at height `line_y` (a slab edge, the
// top of the wall). Water only spills along some stretches of the edge
// (`spill` sets how much of it), so the marks come in uneven groups with clean
// wall between, not a comb under every line. Each group is a broad faint wash
// with darker runs in it; the runs meander more the further they fall, break
// up along their length and stop at different heights. They ramp in over a
// few centimetres under the edge instead of starting on a ruled line.
float runoff(float u, float y, float line_y, float seed, float spill, float dirt) {
	float d = line_y - y;
	if (d < 0.0) {
		return 0.0;
	}
	float spills = 0.62 - spill * 0.3;
	float group = smoothstep(spills, 0.82 - spill * 0.25, fbm_over(vec2(u * 0.16, seed), spills));
	if (group <= 0.0) {
		return 0.0;
	}
	float meander = (fbm(vec2(y * 0.45, u * 0.2 + seed)) - 0.5) * 0.35 * smoothstep(0.0, 2.0, d);
	float uw = u + meander + 0.04 * (vnoise(vec2(y * 3.1, u * 2.0 + seed)) - 0.5);
	// The broad wash: wide, faint, long.
	float wash_len = streak_length * (0.8 + 1.4 * vnoise(vec2(uw * 0.35, seed + 2.0)));
	float wash = smoothstep(0.25, 0.75, vnoise(vec2(uw * 0.8, seed + 2.0)))
			* (1.0 - smoothstep(0.0, wash_len, d));
	// Runs of different widths: a band-limited noise across, thresholded softly.
	float runs = smoothstep(0.52, 0.7, fbm_over(vec2(uw * streak_density * 1.6, seed + 4.0), 0.52));
	float run_len = streak_length * (0.2 + 1.3 * vnoise(vec2(uw * 1.9, seed + 7.0))) * (0.6 + 0.6 * dirt);
	float fade = 1.0 - smoothstep(0.0, run_len, d);
	fade *= fade;
	float broken = 0.5 + 0.5 * smoothstep(0.25, 0.7, vnoise(vec2(uw * 9.0, y * 0.9 + seed)));
	float wash_in = smoothstep(0.0, 0.25 + 0.4 * vnoise(vec2(uw * 0.6, seed + 9.0)), d);
	float start = 0.45 * pow(vnoise(vec2(uw * 2.3, seed + 11.0)), 2.0);
	float runs_in = smoothstep(start, start + 0.06 + 0.15 * vnoise(vec2(uw * 4.0, seed + 9.0)), d);
	return group * (0.35 * wash * wash_in + 0.8 * runs * fade * broken * runs_in);
}


void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}


// A moving network of light along the flood line. The gap between the
// two nearest wave cells tightens to a bright filament at a fold.
float caustic_net(vec2 st, float t) {
	vec2 cell = floor(st);
	vec2 f = fract(st);
	float first = 4.;
	float second = 4.;
	for (int y=-1; y<=1; y++) {
		for (int x=-1; x<=1; x++) {
			vec2 offset = vec2(float(x),float(y));
			vec2 phase = vec2(dot(cell+offset,vec2(3.7,7.3)),dot(cell+offset,vec2(5.3,2.9)));
			vec2 delta = offset + .5 + .39*sin(phase + vec2(t,-.81*t)) - f;
			float d = dot(delta,delta);
			second = min(second,max(first,d));
			first = min(first,d);
		}
	}
	return 1. - smoothstep(.0,.084,second-first);
}

void fragment() {
	vec3 p = world_pos;
	vec3 n = normalize(world_nrm);
	vec3 an = abs(n);

	// Dominant-axis projection: uv in metres, T/B the world directions of +u/-v.
	vec2 uv;
	vec3 tangent;
	vec3 bitangent;
	float plane;   // the face's own coordinate (decorrelates parallel walls)
	int facing;    // 0 vertical, 1 up, -1 down
	if (an.y >= an.x && an.y >= an.z) {
		facing = n.y > 0.0 ? 1 : -1;
		uv = vec2(p.x, n.y > 0.0 ? p.z : -p.z);
		tangent = vec3(1.0, 0.0, 0.0);
		bitangent = n.y > 0.0 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 0.0, 1.0);
		plane = p.y;
	} else if (an.x > an.z) {
		facing = 0;
		uv = vec2(n.x > 0.0 ? -p.z : p.z, -p.y);
		tangent = n.x > 0.0 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 0.0, 1.0);
		bitangent = vec3(0.0, 1.0, 0.0);
		plane = p.x * 1.37 + 50.0;
	} else {
		facing = 0;
		uv = vec2(n.z > 0.0 ? p.x : -p.x, -p.y);
		tangent = n.z > 0.0 ? vec3(1.0, 0.0, 0.0) : vec3(-1.0, 0.0, 0.0);
		bitangent = vec3(0.0, 1.0, 0.0);
		plane = p.z * 1.37 - 50.0;
	}
	vec2 nuv = uv + vec2(mod(plane * 3.1, 211.0), mod(plane * 1.9, 173.0));   // noise coordinates
	bool outside = is_outside(p, n);
	float above_ground = p.y - ground_y;
	float storey = floor(above_ground / storey_height);
	float h = above_ground - storey * storey_height;   // height above this storey's floor

	// Large-scale state of the wall (~20 m): some stretches are much dirtier
	// than others. Scales the grime, the runoff, the damp and the moss.
	float dirt = smoothstep(0.2, 0.8, fbm(nuv * 0.05 + 19.0));

	vec3 albedo;
	vec3 orm;
	vec3 nm;
	float dado = 0.0;
	bool painted = false;
	bool plinth = outside && facing == 0 && above_ground < plinth_height;

	if (use_top_texture && (facing == 1 || (facing == 0 && top_on_vertical))) {
		vec2 tuv = uv / top_size_m;
		if (top_stochastic) {
			Hex hx = hex_tiles(tuv, 5.0);
			albedo = hex_albedo(top_albedo, hx);
			orm = hex_sample(top_orm, hx).rgb;
			nm = decode_normal(hex_sample(top_normal, hx));
		} else {
			albedo = texture(top_albedo, tuv).rgb;
			orm = texture(top_orm, tuv).rgb;
			nm = decode_normal(texture(top_normal, tuv));
		}
		albedo *= top_color.rgb * mix(0.85, 1.1, fbm(nuv * 0.2 + 29.0));   // uneven wear and staining
		if (facing == 1 && !outside) {
			// Polished patches crossed by fine, broken cleaning scratches.
			vec2 grain = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * nuv;
			float traffic = smoothstep(0.28, 0.72, vnoise(grain * vec2(0.7, 1.2)));
			float scuff = smoothstep(0.71, 0.9, vnoise(grain * vec2(4.0, 185.0)));
			scuff *= 1.0 - smoothstep(0.002, 0.009, fwidth(grain.y));
			albedo *= 1.0 - traffic * (0.07 + scuff * 0.24);
			orm.g = mix(orm.g, max(0.24, orm.g * 0.65), traffic * (1.0 - scuff));
		}
		if (puddles > 0.0 && facing == 1 && !outside) {
			// Water standing in the low parts of the floor. A pool has a
			// shoreline, not a gradient: its edge is under a centimetre wide
			// (wider only where a pixel covers more than that), the floor seen
			// through it is darker and browner the deeper the water stands, and
			// its surface is flat and shines. The floor is damp for a hand's
			// width round it, and further out a broken line of dried silt shows
			// how far the water reached when there was more of it.
			float low = warped(nuv * 0.3 + 91.0, 2.0);
			float lim = 0.62 - 0.12 * puddles;
			float pixel = fwidth(low);
			float shore = max(0.002, pixel);
			float pool = smoothstep(lim - 0.5 * shore, lim + 0.5 * shore, low);
			float depth = smoothstep(lim, lim + 0.1, low);
			float damp = smoothstep(lim - 0.022, lim, low) * (1.0 - pool);
			float reach = lim - 0.045 + 0.012 * (vnoise(nuv * 1.7 + 37.0) - 0.5);
			float band = max(0.004, pixel);
			float silt = smoothstep(reach - band, reach, low) * (1.0 - smoothstep(reach, reach + 0.6 * band, low))
					* smoothstep(0.3, 0.6, vnoise(nuv * 0.8 + 59.0));
			float haze = smoothstep(reach, reach + 0.01, low) * (1.0 - pool) * (1.0 - damp);
			albedo = mix(albedo, albedo * vec3(0.9, 0.86, 0.78), haze * 0.6);
			albedo = mix(albedo, albedo * vec3(0.66, 0.58, 0.46), silt * 0.55);
			albedo *= 1.0 - 0.3 * damp;
			vec3 murk = vec3(0.105, 0.09, 0.065);
			albedo = mix(albedo, mix(albedo * 0.56, murk, 0.25 + 0.5 * depth), pool);
			orm.g = mix(orm.g, min(orm.g + 0.15, 1.0), haze * 0.6);
			orm.g = mix(orm.g, orm.g * 0.8, damp);
			orm.g = mix(orm.g, 0.09, pool);
			nm = normalize(mix(nm, vec3(0.0, 0.0, 1.0), pool));
		}
	} else if (plinth) {
		vec2 luv = uv / plinth_size_m;
		albedo = texture(plinth_albedo, luv).rgb * plinth_color.rgb;
		float lip = plinth_height - above_ground;
		albedo *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.02, lip));   // shadow line at the top
		orm = texture(plinth_orm, luv).rgb;
		nm = decode_normal(texture(plinth_normal, luv));
	} else {
		painted = true;
		vec2 puv = uv / plaster_size_m;
		vec3 base;
		if (plaster_stochastic) {
			Hex hx = hex_tiles(puv, 3.0);
			base = hex_albedo(plaster_albedo, hx);
			orm = hex_sample(plaster_orm, hx).rgb;
			nm = decode_normal(hex_sample(plaster_normal, hx));
		} else {
			base = texture(plaster_albedo, puv).rgb;
			orm = texture(plaster_orm, puv).rgb;
			nm = decode_normal(texture(plaster_normal, puv));
		}
		vec3 paint = outside ? paint_color.rgb : interior_color.rgb;
		// Paint never fades evenly: soft patches of lighter and darker coats,
		// and outside it bleaches (paler, greyer) higher up the wall.
		paint *= mix(0.88, 1.07, warped(nuv * 0.12 + 23.0, 1.5));
		if (outside && facing == 0) {
			float bleach = 0.3 * smoothstep(3.0, 15.0, above_ground) * fbm(nuv * 0.08 + 61.0);
			paint = mix(paint, vec3(dot(paint, LUMA)) * 1.12, bleach);
		}
		albedo = base * paint;
		if (!outside && facing == 0 && dado_enabled && h < dado_height) {
			// Oil-paint dado: glossier, with a painted line at the top.
			dado = 1.0;
			albedo = base * dado_color.rgb * 1.6 * mix(0.9, 1.05, fbm(nuv * 0.5 + 83.0));
			albedo *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.025, dado_height - h));
			orm.g *= 0.55;
		}
		if (!outside && facing == 0 && flood_depth == 0.0) {
			// Chipped skirting, rubbed paint and the shadow of the slab above.
			// (Each looked up only at the height where it shows.)
			float chip = h < 0.11 ? vnoise(nuv * vec2(36.0, 73.0)) : 0.0;
			float baseboard = 1.0 - smoothstep(0.095, 0.105, h + chip * 0.004);
			float hand = 1.0 - smoothstep(0.06, 0.27, abs(h - 0.87));
			float rub = hand > 0.0 ? smoothstep(0.6, 0.84, vnoise(nuv * vec2(3.6, 64.0))) * hand * dirt : 0.0;
			float edge = (1.0 - smoothstep(0.0, 0.006, abs(h - 0.1))) * (1.0 - chip);
			float shadow = smoothstep(storey_height - 0.43, storey_height - 0.2, h);
			albedo *= 1.0 - baseboard * (0.55 - 0.2 * chip) - edge * 0.24 - rub * 0.37 - shadow * 0.19;
			orm.g = mix(orm.g, 0.43 + 0.18 * chip, baseboard);
			nm.y += edge * 0.48;
		}
	}

	// General grime: warped soft patches, more on dirty stretches and low down.
	float grime_amount = (!outside && interior_grime >= 0.0) ? interior_grime : grime_strength;
	float grime = smoothstep(0.25, 0.85, warped(nuv * 0.3, 2.5)) * grime_amount * (0.55 + 0.7 * dirt);
	if (facing == 0) {
		grime *= 1.0 + (outside ? 0.6 : 0.4) * (1.0 - smoothstep(0.0, 1.5, h));
	}
	albedo *= 1.0 - grime * 0.6;

	// Peeling: small flakes of paint gone, in clusters (some stretches of wall
	// have lots, most have few), a few more near the damp ground. Mostly the
	// grey plaster under the paint, the damaged texture (brick, cracks) only
	// in part of each flake, with little relief: wear, not holes.
	// Old indoor finishes. One coherent moisture field drives the lichen,
	// tide line and exposed base coat. Leave broad stretches of sound paint.
	float age = outside ? 0.0 : neglect;
	float moisture = 0.0;
	float grit = 0.0;
	if (age > 0.0) {
		vec3 damage = texture(under_albedo, nuv*.69).rgb;
		grit = texture(moss_albedo, nuv*1.63).g;
		float low = 1.0-smoothstep(.06,1.28,h);
		float high = smoothstep(storey_height-1.18,storey_height-.13,h);
		float vertical = texture(moss_albedo, nuv*vec2(.91,.144)).g;
		float stains = fbm(nuv*vec2(.73,.41)+79.0);
		float run = vnoise(vec2(nuv.x*32.,nuv.y*.65))*.62 + vnoise(nuv*vec2(83.,2.3))*.38;
		float spread = .67*stains+.32*vertical+.32*grit;
		float seep = smoothstep(.46,.72,run)*smoothstep(.38,.62,stains)*age;
		if (facing == 1) {
			// Silt around dried puddles on the hard floors.
			float pool = stains*.74 + damage.g*.22 + vertical*.13;
			float deposit = 1.0 - smoothstep(.0,.022,abs(pool-.553));
			float wet_floor = smoothstep(.53,.58,pool)*age;
			albedo *= 1.0 - .4*wet_floor - .34*deposit*age;
			orm.g = mix(orm.g,.22,wet_floor);
		}
		seep *= (facing == 0 ? .35+.65*high : 0.);
		albedo *= 1.-seep*vec3(.44,.46,.53);
		float join = facing == 0 ? max(low,high*.88) : .24;
		moisture = smoothstep(.38,.68,spread+join*.26) * age;
		float tide_line = 1.-smoothstep(.0,.035,abs(spread+join*.26-.49));
		albedo *= 1.0-.18*tide_line*age;
		albedo *= mix(vec3(1.),vec3(.39,.395,.265),moisture);
		float bloom = smoothstep(.36,.78,moisture+grit*.43) * age;
		albedo = mix(albedo, texture(moss_albedo, nuv*.54).rgb * vec3(.42,.44,.31), bloom*.81);
		albedo *= mix(vec3(1.),.7+damage*.58,age*.67);
		orm.g = mix(orm.g,.43,moisture*.7);
	}
	float peel_base = outside ? peel_amount : max(interior_peel,age*.56);
	if (painted && peel_base > 0.0 && (facing == 0 || (facing == -1 && !outside))) {
		float damp_bias = outside ? (1.0 - smoothstep(0.0, damp_height * 1.6, above_ground)) : 0.0;
		float cluster = smoothstep(0.3, 0.75, fbm(nuv * 0.22 + 61.0));
		float amount = (peel_base + damp_bias * 0.12) * (0.45 + 0.9 * cluster);
		float threshold = mix(0.86, 0.6, clamp(amount, 0.0, 1.0));
		threshold -= age*.047 + .107*moisture;
		float pn = warped_over(nuv * mix(3.0,1.56,age) + 31.0, 1.2, threshold - 0.08);
		if (age > 0.) {
			float chips = fbm(nuv*19.+9.)-.5;
			float dust = vnoise(nuv*132.)-.5;
			pn += age*((grit-.16)*.27 + chips*.34 + dust*.137);
		}
		if (pn > threshold - 0.03) {
			float peel = smoothstep(threshold, threshold + mix(.025,.008,age), pn) * (1.0 - dado * 0.6);
			float edge = smoothstep(threshold - 0.03, threshold, pn) - peel;
			vec2 uuv = uv / under_size_m;
			float deep = under_mix * smoothstep(0.35, 0.65, vnoise(nuv * 3.0 + 41.0));
			// Relative to the paint (albedo is linear, so a fixed grey would glow next to it):
			// the plaster under it is a little darker and duller; the damaged texture is
			// scaled to the same brightness.
			float lum = dot(albedo, LUMA);
			vec3 plain = mix(lum * vec3(1.04, 0.98, 0.88), albedo, 0.4) * 0.78;
			vec3 under = mix(plain, texture(under_albedo, uuv).rgb * lum * 1.1, deep);
			// A chalky lip catches the torch along the lifted skin.
			float lip = (1.-smoothstep(.0,.013,abs(pn-threshold+.008)))*age;
			under *= mix(vec3(1.),vec3(.83,.79,.72),age);
			albedo = mix(albedo * (1.0 - (.15+.34*age) * edge), under, peel);
			albedo += vec3(1.0,.87,.7)*lum*lip*.76;
			nm = normalize(mix(nm, decode_normal(texture(under_normal, uuv)), peel * under_relief * (0.4 + deep)));
			orm.g = mix(orm.g, 0.9, peel);
		}
	}

	if (outside) {
		if (facing == 0) {
			// Runoff from the slab edge above this storey and from the top of
			// the wall (where most water comes over).
			float u = uv.x + plane;
			float line_y = (storey + 1.0) * storey_height + ground_y;
			float s = runoff(u, p.y, line_y, 11.0 + storey * 7.0, 0.35 + 0.4 * dirt, dirt);
			s = max(s, runoff(u, p.y, envelope_max.y, 77.0, 0.75 + 0.25 * dirt, dirt) * 1.1);
			s = clamp(s * streak_strength, 0.0, 1.0);
			// Black algae where it stays wet, rust-brown dirt where it dries.
			vec3 stain = mix(vec3(0.17, 0.19, 0.15), vec3(0.36, 0.29, 0.21), vnoise(vec2(u * 0.7, p.y * 0.3) + 5.0));
			albedo = mix(albedo, albedo * stain, s);
			orm.g = mix(orm.g, 0.7, s);

			// Rising damp: a ragged, uneven top edge (higher on dirty stretches),
			// a soft gradient down to the wettest part, a faint salt line.
			float edge_noise = fbm(vec2(u * 1.8, above_ground * 2.2) + 50.0) - 0.5;
			float top_y = damp_height * (0.45 + 1.0 * fbm(vec2(u * 0.3, 5.0))) * (0.75 + 0.6 * dirt);
			float dh = above_ground + edge_noise * 0.45 * top_y;
			float damp = 1.0 - smoothstep(top_y * 0.4, top_y, dh);
			float tide = (smoothstep(top_y * 0.82, top_y * 0.95, dh) - smoothstep(top_y * 0.95, top_y * 1.05, dh))
					* smoothstep(0.4, 0.7, vnoise(vec2(u * 1.1, 9.0)));
			albedo *= 1.0 - 0.55 * damp;
			albedo = mix(albedo, albedo * vec3(1.2, 1.18, 1.1), tide * 0.35);
			// A dirty green algae film through the damp, real moss only where it
			// is thickest: at the foot of the wall, in warped patches.
			float algae = damp * smoothstep(0.3, 0.7, warped(nuv * 0.7 + 7.0, 2.0)) * moss_strength;
			albedo = mix(albedo, albedo * vec3(0.55, 0.66, 0.42), algae * 0.7);
			float foot = 1.0 - smoothstep(0.0, top_y * 0.6, dh);
			float moss = foot * smoothstep(0.45, 0.75, warped(nuv * 1.3 + 7.0, 1.5)) * moss_strength;
			moss = max(moss, s * smoothstep(0.62, 0.85, warped(nuv * 2.0 + 3.0, 1.0)) * moss_strength * 0.5);
			Hex mx = hex_tiles(uv / moss_size_m, 7.0);
			albedo = mix(albedo, hex_albedo(moss_albedo, mx) * 0.8, moss);
			nm = normalize(mix(nm, decode_normal(hex_sample(moss_normal, mx)), moss));
			orm.g = mix(orm.g, 0.95, max(moss, damp * 0.5));
		} else if (facing == 1) {
			// Moss and black algae on ledges, wall tops and the roof: a dark
			// film everywhere water sits, moss in the worst of it.
			float wet = warped(nuv * 0.5 + 13.0, 2.0);
			float film = smoothstep(0.3, 0.75, wet) * (0.5 + 0.5 * dirt);
			albedo *= 1.0 - 0.35 * film;
			float moss = smoothstep(0.55, 0.8, wet) * moss_strength * (0.4 + 0.6 * dirt);
			Hex mx = hex_tiles(uv / moss_size_m, 7.0);
			albedo = mix(albedo, hex_albedo(moss_albedo, mx) * 0.7, moss);
			nm = normalize(mix(nm, decode_normal(hex_sample(moss_normal, mx)), moss));
		} else {
			albedo *= 0.7 + 0.1 * fbm(nuv * 0.5);   // soffits stay dark and dirty
		}
	} else {
		if (facing == 0) {
			// Rising damp: a ragged brown tide mark, worst in the basement and
			// on the ground floor.
			float wet = interior_damp * mix(1.0, upper_damp, clamp(storey, 0.0, 1.0)) * (0.6 + 0.6 * dirt);
			float u = uv.x + plane;
			float top_y = 0.6 * (0.45 + fbm(vec2(u * 0.5, 3.0)));
			float reach = top_y * 1.5 + 0.2;                     // the highest the foot's marks come
			float dh = h;
			if (h < reach + 0.15 * top_y) {
				dh += (fbm(vec2(u * 2.0, h * 2.5) + 40.0) - 0.5) * 0.3 * top_y;
			}
			float damp = (1.0 - smoothstep(top_y * 0.45, top_y, dh)) * wet;
			float tide = (smoothstep(top_y * 0.8, top_y * 0.93, dh) - smoothstep(top_y * 0.93, top_y * 1.04, dh)) * wet;
			albedo = mix(albedo, albedo * vec3(0.74, 0.66, 0.52), damp);
			albedo = mix(albedo, albedo * vec3(0.62, 0.52, 0.38), tide * 0.5);
			if (flood_depth > 0.0) {
				// Wicking above the water and a fine deposit from an older high water mark.
				float grain = vnoise(vec2(u * 34.0, h * 15.0));
				float shore = h - flood_depth - 0.025 * grain - 0.08 * fbm(vec2(u * 2.0, 8.0));
				float soaked = 1.0 - smoothstep(0.02, 0.17, shore);
				float salt = 1.0 - smoothstep(0.004, 0.019, abs(shore - 0.13));
				albedo *= mix(vec3(1.0), vec3(0.28, 0.36, 0.29), soaked);
				albedo += vec3(0.1, 0.085, 0.06) * salt * grain;
				orm.g = mix(orm.g, 0.18 + grain * 0.1, soaked);
				// Formwork joints between pours. The tie holes are in the scan.
				vec2 bay = vec2(1.8, 0.9);
				vec2 q = abs(mod(vec2(uv.x, h) + 0.002 * grain, bay) - 0.5 * bay);
				vec2 edge = 0.5 * bay - q;
				float seam = 1.0 - smoothstep(0.001, 0.007, min(edge.x, edge.y));
				albedo *= 1.0 - 0.32 * seam * (0.6 + 0.4 * grain);
				if (warning_band && h > 0.92 && h < 1.52) {
					// Wrap the same worn paint around the post, including the eased corners.
					float run = p.x + p.z;
					float y = h + 0.014 * (grain - 0.5);
					float band = smoothstep(0.945, 0.952, y) * (1.0 - smoothstep(1.48, 1.487, y));
					float wear = fbm(vec2(run * 8.0, h * 12.0)) + 0.25 * grain;
					float cover = band * smoothstep(0.39, 0.65, wear) * 0.84;
					float stripe = smoothstep(-0.07, 0.07, sin(19.0 * (run + y)));
					vec3 paint = mix(vec3(0.014, 0.017, 0.015), vec3(0.54, 0.32, 0.055), stripe);
					albedo = mix(albedo, paint * (0.3 + 2.4 * dot(albedo, LUMA)), cover);
					orm.g = mix(orm.g, 0.52, cover);
				}
				if (shore < 1.35) {
					float t = TIME*.79;
					vec2 field = vec2(p.x+p.z,shore)*vec2(2.75,5.7);
					field += .29*sin(field.yx*1.55+vec2(t,-t))+.14*sin(field*3.+t);
					float focus = caustic_net(field,t);
					float falloff = 1.-smoothstep(.04,1.35,shore);
					// Modulate incident light. Unlit concrete stays dark.
					albedo *= 1.+(focus*.96-.09)*falloff*vec3(.75,.92,1.);
					orm.g = mix(orm.g,.27,falloff*.35);
				}
			}
			if (interior_streaks > 0.0) {
				// Leaks from the ceiling line: the same uneven washes and broken
				// runs as the rain marks outside, in a dirty brown, still wet.
				float line_y = ground_y + (storey + 1.0) * storey_height - 0.2;
				float s = runoff(u, p.y, line_y, 131.0 + storey * 7.0, 0.55 + 0.4 * dirt, dirt) * interior_streaks;
				s = clamp(s * 1.25, 0.0, 1.0);
				vec3 stain = mix(vec3(0.3, 0.3, 0.24), vec3(0.5, 0.4, 0.27), vnoise(vec2(u * 0.7, p.y * 0.3) + 5.0));
				albedo = mix(albedo, albedo * stain, s);
				orm.g = mix(orm.g, 0.3, s * 0.8);
			}
			if (mould > 0.0) {
				// Black mould: a speckled film where the wall stays wet, creeping
				// up from the skirting and down from the leaking ceiling line.
				float low = 1.0 - smoothstep(reach * 0.25, reach, dh);
				float high = h < storey_height - 1.5 ? 0.0 : smoothstep(storey_height - 1.25, storey_height - 0.3,
						h + (fbm(vec2(u * 1.3, 77.0)) - 0.5) * 0.5);
				if (max(low, high) > 0.0) {
					float film = smoothstep(0.4, 0.68, warped_over(nuv * 1.1 + 17.0, 1.8, 0.4))
							* (0.55 + 0.45 * vnoise(nuv * 11.0 + 7.0));
					float m = clamp(max(low, high * 0.8) * film * mould * (0.55 + 0.6 * dirt), 0.0, 1.0);
					albedo = mix(albedo, albedo * vec3(0.26, 0.29, 0.22), m);
					orm.g = mix(orm.g, 0.45, m * 0.5);
				}
				if (low > 0.0) {
					// Salts: where the damp dries out it leaves a pale, powdery
					// crust along the foot of the wall, in ragged broken patches.
					float crust = warped(nuv * 1.7 + 53.0, 1.4) + (vnoise(nuv * 13.0 + 3.0) - 0.5) * 0.22;
					float bloom = low * smoothstep(0.55, 0.66, crust) * (0.4 + 0.6 * vnoise(nuv * 29.0 + 11.0));
					bloom = clamp(bloom * mould, 0.0, 1.0);
					albedo = mix(albedo, mix(albedo, vec3(0.36, 0.37, 0.34), 0.6), bloom);
					orm.g = mix(orm.g, 0.95, bloom);
				}
			}
		}
		if (facing == 0 || facing == -1) {
			// Seepage from the slab above: warped brown stains, a soft darker
			// rim and faint concentric tide rings inside (each wet season).
			float near_ceiling = facing == -1 ? 1.0 : smoothstep(storey_height - 1.3, storey_height - 0.1, h);
			float lim = 0.61 - 0.06 * dirt;
			float bn = near_ceiling * seepage > 0.0 ? warped_over(nuv * 0.45 + 71.0, 2.2, lim - 0.08) : 0.0;
			float blot = smoothstep(lim - 0.06, lim + 0.05, bn) * near_ceiling * seepage;
			float rim = (smoothstep(lim - 0.08, lim - 0.03, bn) - smoothstep(lim - 0.01, lim + 0.05, bn))
					* near_ceiling * seepage;
			rim *= rim > 0.0 ? 0.4 + 0.6 * vnoise(nuv * 1.5 + 3.0) : 1.0;
			float rings = smoothstep(0.55, 0.95, 0.5 + 0.5 * sin(bn * 110.0)) * blot * 0.35;
			albedo = mix(albedo, albedo * vec3(0.84, 0.75, 0.58), blot * 0.85);
			albedo = mix(albedo, albedo * vec3(0.6, 0.5, 0.36), max(rim * 0.8, rings));
		}
	}

	ALBEDO = albedo;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	vec3 wn = normalize(tangent * nm.x + bitangent * nm.y + n * nm.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
