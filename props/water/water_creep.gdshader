shader_type spatial;
// The wet trail of props/water/water_creep.gd: a dark, glossy film that has
// reached as far as `progress` along its ribbon (UV.x 0..1 along it, UV.y
// across). Its front and its edges wander, so it reads as water finding its
// way, not a painted stripe.
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 colour : source_color = vec3(0.03, 0.032, 0.034);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float wander = noise(vec2(UV.x * 40.0, UV.y * 3.0)) * 0.45;
	float edge = 1.0 - smoothstep(0.45 + wander * 0.5, 0.95, across);
	float front = smoothstep(0.0, 0.012, progress - UV.x + (noise(vec2(UV.y * 6.0, TIME * 0.7)) - 0.5) * 0.01);
	float a = edge * front;
	if (a < 0.02) {
		discard;
	}
	ALBEDO = colour;
	ROUGHNESS = 0.02;
	SPECULAR = 1.0;
	// A thin film: what is under it shows through, darkened and glossy.
	ALPHA = a * 0.62;
}
