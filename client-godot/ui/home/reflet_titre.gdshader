shader_type canvas_item;

// Le masque alpha du titre limite le reflet aux lettres, comme dans kingdom.css.
uniform float position_reflet = -0.5;

void fragment() {
	vec4 titre = COLOR;
	float axe = UV.x + (UV.y - 0.5) * 0.13;
	float ecart = axe - position_reflet;
	float lumiere = smoothstep(-0.15, 0.0, ecart) * (1.0 - smoothstep(0.0, 0.15, ecart));
	vec3 dore = mix(vec3(1.0, 0.96, 0.72), vec3(1.0, 0.99, 0.87), lumiere);
	COLOR = vec4(mix(titre.rgb, dore, lumiere * 0.88), titre.a);
}
