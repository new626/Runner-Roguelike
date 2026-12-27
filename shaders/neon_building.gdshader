// Hochhaus bei Nacht: dunkle Fassade, zufällig erleuchtete Fenster, Leuchtkante oben.
shader_type spatial;
render_mode unshaded;
uniform vec3 wall : source_color = vec3(0.035, 0.03, 0.085);
uniform vec3 haze : source_color = vec3(0.24, 0.10, 0.42);
varying vec3 world;
varying vec3 face;
varying flat vec3 seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(NORMAL);
	seed = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 p = vec2(face.x > 0.5 ? world.z : world.x, world.y);
	vec2 cell = floor(p / vec2(0.95, 1.55));
	vec2 f = fract(p / vec2(0.95, 1.55));
	float pick = hash(cell + floor(seed.xz));
	vec2 aa = fwidth(p) * 0.8;
	float window = smoothstep(0.18 - aa.x, 0.18 + aa.x, f.x) * smoothstep(0.82 + aa.x, 0.82 - aa.x, f.x)
			* smoothstep(0.30 - aa.y, 0.30 + aa.y, f.y) * smoothstep(0.80 + aa.y, 0.80 - aa.y, f.y);
	vec3 tint = mix(vec3(1.0, 0.55, 0.25), vec3(0.25, 0.75, 1.0), step(0.55, hash(floor(seed.xz) + 3.0)));
	float lit = step(0.80, pick) * (0.35 + 0.65 * hash(cell + 9.0));
	vec3 c = mix(haze, wall, smoothstep(-32.0, 18.0, world.y));
	c *= 0.75 + 0.35 * step(0.06, fract(world.y / 6.2)) * (face.x > 0.5 ? 1.0 : 0.7);
	if (face.y < 0.5) c += tint * window * (lit * 0.7 + 0.018);
	ALBEDO = c;
}
