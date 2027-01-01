class_name CalquePlateau
extends Control
## Calque coupé au bord du plateau, comme par le canvas du web : grains, pluie et
## grêle au-dessus des unités (BattleView.ciel), brume au sol (SeasonView).
##
## Aucun z_index ici : il ferait passer la météo par-dessus le cadre doré et les
## panneaux. L’ordre de l’arbre suffit, la brume, les combattants, le ciel, puis le cadre.


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
