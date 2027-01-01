shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
// Halos des portails et des feux, tournés vers la caméra et dessinés en une fois.
// Données d'un halo : force de jour, force ajoutée la nuit, tremblement, décalage.

uniform float temps;
uniform float eclat;
varying float force;

void vertex() {
	float taille = length(MODEL_MATRIX[0].xyz);
	mat4 face = mat4(INV_VIEW_MATRIX[0] * taille, INV_VIEW_MATRIX[1] * taille, INV_VIEW_MATRIX[2] * taille, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	float vacille = 1.0 - INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.z * sin(temps * 9.0 + INSTANCE_CUSTOM.w * 1.9);
	force = (INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y * eclat) * vacille;
}

void fragment() {
	float proche = max(0.0, 1.0 - length(UV - 0.5) * 2.0);
	ALBEDO = COLOR.rgb;
	ALPHA = proche * proche * proche * force;
}
