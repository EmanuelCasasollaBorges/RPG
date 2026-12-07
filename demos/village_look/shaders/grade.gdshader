shader_type canvas_item;
// Acabamento da imagem inteira: saturação, contraste, tom e vinheta.

uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec3 color = texture(TEXTURE, UV).rgb;
	float gray = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(vec3(gray), color, saturation);
	color = (color - 0.5) * contrast + 0.5;
	float edge = smoothstep(0.45, 0.95, length((UV - 0.5) * vec2(1.15, 1.0)) * 1.25);
	color *= tint * (1.0 - edge * vignette);
	COLOR = vec4(color, 1.0);
}
