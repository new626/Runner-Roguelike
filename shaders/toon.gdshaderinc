// Gemeinsamer Anime-Look: zwei Lichtstufen, gefärbter Schatten, Rim Light, Leuchten.
#include "world_bend.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap, hint_default_black;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 shade : source_color = vec3(0.50, 0.47, 0.72);
uniform float threshold = 0.48; // höher = mehr Schatten
uniform float softness = 0.025;
uniform float normal_flatten = 0.0; // fürs Gesicht: Normalen beruhigen, keine Schattenflecken
uniform float cast_shadow = 1.0; // 0: Gesicht nimmt keine Schlagschatten an
uniform float glow = 2.2;
uniform vec3 rim_color : source_color = vec3(0.45, 0.75, 1.0);
uniform float rim = 0.5;

varying vec3 forward;
varying vec3 flat_at;

void vertex() {
	forward = (MODELVIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
	flat_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bend_vertex(VERTEX, NORMAL, MODEL_MATRIX, IN_SHADOW_PASS);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo;
	ALBEDO = tex.rgb;
#ifdef BLEND
	ALPHA = tex.a;
#else
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
	vec3 n = normalize(NORMAL);
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float up = 0.55 + 0.45 * (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	EMISSION = texture(glow_tex, UV).rgb * glow + rim_color * tex.rgb * rim * smoothstep(0.62, 0.70, edge) * up;
	NORMAL = normalize(mix(n, normalize(forward), normal_flatten));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float half_lambert = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float lit = smoothstep(threshold - softness, threshold + softness, half_lambert);
	vec3 c = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += c * mix(shade, vec3(1.0), lit * mix(1.0, smoothstep(0.3, 0.6, bend_shadow(ATTENUATION, flat_at)), cast_shadow));
	} else {
		DIFFUSE_LIGHT += c * lit * ATTENUATION;
	}
}
