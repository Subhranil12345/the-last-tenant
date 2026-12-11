shader_type canvas_item;
// The camcorder's playback picture (player/camcorder/playback.gd): the clip
// filmed again at a cheap camera's size, zoomed by cropping (so it pixelates
// honestly), with grain, a little crush in the darks, and the night mode's
// green-grey when the clip was shot in it. No VHS look (bible 7.4).

uniform float zoom = 1.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float night_gain = 7.0;
// The tape's black floor in night mode, under the viewfinder's
// (viewfinder.gdshader): what was too dark to see through the eyepiece shows,
// faintly, on the tape (the found-footage rule, made deliberate: room
// redesign, 12 Dec 2026).
uniform float night_floor = 0.0;
uniform float grain = 0.035;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = vec2(0.5) + (UV - vec2(0.5)) / zoom;
	vec3 c = texture(TEXTURE, uv).rgb;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float n = hash(floor(UV * vec2(480.0, 270.0) * zoom) + vec2(seed * 37.0, seed * 17.0)) - 0.5;
	c = c * 1.05 - 0.01 + n * grain * (0.6 + 1.6 * (1.0 - smoothstep(0.0, 0.2, luma)));
	float g = max(luma - night_floor, 0.0) * night_gain;
	g = g / (1.0 + g);
	c = mix(c, vec3(0.70, 1.0, 0.72) * g + n * grain * 2.5, night);
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
