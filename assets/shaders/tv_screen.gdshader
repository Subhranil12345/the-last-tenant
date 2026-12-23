shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// The picture on the haunted CRT in 307 (props/tv/haunted_tv.gd drives the
// uniforms). Lives on the TV's `_Screen_Detail` surface, UVs 0..1 across the
// picture (y down). Off: dark glossy glass. On: snow with a rolling hum bar,
// scanlines and torn rows; `feed_amount` fades in the picture from the TV's
// feed camera (a SubViewport) through the snow. Switching off squashes the
// picture to a bright line, then a dot, as a CRT does.

uniform float power : hint_range(0.0, 1.0) = 0.0;          // 0 off .. 1 fully on
uniform float brightness = 1.8;                            // emission at full picture
uniform float crackle : hint_range(0.0, 1.0) = 0.0;        // interference burst (tearing, flash)
uniform float vhold : hint_range(0.0, 1.0) = 0.0;          // vertical-hold slip (picture rolls)
uniform float feed_amount : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D feed : source_color, filter_linear, repeat_disable;
uniform float clear_picture : hint_range(0.0, 1.0) = 0.0;  // how well the set holds the feed: 1 = to be read
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(0.8, 0.9, 1.0, 1.0);


float hash12(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + ivec2(1 << 16));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = h * 747796405u + 2891336453u;
	h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u;
	return float((h >> 22u) ^ h) * (1.0 / 4294967295.0);
}


void fragment() {
	float t = TIME + seed;
	// Off / on: a horizontal line first, then a dot.
	float sy = mix(0.006, 1.0, smoothstep(0.45, 1.0, power));
	float sx = smoothstep(0.0, 0.45, power);
	vec2 c = (UV - 0.5) / max(vec2(sx, sy), vec2(1e-4));
	float inside = step(abs(c.x), 0.5) * step(abs(c.y), 0.5) * step(0.001, power);
	vec2 puv = c + 0.5;

	// Rows slip sideways (worse in a burst); the picture wobbles and rolls.
	float row = floor(puv.y * 140.0);
	puv.x += (hash12(vec2(row, floor(t * 24.0))) - 0.5) * (0.004 + 0.06 * crackle);
	puv.x += sin(puv.y * 11.0 + t * 2.7) * 0.0025;
	puv.y = fract(puv.y + vhold);

	// Snow: coarse grains changing every frame, a little clumpy.
	vec2 cell = floor(puv * vec2(210.0, 158.0));
	float frame = floor(t * 30.0);
	float snow = hash12(cell + frame * vec2(37.0, 91.0));
	snow = mix(snow, hash12(floor(cell * 0.5) + frame * vec2(13.0, 7.0)), 0.3);
	snow = pow(snow, 1.5);

	// The feed: grey, contrasty, with snow still crawling over it.
	vec3 fd = texture(feed, clamp(puv, vec2(0.0), vec2(1.0))).rgb;
	float held = clear_picture * (1.0 - smoothstep(0.35, 0.9, crackle));
	float fl = smoothstep(mix(0.015, 0.004, held), mix(0.55, 0.42, held), dot(fd, vec3(0.3, 0.59, 0.11)));
	float pic = mix(snow * 0.85, fl * mix(1.05, 0.8, held) + (snow - 0.3) * mix(0.18, 0.05, held), feed_amount);

	float bar = 0.8 + 0.2 * smoothstep(0.05, 0.4, abs(fract(puv.y * 0.85 - t * 0.11) - 0.5));
	float scan = 0.8 + 0.2 * sin(puv.y * 6.28318 * 150.0);
	vec2 q = (UV - 0.5) * 2.0;
	float vig = clamp(1.0 - 0.35 * dot(q * q, vec2(1.0, 1.2)), 0.0, 1.0);
	float flash = 1.0 + 3.0 * (1.0 - smoothstep(0.3, 1.0, power)) * step(0.001, power);
	float lum = pic * bar * scan * vig * (1.0 + 0.9 * crackle) * flash * inside;

	ALBEDO = vec3(0.012, 0.014, 0.013);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	EMISSION = tint.rgb * lum * brightness;
}
