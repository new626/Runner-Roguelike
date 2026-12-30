// Fließender Nebel: Schwaden am Boden und Nebelfälle über Mauerkanten. Fackeln und Mond färben ihn ein.
// Netze von levels/burg/burg_mist.gd: UV sind Meter (quer, in Fließrichtung), UV2 läuft von 0 bis 1 über die Fläche.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled;
#include "world_bend.gdshaderinc"
#include "castle_fog.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(0.50, 0.57, 0.74);
uniform float density = 0.5;
uniform vec2 stretch = vec2(0.09, 0.09); // Muster je Meter
uniform float speed = 0.8; // Meter je Sekunde
uniform float fall : hint_range(0.0, 1.0) = 0.0;
uniform float offset = 0.0;
uniform float reach = 400.0; // Meter bis zur Figur, nach denen er ausläuft
uniform float softness = 0.8; // Meter, auf denen der Nebel vor Wänden ausläuft
varying vec3 world;

void vertex() {
	float wave = texture(noise_tex, UV * 0.05 - vec2(offset, TIME * 0.05)).r - 0.5;
	VERTEX += NORMAL * wave * fall * min(UV.y * 0.25, 1.6);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bend_vertex(VERTEX, NORMAL, MODEL_MATRIX, IN_SHADOW_PASS);
}

void fragment() {
	vec2 uv = UV * stretch + offset;
	float run = TIME * speed * stretch.y;
	float slow = texture(noise_tex, uv * 0.6 - vec2(run * 0.10, run * 0.45)).r;
	float n = texture(noise_tex, uv + (slow - 0.5) * 0.22 - vec2(0.0, run)).r * 0.6 + slow * 0.4;
	float shape = smoothstep(0.34, 0.66, n);
	// Zu den Rändern hin auslaufen, Nebelfälle franst es unten aus.
	vec2 edge = smoothstep(vec2(0.0), mix(vec2(0.12), vec2(0.14, 0.06), fall), UV2)
			* smoothstep(vec2(0.0), mix(vec2(0.12), vec2(0.14, 0.75), fall), 1.0 - UV2);
	float a = shape * edge.x * edge.y * density;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	a *= clamp((VERTEX.z - behind.z / behind.w) / softness, 0.0, 1.0);
	a *= smoothstep(0.6, 3.0, -VERTEX.z);
	// Die Figur schiebt den Bodennebel beiseite (bend_center steht an ihren Füßen).
	a *= mix(mix(0.15, 1.0, smoothstep(0.4, 2.6, distance(world.xz, bend_center.xz))), 1.0, fall);
	a *= 1.0 - smoothstep(reach * 0.4, reach, distance(world.xz, bend_center.xz));
	ALBEDO = color;
	EMISSION = color * mix(0.20, mix(0.40, 0.62, fall), shape * shape);
	ALPHA = a;
	ROUGHNESS = 1.0;
	FOG = castle_fog(length(VERTEX), 0.0) * vec4(1.0, 1.0, 1.0, 0.7);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.45 : 0.8);
}
