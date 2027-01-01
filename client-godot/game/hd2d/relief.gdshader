shader_type spatial;

uniform sampler2D motif : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec2 taille = vec2(textureSize(motif, 0));
	vec2 point = UV * taille;
	vec2 joint = floor(point + 0.5);
	vec2 net = joint + clamp((point - joint) / max(fwidth(point), vec2(0.0001)), -0.5, 0.5);
	ALBEDO = textureGrad(motif, net / taille, dFdx(UV), dFdy(UV)).rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
