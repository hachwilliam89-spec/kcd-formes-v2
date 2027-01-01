class_name FrappesTroupes
extends PinceauSiege
## Coups des troupes, transposition de strike (strikes.ts) et de knightHit (SiegeFx.ts).
## Les distances sont en pixels de la planche, agrandies par `_echelle` autour de la cible.

const OR: Color = Color("ffcc53")
const CHARBON: Color = Color("291733")
const ROCHE: Color = Color("c57953")
const ROCHE_OMBRE: Color = Color("603042")
const ROCHE_CLAIRE: Color = Color("ffbe71")
const TERRE: Color = Color("c48557")
const VIOLET: Color = Color("dc93ff")
const GLACE: Color = Color("9feaff")
const BLANC_LAME: Color = Color("fffad4")
const OR_LAME: Color = Color("ffc457")
const DERNIERE_POSE: float = 12.0
## Une teinte par arme du modèle.
const TEINTES: Dictionary = {
	"CHARIOT": [Color("67efff"), Color("b7aeff"), Color("6abaff"), Color("71fff3")],
	"TROLL": [Color("ff651f"), Color("ff9831"), Color("ff4626"), Color("ff9d36")],
	"SAPEUR": [Color("ffaa29"), Color("ff6632"), Color("ffdb63"), Color("ff853c")],
	"ORC": [Color("ff6837"), Color("ffaf38"), Color("ff5532"), Color("ff4056")],
	"GOBLIN": [Color("ccff68"), Color("95ffe3"), Color("feff72"), Color("7aff92")],
}
const OMBRES: Dictionary = {
	"CHARIOT": Color("3575c9"), "TROLL": Color("b53429"), "SAPEUR": Color("df4b22"),
	"ORC": Color("b02a41"), "GOBLIN": Color("429270"),
}

var _type: String
var _arme: int
var _cible: Vector2
var _echelle: float
var _teinte: Color
var _ombre: Color
var _opacite: float
var _sens: int
var _axe: Vector2
var _longueur: float


func frapper(type: String, variante: int, pose: float, depart: Vector2, cible: Vector2, echelle: float, gauche: bool) -> void:
	if pose < 2 or pose >= DERNIERE_POSE:
		return
	_type = type if TEINTES.has(type) else "GOBLIN"
	_arme = variante % 4
	_cible = cible
	_echelle = echelle
	_teinte = TEINTES[_type][_arme]
	_ombre = OMBRES[_type]
	_opacite = minf(1, (DERNIERE_POSE - pose) * 0.6)
	_sens = -1 if gauche else 1
	_longueur = depart.distance_to(cible) / echelle
	if _longueur == 0:
		_longueur = 1
	_axe = (cible - depart) / (_longueur * echelle)
	match _type:
		"CHARIOT":
			_givre(pose)
		"TROLL":
			_faille(pose)
		_:
			_corps_a_corps(pose)


func _point(position: Vector2, couleur: Color, taille: float = 1, opacite: float = 1) -> void:
	var ecran: Vector2 = Vector2(arrondi(_cible.x + position.x * _echelle), arrondi(_cible.y + position.y * _echelle))
	carre(ecran, maxf(1, arrondi(taille * _echelle)), Color(couleur, opacite * _opacite))


func _trait(depart: Vector2, arrivee: Vector2, couleur: Color, taille: float = 1, opacite: float = 1) -> void:
	var pas: int = maxi(1, ceili(depart.distance_to(arrivee) * _echelle / maxf(1, taille * _echelle * 0.58)))
	for i: int in pas + 1:
		_point(depart.lerp(arrivee, float(i) / pas), couleur, taille, opacite)


func _eclat(centre: Vector2, rayon: float) -> void:
	var large: Vector2 = Vector2(rayon, 0)
	var haut: Vector2 = Vector2(0, rayon)
	_trait(centre - large, centre + large, _teinte, 2)
	_trait(centre - haut * 1.35, centre + haut * 1.35, _teinte, 2)
	_trait(centre - large * 0.6, centre + large * 0.6, CLAIR)
	_trait(centre - haut, centre + haut, CLAIR)
	_point(centre, CLAIR, 4)


func _debris(t: float, nombre: int, chute: float) -> void:
	for i: int in nombre:
		var axe: Vector2 = Vector2.from_angle(i * 2.399 + _arme * 0.54)
		var centre: Vector2 = axe * Vector2(1, 0.73) * (6 + t * (18 + i % 4 * 6)) + Vector2(0, chute * t * t)
		_trait(centre, centre - axe * 5 * (1 - t), _teinte if i % 2 else _ombre, 2, 1 - t * t)
		_point(centre, CLAIR if i % 3 else _teinte, 2, 1 - t * t)


