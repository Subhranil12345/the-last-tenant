shader_type canvas_item;
// The camcorder's viewfinder (player/camcorder/viewfinder.gd): what the lens
// sees, as a cheap sensor shows it. Light grain, heavier in the dark (the gain
// goes up); night mode turns it green-grey mono with the gain far up. No VHS
// look: the story bible keeps found footage subtle (section 7.4).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float night_gain = 7.0;
uniform float grain = 0.025;
uniform float vignette = 0.5;
uniform float seed = 0.0;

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
	float g = luma * night_gain;
	g = g / (1.0 + g);
	vec3 nv = vec3(0.70, 1.0, 0.72) * g + n * grain * 3.5;
	c = mix(day, nv, night);
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * dot(v, v) * 1.5;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
