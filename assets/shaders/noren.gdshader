shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color = vec3(.12,.22,.31);
uniform sampler2D linen : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float phase = 0.;

void vertex() {
	float fold = UV.x * 18.85 + phase;
	VERTEX.z += .019 * sin(fold) + .008 * sin(2. * fold);
	VERTEX.y += UV.y * (.009*sin(fold) + .004*sin(4.7*fold) - .014*sin(UV.x*3.14));
	VERTEX.y -= .017*UV.x*sin(phase);
	NORMAL = normalize(vec3(-.82 * cos(fold) - .68 * cos(2. * fold), 0., 1.));
}

void fragment() {
	vec2 p = (UV - vec2(.5, .51)) * vec2(.43,.62);
	float r = length(p);
	float a = atan(p.x,p.y);
	float sector = mod(a + .628318, 1.256637) - .628318;
	float petal = length(vec2(r*sin(sector), (r*cos(sector)-.071)*.84));
	float ink = 1. - smoothstep(.033,.035,petal);
	ink = max(ink,1.-smoothstep(.011,.013,abs(r-.14)));
	ink = max(ink,1.-smoothstep(.012,.014,r));
	ink = max(ink,1.-smoothstep(.007,.010,abs(UV.y-.915)));
	ink = max(ink,1.-smoothstep(.002,.005,abs(UV.y-.946)));
	float grain = fract(sin(dot(floor(UV * vec2(174.,256.)),vec2(25.43,34.3))) * 4213.);
	ALBEDO = mix(dye,vec3(.62,.54,.36),ink) * (.87 + .13 * grain) * (.56 + texture(linen, UV * vec2(.7, 1.)).rgb);
	// The loose lower edge absorbs moisture unevenly along the weave.
	float wash = texture(linen,vec2(UV.x*.91, UV.y*.36+phase)).r;
	float fray = smoothstep(.953,1.,UV.y);
	if (fray > .14 + .46 * grain + .41*wash) discard;
	float tide = smoothstep(.64,.98,UV.y+.24*(wash-.43)+.037*sin(UV.x*16.+phase));
	ALBEDO *= mix(vec3(.82,.77,.69),vec3(.34,.29,.19),tide);
	ALBEDO *= .65+.53*wash;
	ROUGHNESS = .94;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
