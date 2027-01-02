shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled, specular_disabled;
// Sols et falaises. Ce nuanceur reste sans transparence : la carte graphique peut alors
// ignorer les surfaces cachées au lieu de les peindre pour rien.
#define TERRAIN
#include "res://ui/home/plateau/matiere.gdshaderinc"
