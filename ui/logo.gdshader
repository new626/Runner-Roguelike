// Logo in zwei Schichten: erst glimmen die Risse, dann tritt der Stein hervor.
shader_type canvas_item;

uniform float crack : hint_range(0.0, 1.0) = 1.0;
uniform float stone : hint_range(0.0, 1.0) = 1.0;
uniform float stone_lift = 1.5;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float glow = smoothstep(0.10, 0.35, c.b - c.r);
	float breath = 1.05 + 0.15 * sin(TIME * 1.4);
	COLOR = vec4(c.rgb * mix(stone_lift, breath, glow), c.a * mix(stone, crack, glow));
}
