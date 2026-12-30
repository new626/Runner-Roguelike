// Mondstrahlen: Wo der Himmel frei ist, zieht sein Licht vom Mond weg über das Bild; Türme und Mauern werfen Streifen hinein.
// Liegt wie ink_lines.gdshader auf einem QuadMesh (2 x 2) im Bild der Kamera.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(0.52, 0.66, 1.0);
uniform vec3 moon_dir = vec3(-0.30, 0.30, -0.90); // wie in castle_sky.gdshader
uniform float strength = 0.85;
const int STEPS = 28;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 to_moon = (VIEW_MATRIX * vec4(normalize(moon_dir), 0.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(to_moon, 0.0);
	vec2 moon = clip.xy / max(clip.w, 0.001) * 0.5 + 0.5;
	// Steht der Mond weit neben dem Bild oder hinter der Kamera, gibt es keine Strahlen.
	vec2 outside = max(abs(moon - 0.5) - 0.5, 0.0);
	float seen = smoothstep(0.05, 0.35, -to_moon.z) * (1.0 - smoothstep(0.1, 0.7, length(outside)));
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	float light_sum = 0.0;
	if (seen > 0.0) {
		vec2 way = (moon - SCREEN_UV) / float(STEPS);
		float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		for (int i = 0; i < STEPS; i++) {
			vec2 at = SCREEN_UV + way * (float(i) + jitter);
			vec2 off = (at - moon) * vec2(aspect, 1.0);
			// Außerhalb des Bilds ist unbekannt, was dort steht: die Randfarbe weiterziehen.
			float sky = step(textureLod(depth_tex, clamp(at, 0.002, 0.998), 0.0).r, 0.0000001);
			light_sum += sky * exp(-dot(off, off) * 9.0);
		}
	}
	float away = length((SCREEN_UV - moon) * vec2(aspect, 1.0));
	float beam = light_sum / float(STEPS);
	// Einzelne Strahlenbündel, die langsam um den Mond wandern.
	vec2 dir = (SCREEN_UV - moon) * vec2(aspect, 1.0);
	float angle = atan(dir.y, dir.x);
	float bundle = 0.5 + 0.2 * sin(angle * 11.0 + TIME * 0.09) + 0.17 * sin(angle * 23.0 - TIME * 0.13) + 0.13 * sin(angle * 41.0 + TIME * 0.21);
	bundle = mix(1.0, bundle * bundle * 2.4, smoothstep(0.08, 0.3, away));
	// Vor der Figur und dem nahen Boden liegt weniger davon, damit Kämpfe klar bleiben.
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	beam *= mix(0.35, 1.0, smoothstep(6.0, 30.0, -behind.z / behind.w));
	// Nah am Mond schwächer, sonst überstrahlt er sein eigenes Gesicht.
	ALBEDO = color * beam * exp(-away * 1.2) * mix(0.25, 1.0, smoothstep(0.05, 0.35, away)) * bundle * strength * seen;
}
