class_name PeuplementDuches
extends RefCounted
## Ce qui se dresse sur chaque duché : château, portail, gardien, tours, arbres et décor.
## Les dessins sont ceux du jeu. Une image absente laisse simplement sa place vide.

const MOTIFS: String = "res://visuals/hd2d/%s/"
const CATALOGUE: VisualCatalog = preload("res://visuals/visual_catalog.tres")
const PIXELS_PAR_CASE: float = 23.0
## La forteresse du jeu n’a qu’une planche d’hiver, nommée « snow ».
const PLANCHES_TOURS: Dictionary[String, String] = {"fourche": "snow"}
## Rangées de la planche : archers et mages de niveau 3, archers de niveau 2.
const RANGEES_TOURS: Array[int] = [2, 5, 1]
const TOURS: Array[Vector3i] = [Vector3i(56, 81, 0), Vector3i(89, 119, 1), Vector3i(127, 94, 2), Vector3i(17, 99, 1)]
const PORTAIL: Vector2 = Vector2(3, 5)
const CHATEAU: Vector2 = Vector2(8.6, 15.4)
const GARDIEN: Vector2 = Vector2(8.4, 6.6)
const ARBRES: Dictionary[String, int] = {"spring": 46, "desert": 24, "autumn": 48, "fourche": 56}
const ROCHERS: int = 14
const ESSAIS: int = 900
## Essences peintes de la plus haute à la plus basse, puis trois rochers.
const ESSENCES: int = 6
const FORMES_DE_ROCHER: int = 3
const LUMIERES: Array[String] = ["brazier", "fire", "beacon"]
## Motif, colonne et rangée, en cases.
const DECOR: Dictionary[String, Array] = {
	"spring": [["mill", 6.2, 5.6], ["lodge", 5.6, 12.2], ["lodge", 12.1, 6.2], ["fence", 4.4, 14.4], ["fence", 3, 14.4],
		["sheep", 3.2, 13.5], ["sheep", 4.6, 13.2], ["hen", 6.8, 12.9], ["well", 7.4, 11.4], ["stall", 5.2, 7.3],
		["hay", 3, 12.3], ["beacon", 9.6, 7.6], ["beacon", 4.7, 11.3], ["blossom", 2.4, 16.4], ["marker", 5.2, 10.9],
		["cart", 8.6, 7.4]],
	"desert": [["arch", 7.3, 7.2], ["sphinx", 5.4, 12.4], ["obelisk", 1.9, 8.2], ["obelisk", 5, 7.2], ["column", 9.6, 7.1],
		["column", 12.5, 15.4], ["frieze", 4, 14.6], ["ribs", 2.6, 16.4], ["brazier", 4.9, 11.2], ["brazier", 9.7, 11.3],
		["pots", 7, 11.6], ["banner", 1.8, 11.4], ["supplies", 3, 12.2], ["brazier", 1.8, 5.4], ["column", 2.2, 14.6]],
	"autumn": [["lodge", 6, 7.2], ["camp", 3.4, 13], ["camp", 5.8, 12.6], ["fire", 4.7, 13.7], ["stall", 8.3, 7.2],
		["garland", 6.6, 11.2], ["rack", 2.2, 11.6], ["logs", 2.6, 15.4], ["cart", 1.9, 8], ["supplies", 7.2, 11.8],
		["hay", 12.4, 15.6], ["banner", 12.6, 7.2], ["beacon", 4.9, 7.3], ["beacon", 9.7, 11.4], ["shed", 11, 7]],
	"fourche": [["shrine", 4.6, 12.8], ["chalet", 6.2, 7.2], ["chalet", 11.6, 6.8], ["statue", 1.8, 8], ["statue", 12.4, 15.2],
		["snowman", 7.3, 11.6], ["wellIce", 8.6, 7.3], ["crystal", 2.3, 13.8], ["crystal", 3, 15.6], ["brazier", 4.9, 7.1],
		["brazier", 9.7, 11.3], ["sled", 2.4, 11.4], ["logs", 6.8, 14.4], ["crystal", 12.3, 11.2], ["beacon", 4.9, 11.2]],
}


