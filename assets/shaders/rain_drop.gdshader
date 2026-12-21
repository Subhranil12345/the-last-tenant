shader_type spatial;
// A falling rain drop as the eye sees it at night (owner, 21 Dec 2026: the
// drops "do not look real to me at all. It's just plain white. It has no
// texture"): a streak drawn out by its fall, mostly clear. Across, a thin
// bright core fading out at the edges; along, it thickens toward its head
// (the bottom: the drop itself) and fades out up its tail. What is behind it
// shows through, bent a little and lifted (a drop is a lens); lamps catch it
// (lit, sharp specular, light through it from behind), and it keeps a faint
// grey of the sky's light so it reads over the dark. No two drops alike: each
// its own strength and a slight lean of its core.
// levels/part1/drizzle.tscn draws each drop as a velocity-aligned quad.
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
// How much of the drop's core covers what is behind it, at most.
uniform float opacity : hint_range(0.0, 1.0) = 0.75;
// The sky's light it keeps (so it reads over the dark), and its colour.
uniform float sky : hint_range(0.0, 0.5) = 0.15;
uniform vec3 tint : source_color = vec3(0.72, 0.78, 0.88);
// How far what is behind it is bent (screen fraction at the core's edge), and lifted.
uniform float refraction : hint_range(0.0, 0.02) = 0.004;
uniform float lift : hint_range(0.0, 1.0) = 0.45;
// The core's width (of the quad's) and how much the drops differ.
uniform float core_width : hint_range(0.05, 1.0) = 0.55;
uniform float variety : hint_range(0.0, 1.0) = 0.6;
// Nearer the lens than this it is not drawn, and it is clear from `near_full` (m).
uniform float near_fade = 0.3;
uniform float near_full = 1.2;
// Indoors (world boxes, levels/part1/drizzle.gd `indoors`): never drawn there,
// whatever got past the roofs' height map (owner, 21 Dec 2026: "why can I see
// rain inside the building?").
uniform int indoor_count = 0;
uniform vec3 indoor_min[4];
uniform vec3 indoor_max[4];

varying float v_strength;
varying float v_lean;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	v_strength = mix(1.0 - variety, 1.0, hash(id + 1.7));
	v_lean = (hash(id + 7.3) - 0.5) * 0.25;
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	for (int i = 0; i < indoor_count; i++) {
		if (all(greaterThan(world, indoor_min[i])) && all(lessThan(world, indoor_max[i]))) {
			discard;
		}
	}
	// The quad's +Y is turned along its velocity (transform_align 3), so UV.y 0
	// is its leading end: `along` 0 at the tail (up), 1 at the head (down).
	float along = 1.0 - UV.y;
	float across = (UV.x - 0.5 - v_lean * (1.0 - along)) / (0.5 * core_width);
	float width = mix(0.45, 1.0, smoothstep(0.0, 0.9, along));        // thicker toward the drop
	float core = exp(-across * across / (width * width) * 2.2);
	float tail = smoothstep(0.0, 0.6, along) * (1.0 - smoothstep(0.9, 1.0, along));
	float a = core * tail * opacity * v_strength * smoothstep(near_fade, near_full, -VERTEX.z);
	// What is behind, bent toward the core's edge and lifted.
	vec2 bend = vec2(sign(across) * refraction * (1.0 - core), 0.0);
	vec3 behind = textureLod(screen_tex, SCREEN_UV + bend, 1.0).rgb;
	ALBEDO = tint * 0.25;
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
	BACKLIGHT = tint * 0.6;
	EMISSION = behind * lift + tint * sky;
	ALPHA = clamp(a, 0.0, 1.0);
}
