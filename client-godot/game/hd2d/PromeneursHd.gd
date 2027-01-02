class_name PromeneursHd
extends Node3D
## Les promenades restent sur un seul palier, sans traverser les entrées.
## Les poses échangent l’appui des pattes et le pas des porteurs à chaque foulée.

const RENARD: Array[String] = [
	"..............a..a...",
	".............abaaba..",
	"eea..........abbbba..",
	"eebba.......abbbaba..",
	".abbbbaaaaaabbbbeeaa.",
	"..acbbbbbbbbbbbeeea..",
	"....aacbbbbbbbeea....",
	"......acccaabcca.....",
	".......ca...c.a......",
	".......a....a........",
]
const RENNE: Array[String] = [
	"............c..c..c..",
	"............c.cc..c..",
	".............cc.cc...",
	"..............ccc....",
	"............cbabbaa..",
	".............abbeaba.",
	".............abbbbea.",
	".ee.........abeeba...",
	"..abbbbbbbbbeeea.....",
	"..abccbbbbbbbea......",
	"..acbbbbbbbcca.......",
	"...cccaacccca........",
	"...ca.a...ca.a.......",
	"...ca.....ca.........",
	"...a......a..........",
]
const DROMADAIRE: Array[String] = [
	".................a...",
	"................abba.",
	"......aaa......abaeba",
	".....abbba.....abbbba",
	"....abbbbba....aba...",
	"...abbbbbbba...aca...",
	"..abfffffffbbabba....",
	".abbfdeedffbbbba.....",
	".acbfdfedffbbba......",
	".acbfffffffcca.......",
	".accbaaaaacbca.......",
	"a..cb.a....cb.a......",
	"...cb.a....cb.a......",
	"...ca......ca........",
	"...aa......aa........",
]
const OIE: Array[String] = [
	".........aaa..",
	"........aeaeb.",
	"........aeabbb",
	"........aea...",
	"........aea...",
	"aeaaaaaaeea...",
	".aeeeeeeeea...",
	"..acccceea....",
	"...aeeeea.....",
	"....abaa......",
	"....b.b.......",
]
const VEILLEUR: Array[String] = [
	"....bb......", "...affaa....", "..affeefa...", "..aaaaaaa...", "...acdda..a.",
	"...addda.ab.", "..aeefea.beb", "..affffadbbb", "..affffa.a..", "..abbbba.a..",
	".afffffa.a..", ".aaaaaaa.a..", "...ac.ac....", "..aaa.aa....",
]
const MARCHANDE: Array[String] = [
	"....aaa.....", "...aeeea....", "..aefeeea...", "..acccdda...",
	"..acaddda...", "...aeeea.gb.", "..affffaabbg", "..afeeadcccc", "..aceeeabbbc",
	".affeeefa...", ".afeeeeffa..", ".aaaaaaaa...", "...aa.aa....", "..aaa.aaa...",
]
const APPRENTI: Array[String] = [
	"...aaa...", "..afffa..", ".afffffa.", ".acccdda.", "..acddda.",
	"..aeeea..", ".acfffa..", ".adfbfda.", "..afffa..", "..aaaaa..", "..ac.ac..", "..aa.aa..",
]
const OUTIL_LEVE: Array[String] = [
	"........bb..", "...aaa..abb.", "..abbba.ca..", ".abbbbbaca..", "aaaaaaaca...",
	"..acdda.a...", "..adddaca...", "..affaeda...", ".affffea....", ".afffaa.....",
	".aeeea......", "..acca......", "..aaaa......", "..aa.aa.....",
]
const OUTIL_BAISSE: Array[String] = [
	"............", "............", "...aaa......", "..abbba.....", ".abbbbba....",
	"aaaaaaaa....", "..acdda.....", "..addda.....", "..affaa.....", ".affffaeca..",
	".afffffdaca.", ".aeeeaa..acb", "..acca...abb", "..aa.aa..bb.",
]
# Abscisses relatives au bord le plus proche, sur les paliers des domaines.
const HALTES: Dictionary = {
	"spring": [Vector2(-0.5, 12.05), Vector2(-1.5, 14.31), Vector2(1.5, 5.75)],
	"autumn": [Vector2(-0.5, 8.93), Vector2(0.5, 9.1), Vector2(1.5, 13.43)],
	"desert": [Vector2(-0.5, 10.06), Vector2(1.5, 7.78), Vector2(2.5, 13.19)],
	"fourche": [Vector2(-1.5, 3.54), Vector2(-0.5, 5.43), Vector2(0.5, 12.8)],
}
## Vie sur les cases libres de la carte : [figure, départ, arrivée, durée, habit]. Un départ
## égal à l’arrivée désigne quelqu’un qui travaille ou bavarde sur place. Repères de
## composition : une case de jeu dans la disposition reçue écarte la scène.
const SCENES: Dictionary = {
	"autumn": [
		["Veilleur", Vector2(5.4, 0.97), Vector2(18.6, 0.97), 27.0, "4a5fa8"],
		["Marchande", Vector2(1.3, 1.96), Vector2(4.7, 1.96), 8.0, "c2456b"],
		["Apprenti", Vector2(7.0, 0.94), Vector2(10.1, 0.94), 3.4, "e8a33a"],
		["Apprenti", Vector2(7.5, 0.98), Vector2(10.6, 0.98), 3.4, "4f9a86"],
		["Ouvrier", Vector2(15.3, 0.94), Vector2(15.3, 0.94), 0.9, "7a4f9c"],
		["Bavard", Vector2(3.1, 6.97), Vector2(3.1, 6.97), 1.3, "ad273e"],
		["Bavard", Vector2(2.1, 6.98), Vector2(2.1, 6.98), 1.7, "4a5fa8"],
	],
	"spring": [
		["Veilleur", Vector2(2.4, 0.97), Vector2(17.4, 0.97), 30.0, "7c4fb0"],
		["Marchande", Vector2(0.5, 4.9), Vector2(2.7, 4.9), 6.5, "d2527f"],
		["Ouvrier", Vector2(2.15, 5.35), Vector2(2.15, 5.35), 0.95, "386abe"],
		["Apprenti", Vector2(5.0, 0.94), Vector2(8.0, 0.94), 3.2, "ef8f3c"],
		["Apprenti", Vector2(5.5, 0.98), Vector2(8.5, 0.98), 3.2, "46a0b8"],
		["Bavard", Vector2(18.15, 6.6), Vector2(18.15, 6.6), 1.5, "b8432f"],
		["Marchande", Vector2(18.3, 6.95), Vector2(19.7, 6.95), 5.0, "386abe"],
		["Ouvrier", Vector2(0.9, 12.9), Vector2(0.9, 12.9), 1.05, "7c4fb0"],
	],
	"desert": [
		["Veilleur", Vector2(5.2, 0.97), Vector2(18.3, 0.97), 28.0, "2f7f8f"],
		["Marchande", Vector2(5.9, 0.99), Vector2(8.9, 0.99), 8.5, "7d3fa0"],
		["Ouvrier", Vector2(10.4, 0.94), Vector2(10.4, 0.94), 0.9, "2f7f8f"],
		["Ouvrier", Vector2(14.0, 0.97), Vector2(14.0, 0.97), 1.1, "be3433"],
		["Apprenti", Vector2(1.5, 7.0), Vector2(4.5, 7.0), 3.3, "f0c04a"],
		["Apprenti", Vector2(1.9, 6.97), Vector2(4.9, 6.97), 3.3, "3c93a6"],
		["Bavard", Vector2(2.7, 1.95), Vector2(2.7, 1.95), 1.4, "7d3fa0"],
		["Bavard", Vector2(3.4, 1.95), Vector2(3.4, 1.95), 1.8, "be3433"],
	],
	"fourche": [
		["Veilleur", Vector2(5.2, 6.95), Vector2(16.4, 6.95), 24.0, "3d6fb5"],
		["Marchande", Vector2(8.2, 6.0), Vector2(11.6, 6.15), 8.0, "b8456a"],
		["Apprenti", Vector2(9.0, 4.9), Vector2(12.0, 4.9), 3.0, "e0a63c"],
		["Apprenti", Vector2(9.5, 4.96), Vector2(12.5, 4.96), 3.0, "52a58a"],
		["Ouvrier", Vector2(5.6, 6.5), Vector2(5.6, 6.5), 0.95, "b8456a"],
		["Ouvrier", Vector2(16.05, 5.3), Vector2(16.05, 5.3), 1.1, "3d6fb5"],
		["Bavard", Vector2(9.9, 12.75), Vector2(9.9, 12.75), 1.5, "484695"],
		["Bavard", Vector2(11.2, 12.75), Vector2(11.2, 12.75), 1.9, "b8456a"],
		["Marchande", Vector2(0.5, 6.95), Vector2(2.6, 6.95), 6.0, "52a58a"],
	],
}
const FIGURES: Dictionary = {
	"Veilleur": [VEILLEUR, 0.51], "Marchande": [MARCHANDE, 0.46], "Apprenti": [APPRENTI, 0.33],
	"Ouvrier": [OUTIL_BAISSE, 0.5], "Bavard": [DomainesHd.PORTEUR, 0.39],
}
const PAYS: Dictionary = {
	"desert": {"nom": "Dromadaire", "dessin": DROMADAIRE, "taille": 1.04, "poil": "e6a14e", "habit": "be3433",
		"bete": Vector2(-1.46, 8.44), "habitant": Vector2(1.48, 9.56)},
	"spring": {"nom": "Oie", "dessin": OIE, "taille": 0.47, "poil": "fba33b", "habit": "386abe",
		"bete": Vector2(-1.51, 12.63), "habitant": Vector2(0.61, 5.86)},
	"autumn": {"nom": "Renard", "dessin": RENARD, "taille": 0.79, "poil": "fa6b23", "habit": "ad273e",
		"bete": Vector2(-1.50, 9.91), "habitant": Vector2(1.31, 9.63)},
	"fourche": {"nom": "Renne", "dessin": RENNE, "taille": 0.92, "poil": "b68362", "habit": "484695",
		"bete": Vector2(-1.46, 4.99), "habitant": Vector2(1.49, 12.67)},
}


