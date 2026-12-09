shader_type canvas_item;
// Névoa baixa que corre devagar sobre o mapa. Pintada por pixel da arte, para combinar com o resto.

uniform sampler2D mist_noise : repeat_enable, filter_linear;
uniform vec4 mist_color : source_color = vec4(0.86, 0.88, 0.92, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.42;

varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 pixel = floor(world_position / 2.0) * 2.0;
	float near = texture(mist_noise, pixel / 900.0 + vec2(TIME * 0.010, TIME * 0.002)).r;
	float far = texture(mist_noise, pixel / 2200.0 - vec2(TIME * 0.004, -TIME * 0.003)).r;
	float veil = smoothstep(0.38, 0.78, near * 0.6 + far * 0.55);
	COLOR = vec4(mist_color.rgb, veil * amount);
}
