shader_type canvas_item;
// Le fanion pend à sa barre : son haut reste fixe, son bas se balance.

uniform float ampleur = 0.035;
uniform float phase = 0.0;

void vertex() {
	float vent = sin(TIME * 1.5 + phase) + 0.4 * sin(TIME * 3.7 + phase * 2.0);
	VERTEX.x += vent * ampleur * max(VERTEX.y, 0.0);
}
