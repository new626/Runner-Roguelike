// Nachthimmel mit großem Mond und Wolkenbändern in flachen Stufen, zum Horizont hin heller Dunst.
shader_type sky;
uniform vec3 top : source_color = vec3(0.04, 0.045, 0.11);
uniform vec3 middle : source_color = vec3(0.15, 0.18, 0.31);
uniform vec3 haze : source_color = vec3(0.42, 0.48, 0.60);
uniform vec3 moon_color : source_color = vec3(0.93, 0.95, 1.0);
uniform vec3 moon_dir = vec3(-0.30, 0.30, -0.90);
uniform float moon_size = 0.10;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 5.0) * 0.28 + noise(p * 4.7 + 9.0) * 0.17;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 c = mix(haze, middle, smoothstep(0.0, 0.22, h));
	c = mix(c, top, smoothstep(0.18, 0.75, h));
	vec3 m = normalize(moon_dir);
	float away = acos(clamp(dot(d, m), -1.0, 1.0));
	c += vec3(0.20, 0.26, 0.38) * exp(-away * 3.2);
	vec2 star = vec2(atan(d.x, d.z) * 60.0, d.y * 70.0);
	float twinkle = step(0.985, hash(floor(star))) * (1.0 - smoothstep(0.05, 0.16, length(fract(star) - 0.5)));
	c += twinkle * smoothstep(0.2, 0.5, h) * 0.7;
	vec3 side = normalize(cross(vec3(0, 1, 0), m));
	vec2 on_moon = vec2(dot(d, side), dot(d, cross(m, side))) / moon_size;
	float disc = 1.0 - smoothstep(0.985, 1.0, away / moon_size);
	float crater = smoothstep(0.50, 0.53, cloud(on_moon * 1.7 + 3.0));
	c = mix(c, moon_color * mix(1.05, 0.84, crater), disc);
	float angle = atan(d.x, -d.z);
	float band = cloud(vec2(angle * 3.2, d.y * 13.0));
	float cover = smoothstep(0.02, 0.12, d.y) * (1.0 - smoothstep(0.34, 0.62, d.y));
	float cut = mix(0.80, 0.53, cover);
	float near_moon = exp(-away * 3.0);
	c = mix(c, mix(middle * 1.05, haze * 1.25, near_moon), smoothstep(cut, cut + 0.012, band) * 0.75);
	c = mix(c, mix(middle * 0.7, haze * 0.8, near_moon), smoothstep(cut + 0.07, cut + 0.082, band) * 0.8);
	COLOR = c;
}
