shader_type spatial;
// Figured glass (型板ガラス) in a Showa wooden door (203): what stands behind
// it comes through as a blur of its shape and its light, never its detail.
// Reads the screen behind (drawn in the transparent pass) at a blurred mip
// level, bent a little by the glass's pattern (a height map,
// tools/textures/make_fusuma_papers.py); the glass itself is a pale, milky,
// slightly glossy sheet over it, its pattern catching the light. One sheet,
// seen from both sides.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D pattern : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 milk : source_color = vec3(0.62, 0.64, 0.63);
// How much of the sheet is its own milky colour (the rest is what is behind).
uniform float milkiness : hint_range(0.0, 1.0) = 0.42;
// Mip level of the blur.
uniform float blur : hint_range(0.0, 8.0) = 2.4;
// The pattern's repeats across the sheet (its size / the tile's), and how
// far it bends what is behind.
uniform vec2 tiles = vec2(6.0, 8.0);
uniform float bend : hint_range(0.0, 0.05) = 0.012;
uniform float relief : hint_range(0.0, 2.0) = 0.6;

void fragment() {
	vec2 uv = UV * tiles;
	float h = texture(pattern, uv).r;
	float hx = texture(pattern, uv + vec2(1.0 / 256.0, 0.0)).r - h;
	float hy = texture(pattern, uv + vec2(0.0, 1.0 / 256.0)).r - h;
	vec3 behind = textureLod(screen, SCREEN_UV + vec2(hx, hy) * bend * 20.0, blur).rgb;
	ALBEDO = milk * milkiness * (0.92 + 0.08 * h);
	EMISSION = behind * (1.0 - milkiness);
	NORMAL_MAP = vec3(0.5 - hx * 3.0, 0.5 - hy * 3.0, 1.0);
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.3;
	SPECULAR = 0.45;
}