## Sprites d’une même planche, réunis en un seul maillage.
class Lot:
	var image: Texture2D
	## Colonnes et rangées de la planche, puis images jouées et vitesse.
	var grille: Vector2i
	var images: int
	var cadence: float
	var recoit_ombre: bool = true
	var surface: TerrainDuches.Surface = TerrainDuches.Surface.new()

	func _init(dessin: Texture2D, cadre: Vector2i, nombre: int, vitesse: float) -> void:
		image = dessin
		grille = Vector2i(dessin.get_size()) / cadre
		images = nombre
		cadence = vitesse

	func dresser(pied: Vector3, taille: Vector2, case: Vector2i = Vector2i.ZERO, retourne: bool = false) -> void:
		var demi: Vector3 = Vector3(taille.x * 0.5, 0, 0)
		var haut: Vector3 = Vector3(0, taille.y, 0)
		var gauche: float = (case.x + (1.0 if retourne else 0.0)) / grille.x
		var droite: float = (case.x + (0.0 if retourne else 1.0)) / grille.x
		var sommet: float = float(case.y) / grille.y
		var bas: float = (case.y + 1.0) / grille.y
		surface.ajouter([pied - demi, pied + demi, pied + demi + haut, pied - demi + haut],
			[Vector2(gauche, bas), Vector2(droite, bas), Vector2(droite, sommet), Vector2(gauche, sommet)],
			Vector3(0, 0.6, 0.8), [1.0, 1.0, 1.0, 1.0])


var lots: Array[Lot] = []
## Pied de chaque arbre, en cases.
var arbres: Array[Vector2] = []
## Place et taille des feux, pour leur halo.
var feux: Array[Vector4] = []

var _duche: int
var _saison: String
var _occupes: Array[Vector2] = [PORTAIL, Vector2(8.5, 14.8), Vector2(8.4, 6.3)]


func _init(duche: int) -> void:
	_duche = duche
	_saison = TerrainDuches.SAISONS[duche]
	_planter_decor()
	_boiser()
	_dresser_tours()
	_dresser_portail()
	_dresser_chateau()
	_dresser_gardien()


func _planter_decor() -> void:
	var par_motif: Dictionary[String, Lot] = {}
	for motif: Array in DECOR[_saison]:
		var nom: String = motif[0]
		var case: Vector2 = Vector2(float(motif[1]), float(motif[2]))
		_occupes.append(case)
		if not par_motif.has(nom):
			par_motif[nom] = _ajouter_motif(nom)
		var lot: Lot = par_motif[nom]
		if lot == null:
			continue
		var taille: Vector2 = Vector2(lot.image.get_width() / 16.0, lot.image.get_height()) / PIXELS_PAR_CASE
		var pied: Vector3 = TerrainDuches.vers_monde(_duche, case)
		lot.dresser(pied - Vector3(0, 0.04, 0), taille, Vector2i.ZERO, int(case.x * 7.0) % 2 == 1 and nom != "sphinx")
		if nom in LUMIERES:
			feux.append(Vector4(pied.x, pied.y + taille.y * 0.68, pied.z + 0.12, 3.4 if nom == "fire" else 2.3))


func _ajouter_motif(nom: String) -> Lot:
	var image: Texture2D = TextureCache.get_texture(MOTIFS % _saison + nom + ".png")
	if image == null:
		return null
	return _ajouter(image, Vector2i(int(image.get_width() / 16.0), image.get_height()), 16, 9.0)


func _boiser() -> void:
	var hasard: RandomNumberGenerator = RandomNumberGenerator.new()
	hasard.seed = 71 + _duche * 131
	arbres = _semer(hasard, "essence-%d.png", ESSENCES, ARBRES[_saison])
	_semer(hasard, "rocher-%d.png", FORMES_DE_ROCHER, ROCHERS)


## Disperse les dessins d’une famille et rend la place de chacun.
func _semer(hasard: RandomNumberGenerator, nom: String, formes: int, nombre: int) -> Array[Vector2]:
	var places: Array[Vector2] = []
	var lots_semes: Array[Lot] = []
	for index: int in formes:
		var lot: Lot = _ajouter(TextureCache.get_texture(MOTIFS % _saison + nom % index), Vector2i.ZERO, 1, 0.0)
		if lot != null:
			lots_semes.append(lot)
	if lots_semes.is_empty():
		return places
	for essai: int in ESSAIS:
		if places.size() == nombre:
			break
		var case: Vector2 = Vector2(hasard.randf_range(0.6, 13.4), hasard.randf_range(0.8, 17.2))
		var lot: Lot = lots_semes[hasard.randi() % lots_semes.size()]
		var taille: Vector2 = Vector2(lot.image.get_size()) / PIXELS_PAR_CASE * hasard.randf_range(0.62, 0.8)
		if not _peut_pousser(case, taille):
			continue
		_occupes.append(case)
		places.append(case)
		lot.dresser(TerrainDuches.vers_monde(_duche, case) - Vector3(0, 0.05, 0), taille, Vector2i.ZERO, hasard.randf() < 0.5)
	return places


