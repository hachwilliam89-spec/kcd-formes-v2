class_name CielPlateau
extends Control
## Calques dessinés au-dessus des unités (grains, brume, pluie, grêle) et coupés au
## bord du plateau, comme par le canvas du web.
##
## Aucun z_index ici : il ferait passer la météo par-dessus le cadre doré et les
## panneaux. L’ordre de l’arbre suffit, les combattants d’abord, le ciel, puis le cadre.


func _init() -> void:
	name = "CielPlateau"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
