shader_type canvas_item;
// Tour pas encore débloquée : filter: grayscale(1); opacity: .64.

void fragment() {
	float gris = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(gris), COLOR.a * 0.64);
}
