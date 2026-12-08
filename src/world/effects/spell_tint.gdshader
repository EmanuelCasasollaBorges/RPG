shader_type canvas_item;
render_mode unshaded;
// Pinta um desenho com a cor da magia: o escuro fica profundo, o meio ganha a cor e o claro continua
// branco. Sem sombra, para a luz da magia aparecer no escuro.

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float light = max(pixel.r, max(pixel.g, pixel.b));
	float white = min(pixel.r, min(pixel.g, pixel.b));
	vec3 color = tint.rgb * mix(0.35, 1.15, light);
	COLOR = vec4(mix(color, vec3(1.0), smoothstep(0.55, 1.0, white)), pixel.a * COLOR.a);
}
