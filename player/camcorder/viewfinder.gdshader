shader_type canvas_item;
// The camcorder's viewfinder (player/camcorder/viewfinder.gd): what the lens
// sees, as a cheap sensor shows it. Light grain, heavier in the dark (the gain
// goes up); night mode turns it green-grey mono with the gain far up. No VHS
// look: the story bible keeps found footage subtle (section 7.4).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float night_gain = 7.0;
// Night mode cuts what is darker than this before its gain: the far end of a
// corridor that only the dim ambient lights stays black, and only what the
// lamp throws on shows (owner, 11 Dec 2026). The room redesign (12 Dec 2026)
// tried 0.04 and 0.05: the 3rd floor's grimy walls went black inside the
// lamp's reach, so it stays 0.03, and the shorter throw (4.5 m) keeps past
// the lamp black. The tape's floor is lower (playback.gdshader,
// lcd_screen.gdshader): it sees a little more.
uniform float night_floor = 0.03;
uniform float grain = 0.025;
uniform float vignette = 0.5;
uniform float seed = 0.0;
uniform float static_burst : hint_range(0.0, 1.0) = 0.0;
// 0 dark, 1 open: the eye coming to the eyepiece (viewfinder.gd).
uniform float eyepiece : hint_range(0.0, 1.0) = 1.0;

// Hash without sine (Dave Hoskins): even at large pixel coordinates it gives
// grain, not the diagonal bands a sine hash leaves on some GPUs.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float n = hash(floor(FRAGCOORD.xy / 1.5) + vec2(seed * 37.0, seed * 17.0)) - 0.5;
	float dark = 1.0 - smoothstep(0.0, 0.2, luma);
	vec3 day = c + n * grain * (0.5 + 1.8 * dark);
	float g = max(luma - night_floor, 0.0) * night_gain;
	g = g / (1.0 + g);
	vec3 nv = vec3(0.70, 1.0, 0.72) * g + n * grain * 3.5;
	c = mix(day, nv, night);
	float snow = hash(floor(FRAGCOORD.xy * 0.5) + vec2(seed * 53.0, seed * 19.0));
	float tear = step(0.975, hash(vec2(floor(FRAGCOORD.y / 3.0), floor(seed * 41.0))));
	snow = clamp(snow * 0.86 + tear * 0.42, 0.0, 1.0);
	c = mix(c, vec3(snow), static_burst * 0.96);
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * dot(v, v) * 1.5;
	// Opening from the middle out, as the eye settles at the eyepiece.
	c *= smoothstep(0.0, 1.0, eyepiece * 2.4 - length(v) * 1.4) * eyepiece;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
