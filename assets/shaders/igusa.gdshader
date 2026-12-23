shader_type spatial;

// Woven rush with indigo heri. Filter the fine strands out at grazing angles.
uniform float columns = 6.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.31, 72.89))) * 13571.1);
}

void fragment() {
	vec2 cell = UV * vec2(columns, 2.);
	vec2 tile = floor(cell);
	vec2 at = fract(cell);
	// A pair of crosswise mats at alternate ends of the room.
	if (columns >= 4. && (tile.x < 2. && tile.y == 0. || tile.x >= columns - 2. && tile.y > 0.)) {
		cell = vec2(cell.y * 2., cell.x * .5);
		tile = floor(cell);
		at = fract(cell);
	}
	float strand = cell.y * 265.;
	float weave = (sin(strand * 6.283) + 0.45 * sin(cell.x * 135.)) * (1. - smoothstep(.12, .7, fwidth(strand)));
	float grain = hash(vec2(floor(cell.x * 18.), floor(strand)));
	float edge = min(at.x, 1. - at.x);
	float seam = min(at.y, 1. - at.y);
	vec3 rush = mix(vec3(.255,.188,.086), vec3(.354,.294,.15), hash(tile + 8.));
	rush *= .88 + .12 * grain + .072 * weave;
	vec3 cloth = vec3(.021,.038,.047) + vec3(.055,.05,.029) * smoothstep(.88, 1., cos(edge * 550.));
	ALBEDO = mix(cloth, rush, smoothstep(.027,.031,edge)) * (.52 + .48 * smoothstep(.0,.004,seam));
	ROUGHNESS = .93;
}