func installer(relief: ReliefHd, disposition: MapLayoutDto) -> void:
	var pays: Dictionary = PAYS[disposition.id]
	var palette: Dictionary = _palette(pays.habit)
	_flaner(relief, disposition, "Habitant", pays.habitant, DomainesHd.PORTEUR, palette, 0.39, 2.6)
	var haltes: Array = HALTES[disposition.id]
	_flaner(relief, disposition, "Veilleur", haltes[0], VEILLEUR, palette, 0.51, 3.1)
	_flaner(relief, disposition, "Marchande", haltes[1], MARCHANDE, palette, 0.46, 2.15)
	_flaner(relief, disposition, "Apprenti", haltes[2], APPRENTI, palette, 0.33, 1.53)
	palette.b = Color(pays.poil)
	_flaner(relief, disposition, pays.nom, pays.bete, pays.dessin, palette, pays.taille, 1.85)
	for scene: Array in SCENES[disposition.id]:
		_jouer_scene(relief, disposition, scene)


func _palette(habit: String) -> Dictionary:
	var palette: Dictionary = DomainesHd.PALETTE.duplicate()
	palette.f = Color(habit)
	palette.e = Color("fff3dc")
	palette.c = Color("774139")
	return palette


func _jouer_scene(relief: ReliefHd, disposition: MapLayoutDto, scene: Array) -> void:
	var genre: String = scene[0]
	var depart: Vector2 = scene[1]
	var arrivee: Vector2 = scene[2]
	if not _libre(disposition, depart, arrivee):
		return
	var dessin: Array[String] = FIGURES[genre][0]
	var palette: Dictionary = _palette(scene[4])
	var planche: PlancheHd = _poser(relief, genre, depart, dessin, palette, FIGURES[genre][1])
	planche.set_meta("arrivee", arrivee)
	if MouvementReduit.actif:
		return
	if genre == "Ouvrier":
		_travailler(planche, palette, scene[3])
	elif genre == "Bavard":
		_bavarder(planche, scene[3])
	else:
		_marcher(planche, dessin, palette, planche.position + _ecart(depart, arrivee), scene[3])


