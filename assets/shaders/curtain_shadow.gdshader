shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform sampler2D projection : filter_linear, repeat_disable;
uniform sampler2D cloth : source_color, filter_linear_mipmap, repeat_enable;
uniform float lean = 0.;
void fragment() {
	vec2 p = UV;
	float pleat = 42. * p.x + .35 * sin(6. * p.y + TIME * .6);
	float fold = .5 + .36 * cos(pleat) + .14 * sin(2. * pleat);
	p.x += .012 * sin(pleat) + lean * (.9 - p.y);
	vec2 blur = vec2(.006 + .006 * fold);
	float body = texture(projection,p).a * .36;
	body += .16 * (texture(projection,p+blur).a + texture(projection,p-blur).a
		+ texture(projection,p+vec2(blur.x,-blur.y)).a + texture(projection,p+vec2(-blur.x,blur.y)).a);
	float weave = texture(cloth, UV).r;
	float trim = max(1. - smoothstep(.009,.014,abs(UV.x-.5)),1. - smoothstep(.007,.011,abs(UV.y-.195)));
	ALBEDO = vec3(.023,.011,.009);
	ALPHA = max(.95*trim, clamp(.18 + .26*fold - weave*.1 + body * (.78 - .11*fold), .0, .97));
}
