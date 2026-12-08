shader_type canvas_item;
render_mode unshaded;
// Uma camada da folha do personagem. Nas camadas tingidas, cada pixel guarda o número de um
// tom, de 0 a 5, e a cor vem de uma linha da paleta.

const float FRAME_SIZE = 64.0;
// Última linha do quadro em que algo toca o chão.
const float GROUND_LINE = 62.0;

uniform sampler2D palette : filter_nearest;
// Linha da paleta. Se for negativa, a camada mantém as próprias cores.
uniform int palette_row = -1;
// Quantos pixels a camada desce, nas raças mais baixas.
uniform float drop = 0.0;
// Coluna em que o personagem já está deitado. Dali em diante, a altura da raça não importa.
uniform float flat_column = 1000.0;

void fragment() {
	float line = mod(floor(UV.y / TEXTURE_PIXEL_SIZE.y), FRAME_SIZE);
	float column = floor(UV.x / TEXTURE_PIXEL_SIZE.x / FRAME_SIZE);
	float shift = column < flat_column ? drop : 0.0;
	vec4 color = texture(TEXTURE, UV - vec2(0.0, shift * TEXTURE_PIXEL_SIZE.y));
	if (line < shift || (shift > 0.0 && line > GROUND_LINE)) {
		color.a = 0.0;
	}
	if (palette_row >= 0) {
		color.rgb = texelFetch(palette, ivec2(int(round(color.r * 5.0)), palette_row), 0).rgb;
	}
	COLOR = color;
}