## Une promenade n’empiète jamais sur une voie, une berge ou un emplacement de tour.
func _libre(disposition: MapLayoutDto, depart: Vector2, arrivee: Vector2) -> bool:
	for pas: int in 41:
		var case := Vector2i(depart.lerp(arrivee, pas / 40.0).floor())
		if disposition.is_buildable(case) or disposition.is_corridor(case) \
				or disposition.is_water(case) or disposition.is_bank(case):
			return false
	return true


func _ecart(depart: Vector2, arrivee: Vector2) -> Vector3:
	return Vector3(arrivee.x - depart.x, 0, arrivee.y - depart.y)


func _poser(relief: ReliefHd, nom: String, lieu: Vector2, dessin: Array[String], palette: Dictionary,
		largeur: float) -> PlancheHd:
	var repos: Texture2D = MotifsVie.peindre(dessin, palette)
	var planche: PlancheHd = PlancheHd.creer(repos, repos.get_size(), largeur)
	planche.name = nom
	planche.position = Vector3(lieu.x, relief.hauteur(floori(lieu.x), floori(lieu.y)), lieu.y)
	add_child(planche, true)
	return planche


## Petite ronde autour d’une halte, hors de la grille. Elle s’allonge si le palier le permet.
func _flaner(relief: ReliefHd, disposition: MapLayoutDto, nom: String, lieu: Vector2, dessin: Array[String],
		palette: Dictionary, largeur: float, duree: float) -> void:
	var x: float = lieu.x if lieu.x < 0 else disposition.width + lieu.x
	var demi: float = 0.38
	var plat: Callable = func(ecart: float) -> bool:
		var dehors: bool = x + ecart < 0 or x + ecart > disposition.width
		return dehors and is_equal_approx(relief.hauteur(floori(x + ecart), floori(lieu.y)), relief.hauteur(floori(x), floori(lieu.y)))
	if plat.call(-0.85) and plat.call(0.85):
		demi = 0.8
	var planche: PlancheHd = _poser(relief, nom, Vector2(x - demi, lieu.y), dessin, palette, largeur)
	planche.position.y = relief.hauteur(floori(x), floori(lieu.y))
	if MouvementReduit.actif:
		return
	_marcher(planche, dessin, palette, planche.position + Vector3.RIGHT * demi * 2, duree * demi / 0.38)


