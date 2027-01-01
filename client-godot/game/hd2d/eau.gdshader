shader_type spatial;
// Eau du lac : le fond peint par le web, des reflets en gros pixels et un peu d'éclat.

uniform sampler2D motif : source_color, filter_nearest, repeat_enable;
const float PIXELS_PAR_CASE = 20.0;

varying vec3 lieu;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Le temps avance par paliers, comme les autres animations en pixel art.
	float temps = floor(TIME * 6.0) / 6.0;
	vec2 pixel = floor(lieu.xz * PIXELS_PAR_CASE) / PIXELS_PAR_CASE;
	float vague = sin(pixel.y * 9.0 + sin(pixel.x * 2.3 + temps * 0.5) * 1.6 + temps * 0.9)
		* sin(pixel.x * 3.1 - temps * 0.6 + pixel.y * 1.7);
	vec3 fond = texture(motif, UV).rgb;
	float reflet = step(0.72, vague);
	float creux = step(vague, -0.72);
	ALBEDO = mix(fond, vec3(0.16, 0.42, 0.52), reflet * 0.6) * (1.0 - creux * 0.18);
	EMISSION = vec3(0.35, 0.62, 0.66) * step(0.9, vague) * 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
