class_name Reliques
extends Resource
## Même illustration de repli que RewardIcon.tsx pour un nouveau type serveur.

@export var illustrations: Dictionary[String, String] = {}
@export_file("*.png") var par_defaut: String


func texture(type: String) -> Texture2D:
	return TextureCache.get_texture(illustrations.get(type, par_defaut))
