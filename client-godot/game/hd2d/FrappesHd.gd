class_name FrappesHd
extends ToileHd
## Coups des ennemis en 2D HD : ceux du plateau 2D (EffetsSiege), tracés face à la caméra.
## Chaque coup garde le repère du plateau, en pixels, centré sur sa cible. Un pixel y mesure
## autant qu’un pixel de planche, donc les coups ont la même taille que dans le jeu.

## Centre d’une tour au-dessus de son pied, en pixels du plateau.
const CENTRE_TOUR: float = 19.0
const PIXEL: float = 1.0 / Grid.CELL_SIZE


class Troupes extends FrappesTroupes:
	var toile: FrappesHd

	func carre(centre: Vector2, taille: float, couleur: Color) -> void:
		toile.carre(centre, taille, couleur)

	func bande(debut: float, fin: float, y: float, couleur: Color) -> void:
		toile.bande(debut, fin, y, couleur)


class Gardiens extends FrappesGardiens:
	var toile: FrappesHd

	func carre(centre: Vector2, taille: float, couleur: Color) -> void:
		toile.carre(centre, taille, couleur)


var _siege: EffetsSiege
## Cible du coup en cours : sur le plateau, puis dans le repère de la toile.
var _ancre: Vector2
var _cible: Vector3


func _init() -> void:
	super()
	var troupes: Troupes = Troupes.new()
	troupes.toile = self
	var gardiens: Gardiens = Gardiens.new()
	gardiens.toile = self
	_siege = EffetsSiege.new(null, troupes, gardiens)


func preparer(saison: int) -> void:
	_siege.saison = saison


## Prend pour repère la tour visée, dont le pied est en `pied` dans le monde.
func viser(trace: TraceSiege, pied: Vector3) -> void:
	_ancre = Grid.grid_to_local(trace.cible)
	_cible = basis.inverse() * pied + Vector3(0, CENTRE_TOUR * PIXEL, 0)


## Point du monde, vu par la caméra dans le repère du coup en cours.
func projeter(lieu: Vector3, oeil: Vector3) -> Vector2:
	var depart: Vector3 = basis.inverse() * lieu
	var regard: Vector3 = basis.inverse() * oeil
	var part: float = (regard.z - _cible.z) / (regard.z - depart.z)
	var point: Vector3 = regard + (depart - regard) * part - _cible
	return _ancre + Vector2(point.x, -point.y) / PIXEL


func frapper(trace: TraceSiege, visuel: EnemyVisual, pose: float, depart: Vector2, gauche: bool, direction: Vector2) -> void:
	_siege.frapper(trace, visuel.variante, pose, depart, GesteEnnemi.echelle(visuel), gauche, direction)


func carre(centre: Vector2, taille: float, couleur: Color) -> void:
	var coin: Vector2 = Vector2(PinceauSiege.arrondi(centre.x - taille * 0.5), PinceauSiege.arrondi(centre.y - taille * 0.5))
	_rectangle(coin, Vector2(taille, taille), couleur)


func bande(debut: float, fin: float, y: float, couleur: Color) -> void:
	_rectangle(Vector2(debut, y), Vector2(fin - debut + 1, 1), couleur)


func _rectangle(coin: Vector2, taille: Vector2, couleur: Color) -> void:
	var centre: Vector2 = (coin + taille * 0.5 - _ancre) * PIXEL
	poser(_cible + Vector3(centre.x, -centre.y, 0), taille * PIXEL, couleur)
