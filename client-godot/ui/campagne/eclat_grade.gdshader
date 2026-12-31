shader_type canvas_item;

uniform float intensite : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 pixel = COLOR;
	float front = smoothstep(0.0, 0.25, intensite * 1.25 - (1.0 - UV.y));
	vec3 or_clair = mix(vec3(1.0, 0.64, 0.14), vec3(1.0, 0.98, 0.8), intensite);
	COLOR = vec4(mix(pixel.rgb, or_clair, front), pixel.a);
}
