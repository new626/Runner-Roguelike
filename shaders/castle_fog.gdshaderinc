// Nebel der Burg: Dunst mit der Entfernung und dichter Bodennebel. Der Nebel der Umgebung kennt die gebogene Welt nicht.
// Farbe und Entfernung wie im Environment von levels/burg/burg.tscn, das die Figuren weiter benutzen.
const vec3 FOG_COLOR = vec3(0.119, 0.163, 0.285); // Color(0.38, 0.44, 0.57), linear

vec4 castle_fog(float distance_to_camera, float height) {
	float haze = pow(smoothstep(14.0, 260.0, distance_to_camera), 0.8);
	float mist = 1.0 - exp(min(0.0, (height + 9.0) * 0.16));
	return vec4(FOG_COLOR, max(haze, mist));
}
