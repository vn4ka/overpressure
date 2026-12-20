shader_type canvas_item;
// Full-screen vignette: red damage flash / low-health pulse / dash edge tint.

uniform float damage = 0.0;   // 0..1 hit flash
uniform float low_hp = 0.0;   // 0..1 persistent low-health vignette
uniform vec4 color : source_color = vec4(0.85, 0.06, 0.03, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv * vec2(1.0, 0.82));
	float edge = smoothstep(0.32, 0.78, d);
	float pulse = 0.82 + 0.18 * sin(TIME * 6.5);
	float a = edge * clamp(damage * 0.85 + low_hp * 0.55 * pulse, 0.0, 1.0);
	COLOR = vec4(color.rgb, a);
}
