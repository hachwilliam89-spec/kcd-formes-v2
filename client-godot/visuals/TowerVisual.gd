class_name TowerVisual
extends Resource
## Les tours animées utilisent les fortifications du web. Le mur a une image fixe.
@export var type: String = ""
## Largeur affichée, en cases (la hauteur suit les proportions).
@export var width_cells: float = 0.9
@export var base_path: String = ""
## Image centrée sur la case et tournée face aux assaillants (Mur) au lieu d'être posée au pied.
@export var centered_on_road: bool = false

@export var duree_tir: float = 0.195

@export_group("Forme de repli")
@export var color: Color = Color.WHITE
@export var short_label: String = ""


func base_texture() -> Texture2D:
	return TextureCache.get_texture(base_path)
