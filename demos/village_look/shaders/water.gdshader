shader_type canvas_item;
// Água em três tons, com manchas e reflexos que deslizam. Tudo é calculado por
// pixel da arte e em passos de tempo, para se mover como uma animação de sprites.

uniform vec4 deep_color : source_color = vec4(0.196, 0.518, 0.592, 1.0);
uniform vec4 base_color : source_color = vec4(0.278, 0.671, 0.663, 1.0);
uniform vec4 glint_color : source_color = vec4(0.608, 0.878, 0.812, 1.0);
uniform float steps_per_second = 8.0;

varying vec2 world_position;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 part = fract(point);
	part = part * part * (3.0 - 2.0 * part);
	float top = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x);
	float bottom = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), part.x);
	return mix(top, bottom, part.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 pixel = floor(world_position);
	float time = floor(TIME * steps_per_second) / steps_per_second;
	float current = noise(pixel * vec2(0.012, 0.028) + vec2(time * 0.10, -time * 0.16));
	float ripple = noise(pixel * vec2(0.045, 0.16) + vec2(current * 3.0, -time * 0.55));
	vec4 color = mix(base_color, deep_color, step(0.56, current) * 0.55);
	color = mix(color, glint_color, step(0.84, ripple) * 0.75);
	COLOR = vec4(color.rgb, 1.0) * COLOR;
}
