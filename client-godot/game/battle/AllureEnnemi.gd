class_name AllureEnnemi
extends RefCounted
## Orientation, appui et foulée d’un ennemi affiché, d’après combatStep (siege.ts)
## et drawEnemies (GameScene.ts). La position du serveur reste la référence :
## l’image ne s’en écarte que de quelques pixels, le temps d’un coup porté vers l’arrière.

const SANS_POSE: float = -1.0
## Retard maximal d’un ennemi qui prend appui, en pixels du plateau.
const RETARD_MAXIMAL: float = 13.0
const RETRECISSEMENT: float = 0.28
const DUREE_DEMI_TOUR: float = 0.11
const DUREE_DEMI_TOUR_GARDIEN: float = 0.155

var a_gauche: bool
## Point affiché, entre les pieds et la taille : centre de la case sur la grille.
var centre: Vector2
var largeur: float = 1.0
## Distance parcourue pendant les frappes à distance, pour garder un pas de marche.
var foulee: float = 0.0
var en_mouvement: bool = false
var _marche_a_gauche: bool
var _sol: Vector2
var _en_appui: bool = false
var _demi_tour: float = -INF


func _init(sol: Vector2, gauche: bool) -> void:
	_sol = sol
	centre = sol
	a_gauche = gauche
	_marche_a_gauche = gauche


## `visee` vaut null hors combat. Le dragon tourne le cou, il ne se retourne pas.
func avancer(sol: Vector2, temps: float, visee: TraceSiege, pose: float, type: String, tourne_le_cou: bool) -> void:
	var pas: Vector2 = sol - _sol
	_sol = sol
	en_mouvement = pas != Vector2.ZERO
	if absf(pas.x) >= 0.001:
		_marche_a_gauche = pas.x < 0
	var appui: bool = false
	if visee != null and not tourne_le_cou:
		appui = _frappe_derriere(Grid.grid_to_local(visee.cible).x - sol.x, visee.genre, pose)
	_orienter(_marche_a_gauche != appui, temps, type)
	_placer(sol, pas.length(), appui)
	if visee != null and visee.genre == "RAY":
		foulee += pas.length()


func _frappe_derriere(ecart: float, genre: String, pose: float) -> bool:
	var derriere: bool = absf(ecart) > 2 and (ecart < 0) != _marche_a_gauche
	return derriere and (genre == "CONTACT" or (pose >= 1 and pose < 8))


func _orienter(gauche: bool, temps: float, type: String) -> void:
	if gauche != a_gauche:
		a_gauche = gauche
		_demi_tour = temps
	largeur = 1.0
	if not MouvementReduit.actif:
		var duree: float = DUREE_DEMI_TOUR_GARDIEN if type == "BOSS_WARLORD" else DUREE_DEMI_TOUR
		var reste: float = maxf(0, 1 - (temps - _demi_tour) / duree)
		largeur = 1 - RETRECISSEMENT * reste * reste


## Le rattrapage se fait pendant les pas suivants, sans téléportation.
func _placer(sol: Vector2, pas: float, appui: bool) -> void:
	if MouvementReduit.actif or not (appui or _en_appui):
		centre = sol
		_en_appui = false
		return
	var ecart: Vector2 = sol - centre
	var retard: float = minf(RETARD_MAXIMAL, ecart.length())
	if not appui:
		retard = maxf(0, ecart.length() - maxf(0.5, 2.7 * pas))
	centre = sol - ecart.normalized() * retard
	_en_appui = appui or retard > 0