# --- Troll des glaces -----------------------------------------------------------

func _givre(pose: float) -> void:
	var depart: Vector2 = -_axe * _longueur
	if pose < 5.5:
		var rayon: float = 4 + (pose - 2) * 2
		for i: int in 6:
			_point(depart + Vector2.from_angle(i * PI / 3 + pose * 0.6) * rayon, _teinte, 3)
		_eclat(depart, rayon * 0.7)
	# Trois éclats sur des arcs indépendants, lancés à intervalles décalés.
	for i: int in 3:
		var avancee: float = (pose - 3 - i * 0.88) / 5
		if avancee >= 0 and avancee < 1:
			var hauteur: float = minf(32, 12 + _longueur * 0.22) + (1 - i) * 11
			_eclat_de_glace(depart, Vector2(_sens * (i - 1) * 12, -hauteur), avancee, i == 0)
	if pose >= 8:
		_flocon((pose - 8) / 4)


static func _sur_arc(depart: Vector2, courbure: Vector2, avancee: float) -> Vector2:
	return depart * (1 - avancee) + courbure * 4 * avancee * (1 - avancee)


func _eclat_de_glace(depart: Vector2, courbure: Vector2, avancee: float, grand: bool) -> void:
	var centre: Vector2 = _sur_arc(depart, courbure, avancee)
	# Les facettes suivent la tangente de la trajectoire.
	var axe: Vector2 = (-depart + 4 * courbure * (1 - 2 * avancee)).normalized()
	var rayon: int = (10 if grand else 7) + (2 if _arme == 2 else 0)
	for i: int in range(1, 7):
		_point(_sur_arc(depart, courbure, maxf(0, avancee - i * 0.032)), _teinte, 5 - i * 0.55, 0.66 - i * 0.09)
	for i: int in range(-rayon, rayon + 1):
		var bord: float = (1 - absf(i) / rayon) * (5.0 if _arme == 1 else 3.5)
		_point(centre + axe * i, Color("16376a"), 2 * bord + 2)
	for i: int in range(1 - rayon, rayon):
		var facette: float = (1 - absf(i) / rayon) * (4.0 if _arme == 1 else 3.0)
		_point(centre + axe * i, _ombre, facette * 2)
		_point(centre + axe * i + axe.orthogonal() * facette * 0.55, _teinte, facette * 1.35)
	_trait(centre - axe * rayon * 0.65, centre + axe * rayon, CLAIR, 1.5)
	if _arme == 3:
		_eclat(centre, 3)


func _flocon(t: float) -> void:
	for i: int in 6:
		var angle: float = i * PI / 3 + 0.3
		var pointe: Vector2 = Vector2.from_angle(angle) * (7 + t * 13) * (1.2 if _arme == 0 else 1.0)
		_trait(Vector2.ZERO, pointe, _teinte, 3, 1 - t)
		_trait(Vector2.ZERO, pointe, CLAIR, 1, 1 - t)
		for cote: int in [-1, 1]:
			var branche: Vector2 = pointe * 0.55
			_trait(branche, branche + Vector2.from_angle(angle + cote * 0.8) * 5, _teinte, 2, 1 - t)
	_debris(t, 12, 8)
	_eclat(Vector2.ZERO, 9 * (1 - t))


# --- Troll ----------------------------------------------------------------------

func _faille(pose: float) -> void:
	if pose < 6:
		return
	# Une poussée de terre remplace la précédente avant de jaillir sous la cible.
	var etapes: int = clampi(int(arrondi(_longueur / 23)), 2, 5)
	for i: int in etapes + 1:
		var avancee: float = float(i) / etapes
		var derniere: bool = i == etapes
		var age: float = (pose - 6 - 3 * avancee) / (3.0 if derniere else 2.1)
		if age < 0 or age >= 1:
			continue
		_poussee(_axe * _longueur * (avancee - 1), age, derniere)
		if derniere:
			_debris(age, 14, 10)
			if _arme == 2:
				_eclat(Vector2(0, -8), 8 * (1 - age))


