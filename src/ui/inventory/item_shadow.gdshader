shader_type canvas_item;
// Só a silhueta do desenho, de uma cor.

uniform vec4 tint : source_color = vec4(0.2, 0.12, 0.07, 0.22);

void fragment() {
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);
}
