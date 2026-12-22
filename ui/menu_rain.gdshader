shader_type canvas_item;
// Fine rain over the main menu's picture: two depths of thin slanting streaks,
// faint enough that the picture stays the picture.
render_mode blend_add, unshaded;

uniform float strength : hint_range(0.0, 0.3) = 0.055;
uniform vec3 colour : source_color = vec3(0.72, 0.78, 0.9);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// One depth of rain: columns `across` to a screen height, each with drops of
// its own speed and length.
float sheet(vec2 at, float across, float speed, float salt) {
	at.x += at.y * 0.06;                                    // the wind's slant
	float column = floor(at.x * across);
	float own = hash(vec2(column, salt));
	float down = at.y * 1.6 - TIME * speed * (0.8 + 0.5 * own) + own * 37.0;
	float drop = floor(down);
	float there = step(0.72, hash(vec2(column + salt, drop)));
	float along = fract(down);
	float tail = smoothstep(0.0, 0.16, along) * (1.0 - smoothstep(0.16, 0.2, along));
	float thin = 1.0 - smoothstep(0.0, 0.5, abs(fract(at.x * across) - 0.5) * 2.0 * 1.6);
	return there * tail * thin;
}

void fragment() {
	vec2 at = SCREEN_UV * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float rain = sheet(at, 210.0, 3.4, 1.0) * 0.65 + sheet(at, 120.0, 4.6, 7.0);
	COLOR = vec4(colour * rain * strength, 1.0);
}
