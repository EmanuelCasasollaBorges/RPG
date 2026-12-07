shader_type canvas_item;
// Contorno de um pixel em volta do personagem já montado, sem invadir o quadro vizinho.

const float FRAME_SIZE = 64.0;

uniform vec4 outline_color : source_color = vec4(0.106, 0.102, 0.173, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5;
	vec2 frame = floor(pixel / FRAME_SIZE);
	vec4 color = texture(TEXTURE, UV);
	if (color.a < 0.5) {
		bool is_edge = false;
		for (int i = 0; i < 4; i++) {
			float side = i < 2 ? 1.0 : -1.0;
			vec2 neighbor = pixel + (i % 2 == 0 ? vec2(side, 0.0) : vec2(0.0, side));
			bool is_same_frame = floor(neighbor / FRAME_SIZE) == frame;
			float alpha = texture(TEXTURE, neighbor * TEXTURE_PIXEL_SIZE).a;
			is_edge = is_edge || (is_same_frame && alpha > 0.5);
		}
		color = is_edge ? outline_color : vec4(0.0);
	}
	COLOR = color * tint;
}
