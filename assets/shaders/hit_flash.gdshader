shader_type canvas_item;
// Hit flash: lerp pixels toward pure white (keep alpha). No Light2D.

uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	vec3 lit = mix(base.rgb, vec3(1.0), flash);
	COLOR = vec4(lit, base.a);
}
