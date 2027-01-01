class_name LevitationChevalier
extends RefCounted
## Lévitation du Chevalier noir : ombre, anneau et particules magiques au sol,
## d’après hoverKnight (GameScene.ts) et levitation (siege.ts). Aucun effet sur le jeu.

const PERIODE: float = 1.76
const HAUTEUR_MOYENNE: float = 12.0
const AMPLITUDE: float = 4.0
const VARIATION_OMBRE: float = 0.19
## Écart entre le centre affiché de l’ennemi et ses pieds, en pixels du plateau.
const DECALAGE_SOL: float = 8.0

const HALO_OMBRE: Color = Color("231832", 0.56)
const COEUR_OMBRE: Color = Color("351b62", 0.68)
const ANNEAU: Color = Color("9256eb", 0.88)
const ECLAT: Color = Color("f6daff", 0.95)
const TRAINEE: Color = Color("b484ff")

const PARTICULES: int = 6
const RAYON_ORBITE: Vector2 = Vector2(14, 4)
const VITESSE_ORBITE: float = 2.0
const DUREE_MONTEE: float = 0.97
const COTES_ANNEAU: int = 32


## Instant propre à un chevalier : sans ce décalage, toute la vague monterait d’un bloc.
static func instant(temps: float, id: String) -> float:
	if MouvementReduit.actif:
		return 0.0
	# Les empreintes de deux identifiants voisins se suivent : le tirage les disperse.
	var tirage: int = rand_from_seed(hash(id))[0]
	return temps + PERIODE * (tirage % 1000) / 1000.0


static func hauteur(moment: float) -> float:
	return HAUTEUR_MOYENNE + _onde(moment) * AMPLITUDE


static func echelle_ombre(moment: float) -> float:
	return 1 - _onde(moment) * VARIATION_OMBRE


static func _onde(moment: float) -> float:
	return sin(moment * TAU / PERIODE)


## Positions des particules autour du centre de l’anneau.
static func orbites(moment: float) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for i: int in PARTICULES:
		positions.append(Vector2.from_angle(moment * VITESSE_ORBITE + i * TAU / PARTICULES) * RAYON_ORBITE)
	return positions


static func dessiner_sol(toile: CanvasItem, centre: Vector2, moment: float) -> void:
	var sol: Vector2 = centre + Vector2.DOWN * DECALAGE_SOL
	var ombre: float = echelle_ombre(moment)
	_ellipse(toile, sol, Vector2(24, 7) * ombre, HALO_OMBRE)
	_ellipse(toile, sol, Vector2(15, 4) * ombre, COEUR_OMBRE)
	_anneau(toile, sol, Vector2(29, 8))
	_particules(toile, sol, moment)


static func _ellipse(toile: CanvasItem, centre: Vector2, taille: Vector2, couleur: Color) -> void:
	toile.draw_set_transform(centre, 0, taille * 0.5)
	toile.draw_circle(Vector2.ZERO, 1, couleur)
	toile.draw_set_transform(Vector2.ZERO)


static func _anneau(toile: CanvasItem, centre: Vector2, taille: Vector2) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in COTES_ANNEAU + 1:
		points.append(centre + Vector2.from_angle(i * TAU / COTES_ANNEAU) * taille * 0.5)
	toile.draw_polyline(points, ANNEAU, 1.5)


static func _particules(toile: CanvasItem, centre: Vector2, moment: float) -> void:
	var montee_maximale: float = hauteur(moment)
	var positions: Array[Vector2] = orbites(moment)
	for i: int in PARTICULES:
		var base: Vector2 = centre + positions[i]
		var montee: float = fposmod(moment / DUREE_MONTEE + float(i) / PARTICULES, 1)
		toile.draw_rect(Rect2(roundf(base.x) - 1, roundf(base.y), 3, 1), ECLAT)
		var trainee: Vector2 = Vector2(roundf(base.x), roundf(base.y - montee * montee_maximale))
		toile.draw_rect(Rect2(trainee, Vector2(2, 3)), Color(TRAINEE, 1 - montee))
