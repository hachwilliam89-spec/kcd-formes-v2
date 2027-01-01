class_name MarqueBrume
extends RefCounted
## Pictogramme des tours dans la brume (drawFogMark du web) : la nappe passe sous
## les unités, c’est lui qui annonce la portée réduite.

## Trois filets cyan dans une broche sombre, lisibles aussi sur une parcelle blanche.
const TRAITS: Array[Array] = [
	[Rect2(2, 0, 9, 12), Color("101729")], [Rect2(0, 2, 13, 8), Color("101729")],
	[Rect2(1, 2, 11, 8), Color("477091")],
	[Rect2(4, 2, 7, 2), Color("d0ffff")], [Rect2(2, 5, 7, 2), Color("d0ffff")], [Rect2(4, 8, 7, 2), Color("d0ffff")],
]
## Coin bas droit de la case, sur le socle.
const PLACE: Vector2 = Vector2(26, 26)


static func dessiner(surface: CanvasItem, cellule: Vector2i) -> void:
	var coin: Vector2 = Grid.cell_origin(cellule) + PLACE
	for trait_brume: Array in TRAITS:
		var forme: Rect2 = trait_brume[0]
		surface.draw_rect(Rect2(coin + forme.position, forme.size), trait_brume[1] as Color)