func _poussee(centre: Vector2, age: float, derniere: bool) -> void:
	var largeur: float = (21 if derniere else 13) * (0.68 + age * 0.64)
	for i: int in 20:
		var bord: Vector2 = centre + Vector2.from_angle(i * PI / 10) * Vector2(1, 0.28) * largeur
		_point(bord, CHARBON, 4, 0.72 * (1 - age))
		_point(bord + Vector2.UP, _teinte, 2, 1 - age)
	var elan: float = (29 if derniere else 19) * sin(PI * (0.14 + 0.86 * age))
	for cote: int in [-1, 0, 1]:
		var hauteur: int = int(arrondi(elan * (1.0 if cote == 0 else 0.6) * (1.18 if _arme == 1 else 1.0)))
		var pied: Vector2 = centre + Vector2(cote * (10 if derniere else 7), 0)
		var pente: float = cote * 0.32 + _sens * (0.38 if _arme == 3 else 0.12)
		for z: int in hauteur:
			_tranche(pied + Vector2(pente * z, -z), z, int(arrondi((1 - float(z) / hauteur) * 5)) + 1)
		var sommet: Vector2 = pied + Vector2(pente * hauteur, -hauteur)
		_point(sommet + Vector2.UP, OR, 2)
		var eclat: Vector2 = pied + Vector2(cote * age * 10, -hauteur - 3 - age * 5)
		_point(eclat, CHARBON, 4)
		_point(eclat - Vector2.ONE, _teinte, 2)


## Tranche horizontale d’un rocher : contour, arête claire, faces et veine de lave.
## Le web pose chaque pixel ; une bande par couleur donne la même image bien plus vite.
func _tranche(centre: Vector2, z: int, rayon: int) -> void:
	var y: float = floorf(_cible.y + centre.y * _echelle + 0.5)
	# De gauche à droite, car deux colonnes voisines peuvent tomber sur le même pixel.
	_couche(centre.x, -rayon, -rayon, y, CHARBON)
	_couche(centre.x, 1 - rayon, 1 - rayon, y, ROCHE_CLAIRE)
	if rayon > 1:
		_couche(centre.x, 2 - rayon, -1, y, ROCHE)
		_couche(centre.x, maxi(0, 2 - rayon), rayon - 1, y, ROCHE_OMBRE)
	var veine: int = roundi(sin(z * 0.48) * rayon * 0.55)
	if absi(veine) < rayon:
		_couche(centre.x, veine, veine, y, OR if z % 5 < 2 else _teinte)
	_couche(centre.x, rayon, rayon, y, CHARBON)


func _couche(x: float, debut: int, fin: int, y: float, couleur: Color) -> void:
	if fin < debut:
		return
	var gauche: float = floorf(_cible.x + (x + debut) * _echelle + 0.5)
	bande(gauche, floorf(_cible.x + (x + fin) * _echelle + 0.5), y, Color(couleur, _opacite))


# --- Gobelin, orc et sapeur -----------------------------------------------------

func _corps_a_corps(pose: float) -> void:
	if pose < 4.5:
		return
	var orc: bool = _type == "ORC"
	var machine: bool = _type == "SAPEUR"
	var t: float = maxf(0, (pose - 6) / 6)
	if pose < 9:
		_lier(pose)
	if machine:
		_outil(pose, t)
	elif orc and _arme == 2:
		if pose >= 6:
			for i: int in 30:
				_point(Vector2.from_angle(i * 0.21) * (6 + t * 21), OR, 2, 1 - t)
	elif pose < 9:
		_entailles((pose - 4.5) / 4)
	if pose < 5.6:
		return
	var nombre: int = 8
	if orc:
		nombre = 14
	elif machine:
		nombre = 17
	_debris(t, nombre, 17 if machine else 9)
	if t < 0.68:
		_eclat(Vector2.ZERO, (14 if orc else 10) * (1 - t))
	if orc or machine:
		for i: int in 5:
			var gravat: Vector2 = Vector2(cos(i * 2.5) * t * 28, -sin(t * PI) * (9 + i * 3) + 15 * t)
			_point(gravat, CHARBON, 5)
			_point(gravat - Vector2.ONE, TERRE, 3)


## Trace courbe entre l’arme et la cible.
func _lier(pose: float) -> void:
	var portee: float = _longueur * minf(1, (pose - 4.5) * 0.78)
	var normale: Vector2 = Vector2(-_axe.y, _axe.x)
	var z: float = 0
	while z <= portee:
		var ecart: float = sin(PI * z / _longueur) * (-5 if _type == "ORC" else 3)
		if _type == "SAPEUR":
			ecart = sin(z * 0.55 + pose * 2) * 2
		var centre: Vector2 = _axe * (z - _longueur) + normale * ecart
		_point(centre, _ombre, 5, 0.65)
		_point(centre, _teinte, 3)
		_point(centre, CLAIR, 1)
		z += 1.3


func _entailles(phase: float) -> void:
	var orc: bool = _type == "ORC"
	_entaille(phase, 25 if orc else 18, -1 if _arme == 1 else 1, 1)
	if _arme == 3:
		_entaille(phase, 21 if orc else 15, -1, -3)
	elif _arme == 2:
		_entaille(phase, 12, 1, 5)


