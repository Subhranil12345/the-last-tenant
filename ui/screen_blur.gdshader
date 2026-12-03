shader_type canvas_item;
// Fear blurs his sight (owner, 3 Dec 2026: "make the screen blurry and panting
// sound of the player"): the view swims, doubles and darkens at the edges in
// time with a racing heartbeat. `amount` 0 = clear (the HUD hides the rect),
// 1 = he can barely see. Drawn over the 3D view only: subtitles stay sharp.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float heart_rate = 1.9;   // beats per second

void fragment() {
	float t = TIME;
	vec2 uv = SCREEN_UV + vec2(sin(t * 1.3 + SCREEN_UV.y * 6.0), cos(t * 1.1 + SCREEN_UV.x * 5.0)) * 0.004 * amount;
	float lod = amount * 3.0;
	vec3 c = textureLod(screen_texture, uv, lod).rgb;
	vec2 ghost = vec2(0.014, 0.005) * amount * (0.6 + 0.4 * sin(t * 2.1));
	c = mix(c, textureLod(screen_texture, uv + ghost, lod + 0.5).rgb, 0.35 * amount);
	float beat = pow(0.5 + 0.5 * sin(t * heart_rate * 6.2832), 10.0);
	float edge = smoothstep(0.2, 0.78, distance(SCREEN_UV, vec2(0.5)));
	c *= 1.0 - edge * (0.5 + 0.3 * beat) * amount;
	COLOR = vec4(c, 1.0);
}
