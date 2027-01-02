class_name MesuresSolo
extends RefCounted
## Tailles du HUD solo en pixels CSS, d'après la cascade de frontend-web/app/battle.css.
## Seules les dispositions de bureau sont portées. Une fenêtre plus petite garde
## cette disposition, réduite, en attendant le portrait et le paysage compact.
##
## tests/mesures-solo.json contient les valeurs calculées par Chrome ; elles sont
## comparées à cette classe par tests/MesuresSolo.gd.

const MINIMUM: Vector2 = Vector2(1100, 665)

var taille: Vector2
var zones: Dictionary
var ecart: float
## Requêtes média : grand écran, hauteur réduite, hauteur très réduite.
var grand: bool
var court: bool
var tres_court: bool

var titre: float
var vague: float
var phase: float
var pv: float
var or_: float
var texte: float
var fiche: float
var role: float
var chiffres: float
var case_defense: float
var case_bestiaire: float
var prix: float
var verrou: float
var lancement: float

var blason: float
var vie: float
var jauge: float
var marge_vie: float
var banniere: float
var touche: float
var volume: float
var ecart_commandes: float
var panorama: float
var rangee_bestiaire: float
var hauteur_bestiaire: float
var socle: float
var sprite_socle: float
var portrait_bestiaire: float
var portrait_apercu: float
var portrait_defense: float
var retrait_defense: float
var ecart_defense: float
var ecart_panneau: float
var rune_defenses: float
var atelier_titre: float
var atelier_marge: float
var atelier_ecart: float
var atelier_portrait: float
var atelier_vitrine: float
## Écarts de la fiche rapportés à ceux du web : resserrés pour qu'elle tienne sans défiler
## dans la fenêtre d'un navigateur sur un écran de portable.
var atelier_serrage: float
## Textes que le plateau ou une infobulle donne déjà.
var atelier_legende_visible: bool
var atelier_conseil_visible: bool
var mode_visible: bool
var joueur_visible: bool
var indication_visible: bool


static func est_bureau(fenetre: Vector2) -> bool:
	return fenetre.x > 1000 and fenetre.y > 570 and fenetre.x > fenetre.y


## Surface de mise en page pour une fenêtre donnée, toutes deux en pixels CSS.
static func surface(fenetre: Vector2) -> Vector2:
	if est_bureau(fenetre):
		return fenetre
	return fenetre * maxf(1, maxf(MINIMUM.x / fenetre.x, MINIMUM.y / fenetre.y))


static func calculer(dimensions: Vector2) -> MesuresSolo:
	var mesures: MesuresSolo = MesuresSolo.new()
	mesures._calculer(dimensions, ZonesBataille.bureau(dimensions, false), dimensions.y)
	return mesures


## `hauteur` : celle qui reste aux panneaux, pour choisir entre les présentations serrées.
func _calculer(dimensions: Vector2, emplacements: Dictionary, hauteur: float) -> void:
	taille = dimensions
	zones = emplacements
	grand = dimensions.x >= 1800 and dimensions.y >= 900
	court = hauteur <= 820
	tres_court = hauteur <= 700
	_polices(dimensions.x / 100, dimensions.y / 100)
	_dimensions(dimensions.x / 100, dimensions.y / 100)
	_atelier()


func _polices(vw: float, vh: float) -> void:
	titre = clampf(2.1 * vh, 23, 42) if grand else clampf(2.4 * vh, 18, 26)
	lancement = titre
	vague = clampf(3.55 * vh, 36, 68) if grand else clampf(3.55 * vh, 22, 38)
	or_ = clampf(3.5 * vh, 36, 60) if grand else clampf(3.6 * vh, 24, 36)
	pv = clampf(1.8 * vh, 13, 20)
	case_bestiaire = titre if grand else clampf(1.35 * vw, 16, 22)
	case_defense = titre
	if taille.x <= 1550:
		case_defense = 19
	var courant: float = clampf(1.4 * vh, 15, 27)
	phase = courant if grand else clampf(1.2 * vh, 10, 13)
	texte = courant if grand else (11.0 if court else 12.0)
	fiche = courant if grand else clampf(1.4 * vh, 12, 15)
	role = courant if grand else (12.0 if court else clampf(1.48 * vh, 12, 16))
	prix = courant if grand else 16.0
	verrou = courant if grand else 12.0
	chiffres = clampf(1.4 * vh, 15, 26) if grand else (12.0 if court else 14.0)


func _dimensions(vw: float, vh: float) -> void:
	ecart = zones.entete.position.y
	blason = clampf(6.6 * vh, 42, 70)
	vie = clampf(17 * vw, 140, 310)
	jauge = clampf(1.8 * vh, 10, 20)
	marge_vie = clampf(vh, 4, 12)
	banniere = minf(32 * vw, 44 * vh)
	touche = clampf(5.6 * vh, 38, 54)
	volume = clampf(6 * vw, 54, 102)
	ecart_commandes = clampf(0.6 * vw, 4, 12)
	panorama = 5 * vh if court else minf(clampf(11 * vh, 54, 134), 8 * vh)
	rangee_bestiaire = 42.0 if court else clampf(6.2 * vh, 46, 66)
	hauteur_bestiaire = 28 * vh
	socle = clampf(11 * vh, 70, 130)
	sprite_socle = 106 * (0.65 if court else 0.8)
	portrait_bestiaire = 48 * (0.69 if court else 0.88)
	portrait_apercu = 56 * (0.72 if court else 1.0)
	_cases_defense()
	ecart_panneau = 3.0 if court else clampf(0.7 * vh, 3, 9)
	rune_defenses = clampf(2.3 * vh, 15, 26)
	mode_visible = taille.x > 1250
	indication_visible = taille.x > 1250
	joueur_visible = taille.x >= 1600


## Fiche d'une tour (frontend-web/app/fortifications.css).
func _atelier() -> void:
	var serre: bool = taille.x < 1400
	atelier_titre = clampf(1.65 * taille.x / 100, 19, 26)
	atelier_marge = 11.0 if serre else 14.0
	atelier_serrage = 0.5 if tres_court else 1.0
	atelier_ecart = 8.0 if serre else 10.0
	atelier_vitrine = 92.0 if tres_court else VitrineTour.HAUTEUR
	atelier_legende_visible = not tres_court
	atelier_conseil_visible = taille.y > 620
	atelier_portrait = 68.0 if serre else 80.0


func _cases_defense() -> void:
	var zoom: float = 0.64 if court else 1.0
	var retrait: float = 0.06
	var espace: float = 0.08
	if taille.x <= 1550:
		zoom = 0.78
		retrait = 0.03
		espace = 0.04
	elif grand:
		zoom = 1.35
		retrait = 0.04
		espace = 0.04
	portrait_defense = 72 * zoom
	# Les pourcentages CSS portent sur la largeur de la liste, puis sur la case
	# sans son cadre (12 px) ni sa marge droite (4 px).
	var liste: float = zones.defenses.size.x - 28
	retrait_defense = retrait * liste
	ecart_defense = espace * (liste - 12 - 4 - retrait_defense)
