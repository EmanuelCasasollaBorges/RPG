shader_type canvas_item;
render_mode unshaded;
// Sombra no chão: usa só a forma do sprite, na cor do `self_modulate`.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * step(0.9, texture(TEXTURE, UV).a));
}
