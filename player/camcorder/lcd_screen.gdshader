shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// The camcorder's flip screen (player/camcorder/camcorder.gd): the lens live,
// from its SubViewport, while it records in his hand; dark glass otherwise.
// Night mode tints it as the viewfinder does.

uniform sampler2D picture : source_color, filter_linear;
uniform float on : hint_range(0.0, 1.0) = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.15;
uniform float night_gain = 7.0;
// It is live only while recording: it shows what goes on the tape, so it
// keeps the tape's black floor (playback.gdshader), not the viewfinder's.
uniform float night_floor = 0.0;

void fragment() {
	// Off, the picture is never read: a viewport that has not drawn yet can
	// hold anything, and a blend would let it through.
	vec3 c = vec3(0.012, 0.014, 0.017);
	if (on > 0.5) {
		c = texture(picture, UV).rgb;
		float luma = dot(c, vec3(0.299, 0.587, 0.114));
		float g = max(luma - night_floor, 0.0) * night_gain;
		g = g / (1.0 + g);
		c = mix(c, vec3(0.70, 1.0, 0.72) * g, night) * brightness;
	}
	ALBEDO = c;
}
