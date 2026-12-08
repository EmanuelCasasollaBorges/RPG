shader_type spatial;
render_mode unshaded, cull_back;
// Cada face recebe um só tom, entre poucos, como no resto da arte do jogo.

uniform vec3 dark : source_color;
uniform vec3 base : source_color;
uniform vec3 light : source_color;

varying flat vec3 face_color;

void vertex() {
	vec3 normal = normalize((MODELVIEW_NORMAL_MATRIX * NORMAL).xyz);
	float shade = dot(normal, normalize(vec3(-0.45, 0.75, 0.6)));
	if (shade > 0.82) {
		face_color = light;
	} else if (shade > 0.52) {
		face_color = mix(base, light, 0.4);
	} else if (shade > 0.2) {
		face_color = base;
	} else if (shade > -0.15) {
		face_color = mix(base, dark, 0.5);
	} else {
		face_color = dark;
	}
}

void fragment() {
	ALBEDO = face_color;
}
