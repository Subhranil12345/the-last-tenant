shader_type spatial;
// Frosted glass (a bath door's, 203): what stands behind it comes through as
// a blur of its shape and its light, never its detail. Reads the screen
// behind (drawn in the transparent pass) at a blurred mip level; the glass
// itself is a pale, milky, slightly glossy sheet over it.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec3 milk : source_color = vec3(0.62, 0.64, 0.63);
// How much of the sheet is its own milky colour (the rest is what is behind).
uniform float milkiness : hint_range(0.0, 1.0) = 0.42;
// Mip level of the blur.
uniform float blur : hint_range(0.0, 8.0) = 2.4;

void fragment() {
	vec3 behind = textureLod(screen, SCREEN_UV, blur).rgb;
	ALBEDO = milk * milkiness;
	EMISSION = behind * (1.0 - milkiness);
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
}
