shader_type canvas_item;
render_mode unshaded;
// Sombra projetada: aproveita só a forma do sprite. A cor e a transparência ficam
// no grupo que reúne todas as sombras, para que não escureçam ao se cruzar.

void fragment() {
	COLOR = vec4(1.0, 1.0, 1.0, step(0.9, texture(TEXTURE, UV).a));
}