func _entaille(phase: float, rayon: float, cote: int, hauteur: float) -> void:
	for i: int in 33:
		var k: float = i / 32.0
		var angle: float = -1.42 + 3.1 * phase - k * 1.96
		var centre: Vector2 = Vector2(_sens * (rayon * cos(angle) - rayon * 0.7), cote * rayon * sin(angle) + hauteur)
		var taille: float = maxf(1, (1 - k) * (9 if _type == "ORC" else 5))
		_point(centre, _ombre, taille + 2, 0.45)
		_point(centre, _teinte, taille)
		_point(centre + Vector2(_sens, 0), CLAIR, maxf(1, taille * 0.5))
		if i % 4 == 0:
			_point(centre + Vector2(_sens * 6, 0), _teinte, 2)


func _outil(pose: float, t: float) -> void:
	if pose < 5:
		return
	match _arme:
		0:
			for i: int in 3:
				var hauteur: float = sin(pose * 2 + i * 2.09)
				_trait(Vector2(-_sens * 9, 5 * hauteur), Vector2(_sens * 5, -3 * hauteur), OR, 2)
		3:
			for cote: int in [-1, 1]:
				_trait(Vector2(-10, cote * 9), Vector2(9, -cote * 9), CLAIR, 2, 1 - t)
		_:
			for i: int in 32:
				var rayon: float = 7 + t * 16 if _arme == 1 else 10.0 + 2 * (i % 2)
				var centre: Vector2 = Vector2.from_angle(i * PI / 16 + pose * 0.5) * rayon
				if _arme == 1:
					centre.x *= 0.4
				_point(centre, OR if i % 2 else CLAIR, 2, 1 - t)


# --- Chevalier noir ---------------------------------------------------------------

func chevalier(variante: int, depart: Vector2, cible: Vector2, t: float) -> void:
	if t < 0 or t >= 1:
		return
	match variante % 4:
		3:
			_estoc(depart, cible, t)
		2:
			_masse(depart, cible, t)
		1:
			_taille(depart, cible, t, GLACE, 19)
		_:
			_taille(depart, cible, t, VIOLET, 14)


func _ligne(depart: Vector2, arrivee: Vector2, couleur: Color, taille: float, opacite: float) -> void:
	var ecart: Vector2 = (arrivee - depart).abs()
	var pas: int = maxi(1, ceili(maxf(ecart.x, ecart.y) / minf(taille, 2)))
	for i: int in pas:
		carre(depart.lerp(arrivee, float(i) / pas), taille, Color(couleur, opacite))


func _etoile(centre: Vector2, couleur: Color, rayon: float) -> void:
	_ligne(centre - Vector2(rayon, 0), centre + Vector2(rayon, 0), couleur, 2, 1)
	_ligne(centre - Vector2(0, rayon * 1.5), centre + Vector2(0, rayon * 1.5), couleur, 2, 1)
	carre(centre, 3, BLANC_LAME)


func _estoc(depart: Vector2, cible: Vector2, t: float) -> void:
	var ecart: Vector2 = (cible - depart) * 1.5 / maxf(1, depart.distance_to(cible))
	_ligne(depart, cible, VIOLET, 4, 1 - t)
	_ligne(depart + Vector2(ecart.y, -ecart.x), cible, BLANC_LAME, 2, 1 - t)
	_etoile(cible, GLACE, 9 * (1 - t))


func _masse(depart: Vector2, cible: Vector2, t: float) -> void:
	_ligne(depart, cible, VIOLET, 3, 1 - t)
	for i: int in 14:
		var rayon: float = (4 + 17 * t) * (0.8 if i % 2 else 1.0)
		var centre: Vector2 = cible + Vector2.from_angle(TAU * i / 14) * Vector2(1, 0.72) * rayon
		carre(centre, 3, Color(VIOLET if i % 2 else BLANC_LAME, 1 - t))
	_etoile(cible, BLANC_LAME, 7 * (1 - t))


func _taille(depart: Vector2, cible: Vector2, t: float, couleur: Color, rayon: float) -> void:
	var angle: float = (cible - depart).angle()
	_ligne(depart, cible, couleur, 2, 1 - t)
	for i: int in 20:
		var centre: Vector2 = cible + Vector2.from_angle(angle + 2.7 + t * 2.7 - i * 0.1) * (rayon - 6 * t)
		carre(centre, 5, Color(Color("752734"), (1 - i / 20.0) * 0.65))
		carre(centre, 3 if i < 10 else 2, Color(couleur, 1 - t * t))
		if i < 5:
			carre(centre, 2, BLANC_LAME)
	for i: int in range(-2, 3):
		var eclat: Vector2 = Vector2.from_angle(angle + i * 0.6) * 17 * t + Vector2(0, 8 * t * t)
		carre(cible + eclat, 2, Color(OR_LAME, 1 - t))
