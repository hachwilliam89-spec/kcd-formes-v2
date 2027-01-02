class_name MesuresMulti
extends MesuresSolo
## Tailles du HUD de la coop et du versus. Le grand écran reprend celles du solo ; les
## petits formats, que le solo ne connaît pas encore, ont les leurs.

## Largeur d'une colonne au plus, rapportée à la hauteur de la fenêtre.
const COLONNE: float = 0.42
## Ce que les envois et le pied du duel prennent aux panneaux, par rapport au solo.
const PRIS_PAR_LE_DUEL: float = 84
## Sous cette largeur, le pied empile l’équipe et le gardien ne garde que l’essentiel.
const PIED_ETROIT: float = 330

var large: bool
## Agrandit sur un grand écran ce que le solo ne mesure pas : envois, score et salon.
var unite: float = 1.0
var portrait: bool
## Bandeau rangé en colonne, à gauche d'un plateau très large.
var vertical: bool
var duel: bool


static func calculer_multi(dimensions: Vector2, versus: bool) -> MesuresMulti:
	var mesures: MesuresMulti = MesuresMulti.new()
	mesures._composer(dimensions, versus)
	return mesures


func _composer(dimensions: Vector2, versus: bool) -> void:
	var emplacements: Dictionary = ZonesBataille.zones(dimensions, versus)
	duel = versus
	large = emplacements.has("gauche")
	portrait = emplacements.defenses.position.y > emplacements.plateau.position.y
	vertical = emplacements.entete.end.x <= emplacements.plateau.position.x
	unite = clampf(dimensions.y / 900, 1, 1.6)
	if large and duel:
		_rehausser(emplacements)
	if large:
		_elargir(emplacements, dimensions.y)
	_calculer(dimensions, emplacements, dimensions.y - (PRIS_PAR_LE_DUEL if duel else 0.0))
	if not large:
		_reduire()


## Les envois et le pied du duel ont une hauteur fixe sur le web, trop basse sur un grand écran.
func _rehausser(emplacements: Dictionary) -> void:
	var gain_envois: float = roundf(emplacements.envois.size.y * (unite - 1))
	var gain_pied: float = roundf(emplacements.pied.size.y * (unite - 1))
	emplacements.envois = emplacements.envois.grow_side(SIDE_TOP, gain_envois)
	var pied: Rect2 = emplacements.pied.grow_side(SIDE_TOP, gain_pied)
	pied.position.y -= gain_envois
	emplacements.pied = pied
	for nom: String in ["gauche", "plateau", "defenses"]:
		emplacements[nom] = emplacements[nom].grow_side(SIDE_BOTTOM, -gain_envois - gain_pied)


## Le plateau garde ses proportions : la largeur qu'il laisse vide revient aux colonnes.
func _elargir(emplacements: Dictionary, hauteur: float) -> void:
	var plateau: Rect2 = emplacements.plateau
	var libre: float = plateau.size.x - CadrePlateau.PROPORTION * plateau.size.y
	var colonne: float = emplacements.gauche.size.x
	var gain: float = floorf(minf(libre * 0.5, maxf(colonne, COLONNE * hauteur) - colonne))
	if gain <= 0:
		return
	emplacements.gauche = emplacements.gauche.grow_side(SIDE_RIGHT, gain)
	emplacements.defenses = emplacements.defenses.grow_side(SIDE_LEFT, gain)
	emplacements.plateau = plateau.grow_individual(-gain, 0, -gain, 0)


func _reduire() -> void:
	court = true
	tres_court = true
	titre = 18
	vague = 21
	phase = 9
	or_ = 21
	pv = 12
	texte = 12
	fiche = 12
	role = 12
	chiffres = 13
	prix = 12
	case_defense = 12 if portrait else 16
	lancement = 18
	blason = 0
	vie = 92
	jauge = 11
	marge_vie = 3
	banniere = clampf(0.27 * taille.x, 112, 210)
	if vertical:
		banniere = minf(200, zones.entete.size.x - 20)
	touche = 34
	volume = 72 if taille.x >= 700 and not vertical else 0.0
	ecart_commandes = 4
	ecart_panneau = 4
	panorama = 74
	portrait_defense = 38 if portrait else 46
	mode_visible = false
	joueur_visible = false