func _marcher(planche: PlancheHd, dessin: Array[String], palette: Dictionary, but: Vector3, duree: float) -> void:
	var depart: Vector3 = planche.position
	var pas: Array[String] = dessin.duplicate()
	for ligne: int in range(pas.size() - 2, pas.size()):
		var texte: String = pas[ligne]
		var milieu: int = texte.length() / 2
		pas[ligne] = "." + texte.left(milieu - 1) + texte.substr(milieu + 1) + "."
	var immobile: ShaderMaterial = planche.material_override
	var marche: ShaderMaterial = PlancheHd.matiere(MotifsVie.peindre(pas, palette), 0.0)
	var foulees: float = maxf(3.0, roundf(depart.distance_to(but) * 3.0))
	var trajet: Tween = planche.create_tween().set_loops()
	for retour: bool in [false, true]:
		trajet.tween_callback(func() -> void: planche.flip_h = retour)
		trajet.tween_method(func(t: float) -> void:
			var lever: float = absf(sin(t * PI * foulees))
			planche.material_override = immobile if lever < 0.55 else marche
			planche.position = depart.lerp(but, 1.0 - t if retour else t) + Vector3.UP * lever * 0.026
		, 0.0, 1.0, duree)
		trajet.tween_interval(0.65 + fposmod(depart.z + duree, 1.25))
	trajet.custom_step(fposmod(depart.z * 1.7 + depart.x, duree * 2.0))


## Deux poses : l’outil monte lentement puis tombe d’un coup.
func _travailler(planche: PlancheHd, palette: Dictionary, duree: float) -> void:
	var baisse: ShaderMaterial = planche.material_override
	var leve: ShaderMaterial = PlancheHd.matiere(MotifsVie.peindre(OUTIL_LEVE, palette), 0.0)
	var geste: Tween = planche.create_tween().set_loops()
	for coup: int in 4:
		geste.tween_callback(func() -> void: planche.material_override = leve)
		geste.tween_interval(duree * 0.55)
		geste.tween_callback(func() -> void: planche.material_override = baisse)
		geste.tween_interval(duree * 0.45)
	geste.tween_interval(1.6)
	geste.custom_step(fposmod(planche.position.x, duree * 4.0))


## Un hochement, une pause, puis un regard de l’autre côté.
func _bavarder(planche: PlancheHd, duree: float) -> void:
	var sol: float = planche.position.y
	var geste: Tween = planche.create_tween().set_loops()
	for cote: bool in [false, true]:
		geste.tween_callback(func() -> void: planche.flip_h = cote)
		for hochement: int in 2:
			geste.tween_property(planche, "position:y", sol + 0.05, 0.12)
			geste.tween_property(planche, "position:y", sol, 0.12)
		geste.tween_interval(duree)
	geste.custom_step(fposmod(planche.position.x, duree))
