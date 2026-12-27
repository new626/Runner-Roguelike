// Gebogene Welt: ab bend_start Metern um die Figur steigt alles wie in einem Halo-Ring hoch (bend > 0) oder fällt ab (bend < 0).
// bend ist 1 / Radius. Gesetzt von levels/world_bend.gd, dort steht dieselbe Rechnung für Lichter. Die Kollision bleibt flach.
global uniform vec3 bend_center;
global uniform float bend;
global uniform float bend_start;

// Dreht Höhe und Entfernung um angle.
vec3 bend_turn(vec3 v, vec2 out_dir, float angle) {
	float along = dot(v.xz, out_dir);
	vec2 aside = v.xz - out_dir * along;
	return vec3(0.0, sin(angle) * along + cos(angle) * v.y, 0.0)
			+ vec3(out_dir.x, 0.0, out_dir.y) * (cos(angle) * along - sin(angle) * v.y) + vec3(aside.x, 0.0, aside.y);
}

float bend_angle(float dist) {
	return min((dist - bend_start) * abs(bend), 1.9) * sign(bend);
}

vec3 bend_point(vec3 p) {
	vec2 away = p.xz - bend_center.xz;
	float dist = length(away);
	if (abs(bend) < 0.00001 || dist <= bend_start) {
		return p;
	}
	float radius = 1.0 / bend;
	float angle = bend_angle(dist);
	float inner = radius - (p.y - bend_center.y);
	vec2 flat_pos = bend_center.xz + away / dist * (bend_start + inner * sin(angle));
	return vec3(flat_pos.x, bend_center.y + radius - inner * cos(angle), flat_pos.y);
}

vec3 bend_normal(vec3 p, vec3 n) {
	vec2 away = p.xz - bend_center.xz;
	float dist = length(away);
	if (abs(bend) < 0.00001 || dist <= bend_start) {
		return n;
	}
	return bend_turn(n, away / dist, bend_angle(dist));
}

// Für vertex() mit Modellkoordinaten.
void bend_vertex(inout vec3 vertex, inout vec3 normal, mat4 model, bool in_shadow_pass) {
	vec3 p = (model * vec4(vertex, 1.0)).xyz;
	if (in_shadow_pass || abs(bend) < 0.00001 || distance(p.xz, bend_center.xz) <= bend_start) {
		return;
	}
	mat4 back = inverse(model);
	vec3 n = normalize(transpose(mat3(back)) * normal);
	vertex = (back * vec4(bend_point(p), 1.0)).xyz;
	normal = normalize(transpose(mat3(model)) * bend_normal(p, n));
}

// Der Mondschatten wird flach gerechnet, sonst wandern die Schatten gebogener Türme beim Laufen über den nahen Boden.
// Wo die Biegung beginnt, blendet er deshalb aus.
float bend_shadow(float shadow, vec3 light_at) {
	float far = smoothstep(bend_start, bend_start + 14.0, distance(light_at.xz, bend_center.xz));
	return mix(shadow, 1.0, far * step(0.00001, abs(bend)));
}

// Höhe eines gebogenen Punkts in der flachen Welt.
float flat_height(vec3 p) {
	float dist = distance(p.xz, bend_center.xz);
	if (abs(bend) < 0.00001 || dist <= bend_start) {
		return p.y;
	}
	float radius = 1.0 / bend;
	float inner = length(vec2(dist - bend_start, bend_center.y + radius - p.y));
	return bend_center.y + radius - inner * sign(bend);
}
