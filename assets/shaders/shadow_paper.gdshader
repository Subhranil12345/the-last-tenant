shader_type spatial;

uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic;
uniform bool occupied = false;
uniform float light : hint_range(0, 1) = 1.0;
uniform float width;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.65)) * vec2(width, -2.08);
	vec3 grain = texture(paper, UV).rgb;
	float pool = exp(-dot(p, p) * 1.55);
	float shade = 0.0;
	if (occupied) {
		// A hanging head and narrow shoulders moving behind the paper.
		float lean = sin(TIME * 1.2) * 0.048;
		vec2 head = p - vec2(lean + 0.08, 0.25 + 0.018 * cos(TIME * 1.8));
		head.x += head.y * 0.4;
		float silhouette = length(head / vec2(0.135, 0.195)) - 1.0;
		vec2 body = vec2(abs(p.x - lean * 0.6), p.y);
		float shoulders = max(body.x - 0.235 + 0.04 * sin(8.0 * p.y), p.y - 0.115 + body.x * 0.48);
		float neck = max(abs(head.x + 0.035) - 0.08, abs(p.y - 0.13) - 0.12);
		shade = 1.0 - smoothstep(-0.045, 0.055, min(silhouette * 0.15, min(shoulders, neck)));
	}
	ALBEDO = grain * (0.6 - 0.48 * shade);
	ROUGHNESS = 0.94;
	EMISSION = vec3(1.0, 0.46, 0.16) * grain * (0.12 + pool * 1.8)
		* (1.0 - 0.98 * shade) * light * (0.97 + 0.03 * sin(TIME * 5.1));
}