## Rien devant la route, le portail ni le château : on doit voir les troupes avancer.
func _peut_pousser(case: Vector2, taille: Vector2) -> bool:
	var relief: ReliefDuche = TerrainDuches.relief(_duche)
	if relief.distance_a_la_riviere(case) < ReliefDuche.DEMI_RIVIERE + 0.35 + taille.x * 0.15:
		return false
	# Un pied au bord d’une falaise pendrait dans le vide.
	var sol: float = relief.hauteur_en(case)
	if sol <= 0.0:
		return false
	for ecart: Vector2 in [Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0, 0.3)]:
		if not is_equal_approx(relief.hauteur_en(case + ecart), sol):
			return false
	var emprise: Rect2 = Rect2(case.x - taille.x * 0.42, case.y - taille.y * 0.8, taille.x * 0.84, taille.y * 0.8 + 0.1)
	for troncon: Rect2 in TerrainDuches.ROUTE:
		if troncon.intersects(emprise):
			return false
	for zone: Rect2 in [Rect2(4.2, 12.2, 8.6, 6), Rect2(0, 4.8, 5.4, 3.4)]:
		if zone.has_point(case):
			return false
	var ecart_mini: float = clampf(taille.x * 0.42, 0.75, 1.25)
	return not _occupes.any(func(autre: Vector2) -> bool: return ((autre - case) * Vector2(1, 0.8)).length() < ecart_mini)


func _dresser_tours() -> void:
	var planche: String = PLANCHES_TOURS.get(_saison, _saison)
	var lot: Lot = _ajouter(TextureCache.get_texture("res://assets/fortifications/%s.png" % planche), Vector2i(40, 64), 12, 8.0)
	if lot == null:
		return
	for tour: Vector3i in TOURS:
		lot.dresser(TerrainDuches.vers_monde(_duche, Vector2(tour.x, tour.y) / 10.0), Vector2(1.45, 2.32),
			Vector2i(0, RANGEES_TOURS[tour.z]))


func _dresser_portail() -> void:
	var lot: Lot = _ajouter(TextureCache.get_texture(MOTIFS % _saison + "portail.png"), Vector2i(144, 176), 32, 14.0)
	_dresser_seul(lot, PORTAIL, 0.1, Vector2(4.1, 5.0))


func _dresser_chateau() -> void:
	var image: Texture2D = TextureCache.get_texture("res://assets/baked/%s/textures/duchy-%s.png" % [_saison, _saison])
	_dresser_seul(_ajouter(image, Vector2i(144, 176), 12, 8.0), CHATEAU, 0.12, Vector2(5.9, 7.2))


func _dresser_gardien() -> void:
	_dresser_seul(ajouter_marcheur("BOSS_WARLORD"), GARDIEN, 0.25, Vector2(4.1, 4.1))


## Planche d’un ennemi, animée comme sur le plateau de jeu. Nulle si le visuel manque.
func ajouter_marcheur(type: String) -> Lot:
	var visuel: EnemyVisual = CATALOGUE.combattant(type, "", _saison)
	if visuel == null:
		return null
	return _ajouter(visuel.texture(), visuel.frame_size, visuel.walk_frames.y - visuel.walk_frames.x + 1, visuel.walk_fps)


func _dresser_seul(lot: Lot, case: Vector2, enfonce: float, taille: Vector2) -> void:
	if lot == null:
		return
	lot.recoit_ombre = false
	lot.dresser(TerrainDuches.vers_monde(_duche, case) - Vector3(0, enfonce, 0), taille)


## Un cadre nul prend l’image entière.
func _ajouter(image: Texture2D, cadre: Vector2i, images: int, cadence: float) -> Lot:
	if image == null:
		return null
	var lot: Lot = Lot.new(image, cadre if cadre != Vector2i.ZERO else Vector2i(image.get_size()), images, cadence)
	lots.append(lot)
	return lot
