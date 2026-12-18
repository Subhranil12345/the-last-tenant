shader_type canvas_item;
// The lens the game is seen through (owner, 18 Dec 2026: "improve the
// graphics and looks of the game overall"): a fine moving film grain and a
// soft vignette that closes the corners in. Multiplied over the frame (it
// never reads the screen, so the fear blur under it keeps working, and it
// never lifts a black): grain shows in what is lit, the dark stays dark.
render_mode blend_mul, unshaded;

// How much the grain darkens a pixel at most.
uniform float grain : hint_range(0.0, 0.3) = 0.07;
// Grain frames a second (film runs at 24).
uniform float grain_fps = 24.0;
// The vignette: how dark the far corners go (0 none), and where it starts
// (from the middle, 0..1 of the half-diagonal).
uniform float vignette : hint_range(0.0, 1.0) = 0.3;
uniform float vignette_start : hint_range(0.0, 1.0) = 0.45;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 frame_size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 pixel = floor(SCREEN_UV * frame_size);
	float frame = floor(TIME * grain_fps);
	float g = hash(pixel + vec2(frame * 37.0, frame * 17.0));
	g = g * 0.6 + hash(floor(pixel * 0.5) + frame) * 0.4;           // a little clumped, like film
	vec2 from_middle = (SCREEN_UV - 0.5) * vec2(frame_size.x / frame_size.y, 1.0);
	float r = length(from_middle) / length(vec2(frame_size.x / frame_size.y, 1.0) * 0.5);
	float v = 1.0 - vignette * smoothstep(vignette_start, 1.0, r);
	COLOR = vec4(vec3((1.0 - grain * g) * v), 1.0);
}
