shader_type canvas_item;
// Vento: inclina o alto da planta em pixels inteiros, com a base parada.

uniform float strength = 2.0;
uniform float speed = 1.6;

varying flat float phase;
varying vec4 tint;

void vertex() {
	vec2 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	phase = origin.x * 0.021 + origin.y * 0.013;
	tint = COLOR;
}

void fragment() {
	float height = 1.0 - UV.y;
	float wind = sin(TIME * speed + phase) + 0.4 * sin(TIME * speed * 2.3 + phase * 1.7);
	float shift = round(wind * strength * height);
	COLOR = texture(TEXTURE, UV + vec2(shift * TEXTURE_PIXEL_SIZE.x, 0.0)) * tint;
}
