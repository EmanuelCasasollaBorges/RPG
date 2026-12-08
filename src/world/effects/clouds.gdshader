shader_type canvas_item;
render_mode blend_mul, unshaded;
// Sombras de nuvens que atravessam a vila devagar.

uniform float amount : hint_range(0.0, 1.0) = 0.18;
uniform sampler2D cloud_noise : repeat_enable, filter_linear;

uniform float strength : hint_range(0.0, 1.0) = 1.0;

varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 pixel = floor(world_position / 2.0) * 2.0;
	float cloud = texture(cloud_noise, pixel / 1500.0 + vec2(TIME * 0.006, TIME * 0.003)).r;
	float shade = smoothstep(0.52, 0.62, cloud) * amount * strength;
	COLOR = vec4(mix(vec3(1.0), vec3(0.55, 0.66, 0.86), shade * 2.0), 1.0);
}
