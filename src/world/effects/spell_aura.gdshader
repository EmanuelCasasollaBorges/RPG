shader_type canvas_item;
render_mode unshaded;
// Desenha a presença de uma magia em volta de alguém, em um quadro vazio: um anel no chão ou uma bolha.

uniform vec4 tint : source_color = vec4(1.0);
uniform bool is_bubble = false;
// Pixels do desenho, para as bordas combinarem com o resto da arte.
uniform vec2 pixels = vec2(48.0, 24.0);

void fragment() {
	vec2 point = (floor(UV * pixels) + 0.5) / pixels * 2.0 - 1.0;
	float radius = length(point);
	float angle = atan(point.y, point.x);
	float alpha;
	if (is_bubble) {
		float edge = smoothstep(0.62, 0.95, radius) * step(radius, 0.98);
		float shine = smoothstep(0.35, 0.0, distance(point, vec2(-0.4, -0.55)));
		float wave = 0.5 + 0.5 * sin(point.y * 9.0 - TIME * 3.0);
		alpha = edge * (0.5 + 0.25 * wave) + shine * 0.5 * step(radius, 0.98) + 0.07 * step(radius, 0.98);
	} else {
		float ring = smoothstep(0.7, 0.84, radius) * step(radius, 0.97);
		float dashes = step(0.25, fract(angle / TAU * 8.0 + TIME * 0.18));
		float glow = smoothstep(1.0, 0.2, radius) * 0.22;
		alpha = ring * dashes * 0.85 + glow;
	}
	alpha *= 0.85 + 0.15 * sin(TIME * 2.6);
	COLOR = vec4(tint.rgb, alpha * tint.a * COLOR.a);
}
