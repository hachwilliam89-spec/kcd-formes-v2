class_name EffetsSiege
extends RefCounted
## Transposition de SiegeFx.ts : ondes, impacts et aiguillage des coups. Toutes les
## durées utilisent l'horloge de BattleView, qui s'arrête pendant le tutoriel.

const DUREE_ONDE: float = 0.82
const DUREE_IMPACT: float = 0.39
const SEGMENTS: int = 144
const SOIN: Color = Color("58ffbc")
const LUEUR: Color = Color("fffad4")
## Hauteur du point visé selon l’ennemi, en pixels du plateau.
const VISEE_GARDIEN: Vector2 = Vector2(0, -5)
const VISEE_TROLL: Vector2 = Vector2(0, 13)
const VISEE_GIVRE: Vector2 = Vector2(0, -10)
## Pose tenue quand le système demande de réduire les animations.
const POSE_FIGEE_TROUPE: float = 7.0
const POSE_FIGEE_GARDIEN: float = 8.0
const INSTANT_FIGE: float = 0.4


class Onde:
	var trace: TraceSiege
	var debut: float
	var impact: bool

	func _init(source: TraceSiege, temps: float, local: bool) -> void:
		trace = source
		debut = temps
		impact = local


var saison: int
var _ondes: Array[Onde] = []
var _vue: CanvasItem
var _pinceau: PinceauSiege
var _troupes: FrappesTroupes
var _gardiens: FrappesGardiens


## La 2D HD passe ses propres pinceaux : mêmes coups, posés dans le décor en relief.
func _init(vue: CanvasItem, troupes: FrappesTroupes = null, gardiens: FrappesGardiens = null) -> void:
	_vue = vue
	_pinceau = PinceauSiege.new(vue)
	_troupes = troupes if troupes != null else FrappesTroupes.new(vue)
	_gardiens = gardiens if gardiens != null else FrappesGardiens.new(vue)


func recevoir(tick: TickDto, temps: float, reprise: bool) -> void:
	if reprise:
		_ondes.clear()
	for trace: TraceSiege in tick.ondes:
		_ondes.append(Onde.new(trace, temps, false))
	for trace: TraceSiege in tick.impacts:
		_ondes.append(Onde.new(trace, temps, true))


## Le coup suit la pose de l’ennemi, même si la tour a déjà disparu.
func frapper(trace: TraceSiege, variante: int, pose: float, depart: Vector2, echelle: float, gauche: bool,
		direction: Vector2) -> void:
	var cible: Vector2 = Grid.grid_to_local(trace.cible)
	if trace.type == "BOSS_WARLORD":
		var pose_gardien: float = POSE_FIGEE_GARDIEN if MouvementReduit.actif else pose
		_gardiens.frapper(saison, pose_gardien, depart, cible + VISEE_GARDIEN, direction)
		if saison == FrappesGardiens.DRAGON:
			_gardiens.brasier(cible, pose_gardien)
		return
	var pose_troupe: float = POSE_FIGEE_TROUPE if MouvementReduit.actif else pose
	if trace.type == "DARK_KNIGHT":
		_troupes.chevalier(variante, depart, cible, 0.45 if MouvementReduit.actif else (pose - 4) / 4)
		return
	if trace.type == "TROLL":
		cible += VISEE_TROLL
	elif trace.type == "CHARIOT" and trace.genre == "RAY":
		cible += VISEE_GIVRE
	_troupes.frapper(trace.type, variante, pose_troupe, depart, cible, echelle, gauche)


func dessiner_ondes(temps: float) -> void:
	for i: int in range(_ondes.size() - 1, -1, -1):
		var onde: Onde = _ondes[i]
		var t: float = (temps - onde.debut) / (DUREE_IMPACT if onde.impact else DUREE_ONDE)
		if t >= 1:
			_ondes.remove_at(i)
			continue
		var instant: float = INSTANT_FIGE if MouvementReduit.actif else t
		if onde.impact:
			_impact(Grid.grid_to_local(onde.trace.cible), instant)
		else:
			_anneau(onde.trace, instant, 0.38 * (1 - t) if MouvementReduit.actif else 1.0)


func _impact(centre: Vector2, t: float) -> void:
	for i: int in 8:
		var axe: Vector2 = Vector2.from_angle(i * TAU / 8)
		var pied: Vector2 = centre + axe * Vector2(1, 0.55) * (6 + t * 14)
		var hauteur: float = (8 + i % 3 * 6) * sin(t * PI)
		var ecart: float = axe.x * 4
		_vue.draw_line(pied, pied + Vector2(ecart, -hauteur), Color(FrappesGardiens.OMBRES[saison], 1 - t), 4)
		_vue.draw_line(pied, pied + Vector2(ecart, -hauteur * 0.8), Color(FrappesGardiens.TEINTES[saison], 1 - t), 2)
		_pinceau.carre(pied + Vector2(0, -hauteur - 2), 2, Color(LUEUR, 1 - t))


func _anneau(trace: TraceSiege, t: float, intensite: float) -> void:
	var centre: Vector2 = Grid.grid_to_local(trace.origine)
	var rayon: float = trace.rayon * Grid.CELL_SIZE
	var front: float = rayon * (1 - pow(1 - minf(1, t * 1.75), 3))
	var opacite: float = intensite * minf(1, 3 * (1 - t))
	var soin: bool = trace.genre == "AURA"
	var teinte: Color = SOIN if soin else FrappesGardiens.TEINTES[saison]
	for i: int in SEGMENTS:
		var angle: float = i * TAU / SEGMENTS
		var axe: Vector2 = Vector2.from_angle(angle)
		if i % 3 != 0:
			_pinceau.carre(centre + axe * rayon, 2, Color(teinte, opacite * 0.75))
		var point: Vector2 = centre + axe * front
		if soin:
			_soin(point + Vector2.UP * 18 * t * (1 + sin(angle * 6 + t * 9)), i % 9 == 0, opacite)
		else:
			var suite: Vector2 = centre + Vector2.from_angle(angle + TAU / SEGMENTS) * front
			_vue.draw_line(point, suite, Color(FrappesGardiens.OMBRES[saison], opacite * 0.68), 5)
			_vue.draw_line(point, suite, Color(teinte if i % 4 else LUEUR, opacite), 2)
			if i % 12 == 0:
				_pointe(point, axe, sin(t * PI) * (15 + 8 * cos(angle * 3)), opacite)


func _soin(point: Vector2, brillant: bool, opacite: float) -> void:
	_pinceau.carre(point, 3, Color(SOIN, opacite * 0.75))
	if brillant:
		_vue.draw_line(point - Vector2(4, 0), point + Vector2(4, 0), Color(SOIN, opacite), 2)
		_vue.draw_line(point - Vector2(0, 6), point + Vector2(0, 6), Color(SOIN, opacite), 2)
		_pinceau.carre(point, 3, Color(LUEUR, opacite))


func _pointe(pied: Vector2, axe: Vector2, hauteur: float, opacite: float) -> void:
	var sommet: Vector2 = pied - Vector2(axe.y * 7, hauteur)
	_vue.draw_line(pied, sommet, Color(FrappesGardiens.OMBRES[saison], opacite), 6)
	_vue.draw_line(pied, sommet, Color(FrappesGardiens.TEINTES[saison], opacite), 3)
	_pinceau.carre(sommet, 3, Color(LUEUR, opacite))
