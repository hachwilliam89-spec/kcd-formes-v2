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
	var palette: Dictionary = DomainesHd.PALETTE.duplicate()
	palette.f = Color(pays.habit)
	palette.e = Color("fff3dc")
	palette.c = Color("774139")
	_promener(relief, disposition, "Habitant", pays.habitant, DomainesHd.PORTEUR, palette, 0.39, 2.6)
	palette.b = Color(pays.poil)
	_promener(relief, disposition, pays.nom, pays.bete, pays.dessin, palette, pays.taille, 1.85)


func _promener(relief: ReliefHd, disposition: MapLayoutDto, nom: String, lieu: Vector2, dessin: Array[String],
		palette: Dictionary, largeur: float, duree: float) -> void:
	var x: float = lieu.x if lieu.x < 0 else disposition.width + lieu.x
	var pied := Vector3(x, relief.hauteur(floori(x), floori(lieu.y)), lieu.y)
	var repos: Texture2D = MotifsVie.peindre(dessin, palette)
	var planche := PlancheHd.creer(repos, repos.get_size(), largeur)
	planche.name = nom
	planche.position = pied
	add_child(planche)
	if MouvementReduit.actif:
		return
	var pas: Array[String] = dessin.duplicate()
	for ligne: int in range(pas.size() - 2, pas.size()):
		var texte: String = pas[ligne]
		var milieu: int = texte.length() / 2
		pas[ligne] = "." + texte.left(milieu - 1) + texte.substr(milieu + 1) + "."
	var appui: Texture2D = MotifsVie.peindre(pas, palette)
	var immobile: ShaderMaterial = PlancheHd.matiere(repos, 0.0)
	var marche: ShaderMaterial = PlancheHd.matiere(appui, 0.0)
	var trajet: Tween = planche.create_tween().set_loops()
	for sens: int in [1, -1]:
		trajet.tween_callback(func() -> void: planche.flip_h = sens < 0)
		trajet.tween_method(func(t: float) -> void:
			var lever: float = absf(sin(t * TAU * 3.0))
			planche.material_override = immobile if lever < 0.55 else marche
			planche.position = pied + Vector3((t - 0.5) * 0.76 * sens, lever * 0.026, 0)
		, 0.0, 1.0, duree)
		trajet.tween_interval(1.15)
