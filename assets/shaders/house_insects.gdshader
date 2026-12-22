shader_type spatial;
render_mode cull_disabled;

uniform bool moth = false;
uniform bool fly = false;
instance uniform float phase;
instance uniform float scurry = 0.0;

void vertex() {
	if (moth || fly) {
		float beat = 0.34 + 0.93 * sin(TIME * ((fly ? 123.0 : 51.0) + phase) + phase);
		VERTEX.y += abs(VERTEX.x) * sin(beat);
		VERTEX.x *= cos(beat);
	}
}

float line_distance(vec2 p, vec2 a, vec2 b) {
	vec2 v = b - a;
	return length(p - a - v * clamp(dot(p - a, v) / dot(v, v), 0., 1.));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float side = sign(p.x);
	p.x = abs(p.x);
	if (fly) {
		vec2 wing = p - vec2(0.5, 0.0);
		wing.y -= wing.x * 0.68;
		if (length(wing / vec2(0.47, 0.29)) > 1.0) { discard; }
		ALBEDO = vec3(0.22, 0.27, 0.29);
		ROUGHNESS = 0.24;
		BACKLIGHT = vec3(0.42, 0.47, 0.5);
	} else if (moth) {
		// Two lobes, a scalloped margin, fine radial veins and a pair of eyespots.
		float r = length(p);
		float a = atan(p.y, p.x);
		float rim = 0.76 + 0.24 * cos(4.8 * a + 1.7) + 0.019 * sin(a * 36.0);
		if (r > rim || a < -0.97 || a > 1.31) { discard; }
		float spot = length((p - vec2(0.61, -0.27)) * vec2(1.0, 0.7));
		float pigment = 0.82 + 0.095 * sin(48.0 * r + 4.0 * sin(6.0 * a));
		pigment *= 1.0 - 0.28 * pow(abs(sin(13.0 * a)), 20.0);
		if (spot < 0.105 || r > rim - 0.06) { pigment *= 0.26; }
		if (spot < 0.048) { pigment = 0.94; }
		ALBEDO = vec3(0.68, 0.50, 0.30) * pigment;
		BACKLIGHT = ALBEDO * 0.65;
		ROUGHNESS = 0.94;
	} else {
		float feet = 1.0;
		for (int i = -1; i <= 1; i++) {
			float s = float(i);
			float stride = sin(64.0 * TIME + phase + s * 3.14) * 0.13 * side * scurry;
			vec2 knee = vec2(0.46, 0.19 + s * 0.32 + stride);
			feet = min(feet, line_distance(p, vec2(0.1, 0.15 + s * 0.13), knee));
			feet = min(feet, line_distance(p, knee, knee + vec2(0.19, 0.12 + s * 0.12)));
		}
		float feeler = line_distance(p, vec2(0.07, -0.25), vec2(0.38 + 0.09 * sin(TIME * 10.0 + phase), -0.95));
		if (feet > 0.026 && feeler > 0.015) { discard; }
		ALBEDO = vec3(0.06, 0.025, 0.009);
	}
}
