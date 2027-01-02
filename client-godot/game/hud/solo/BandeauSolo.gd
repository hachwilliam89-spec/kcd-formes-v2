class_name BandeauSolo
extends Hud
## Bandeau de la survie solo (BattleHeader) : château, vague, or, son, pause et menu.

signal menu_demande

const PAUSE: Texture2D = preload("res://game/hud/solo/icones/pause.svg")
const REPRENDRE: Texture2D = preload("res://game/hud/solo/icones/reprendre.svg")
const VITESSE_NORMALE: Texture2D = preload("res://game/hud/solo/icones/vitesse-normale.svg")
const VITESSE_RAPIDE: Texture2D = preload("res://game/hud/solo/icones/vitesse-rapide.svg")

## Espace minimal entre l'or et le pseudo.
const ECART_OR: float = 12

var bouton_pause: Button
var bouton_vitesse: Button
var _ligne: HBoxContainer
var _commandes: HBoxContainer
var _joueur: HBoxContainer
var _menu: Button
var _montre_joueur: bool = false


func construire(catalogue: VisualCatalog, carte: String, mode: String, joueur: String) -> void:
	_catalog = catalogue
	_carte = carte
	# Le blason et la bannière débordent du cadre : ils ne doivent pas l'agrandir.
	var cadre: Control = Control.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cadre)
	var ligne: HBoxContainer = HBoxContainer.new()
	ligne.theme_type_variation = &"HudRangee"
	cadre.add_child(ligne)
	_ligne = ligne
	ligne.anchor_right = 1
	ligne.anchor_top = 0.5
	ligne.anchor_bottom = 0.5
	ligne.grow_vertical = Control.GROW_DIRECTION_BOTH
	_construire_chateau(ligne, mode, 0)
	_blasonner()
	ligne.add_child(_spacer())
	_construire_commandes(ligne, joueur)
	_construire_banniere(cadre)
	_construire_tresor(cadre)
	# La largeur du bandeau n'est connue qu'après la mise en page.
	_ligne.resized.connect(_placer_pseudo)


func adapter(mesures: MesuresSolo) -> void:
	_blason.custom_minimum_size = Vector2(mesures.blason, mesures.blason * 34 / 32)
	_vie.custom_minimum_size.x = mesures.vie
	_bar.custom_minimum_size.y = mesures.jauge
	_mode.visible = mesures.mode_visible
	_volume.custom_minimum_size.x = mesures.volume
	for touche: Button in [_son, bouton_vitesse, bouton_pause, _menu]:
		touche.custom_minimum_size = Vector2.ONE * mesures.touche
	var largeur: float = mesures.banniere
	var hauteur: float = largeur * 84 / 416
	_banniere.offset_left = -largeur * 0.5
	_banniere.offset_right = largeur * 0.5
	_banniere.offset_top = -hauteur * 0.5
	_banniere.offset_bottom = hauteur * 0.5
	# La pièce se termine 2 px avant le montant, lui-même calé sur la bannière.
	_tresor.offset_left = largeur * 0.5 + 2
	_montre_joueur = mesures.joueur_visible
	_placer_pseudo()


## Le pseudo s'efface si l'or et les commandes se rejoindraient. La touche pause compte même
## avant la vague, pour que le pseudo ne disparaisse pas au lancement.
func _placer_pseudo() -> void:
	_joueur.visible = _montre_joueur
	var commandes: float = _commandes.get_combined_minimum_size().x
	if not bouton_pause.visible:
		commandes += bouton_pause.get_combined_minimum_size().x + _commandes.get_theme_constant(&"separation")
	var libre: float = _ligne.size.x * 0.5 - _tresor.offset_left
	_joueur.visible = _montre_joueur and _largeur_tresor() + commandes + ECART_OR <= libre


func presenter_pause(disponible: bool, en_pause: bool) -> void:
	bouton_pause.visible = disponible
	bouton_pause.icon = REPRENDRE if en_pause else PAUSE
	bouton_pause.tooltip_text = "Reprendre (P)" if en_pause else "Pause (P)"
	bouton_pause.accessibility_name = bouton_pause.tooltip_text


## Le chiffre et la plaque dorée montrent la vitesse en cours.
func presenter_vitesse(rapide: bool) -> void:
	bouton_vitesse.icon = VITESSE_RAPIDE if rapide else VITESSE_NORMALE
	bouton_vitesse.tooltip_text = "Revenir à la vitesse normale (V)" if rapide else "Accélérer les vagues (V)"
	bouton_vitesse.accessibility_name = bouton_vitesse.tooltip_text


func _construire_commandes(ligne: HBoxContainer, joueur: String) -> void:
	var commandes: HBoxContainer = HBoxContainer.new()
	commandes.theme_type_variation = &"HudRangeeCommandes"
	ligne.add_child(commandes)
	_commandes = commandes
	_joueur = _pictogramme(commandes, 3, joueur, &"HudJoueur", 35)
	_construire_audio(commandes)
	bouton_vitesse = _touche(commandes, VITESSE_NORMALE, "")
	presenter_vitesse(false)
	bouton_pause = _touche(commandes, PAUSE, "Pause (P)")
	bouton_pause.hide()
	_menu = _touche(commandes, MENU, "Menu de partie")
	_menu.pressed.connect(menu_demande.emit)
