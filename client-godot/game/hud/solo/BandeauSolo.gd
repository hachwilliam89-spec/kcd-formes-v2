class_name BandeauSolo
extends Hud
## Bandeau de la survie solo (BattleHeader) : château, vague, or, son, pause et menu.

signal menu_demande

const SON: Texture2D = preload("res://game/hud/solo/icones/son.svg")
const MENU: Texture2D = preload("res://game/hud/solo/icones/menu.svg")
const PAUSE: Texture2D = preload("res://game/hud/solo/icones/pause.svg")
const REPRENDRE: Texture2D = preload("res://game/hud/solo/icones/reprendre.svg")
const SON_COUPE: Texture2D = preload("res://game/hud/solo/icones/son-coupe.svg")
const VITESSE_NORMALE: Texture2D = preload("res://game/hud/solo/icones/vitesse-normale.svg")
const VITESSE_RAPIDE: Texture2D = preload("res://game/hud/solo/icones/vitesse-rapide.svg")

var bouton_pause: Button
var bouton_vitesse: Button
var _blason: TextureRect
var _vie: VBoxContainer
var _mode: HBoxContainer
var _joueur: HBoxContainer
var _banniere: TextureRect
var _tresor: HBoxContainer
var _volume: HSlider
var _son: Button
var _menu: Button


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
	ligne.anchor_right = 1
	ligne.anchor_top = 0.5
	ligne.anchor_bottom = 0.5
	ligne.grow_vertical = Control.GROW_DIRECTION_BOTH
	_construire_chateau(ligne, mode)
	ligne.add_child(_spacer())
	_construire_commandes(ligne, joueur)
	_construire_banniere(cadre)
	_construire_tresor(cadre)


func adapter(mesures: MesuresSolo) -> void:
	_blason.custom_minimum_size = Vector2(mesures.blason, mesures.blason * 34 / 32)
	_vie.custom_minimum_size.x = mesures.vie
	_bar.custom_minimum_size.y = mesures.jauge
	_mode.visible = mesures.mode_visible
	_joueur.visible = mesures.joueur_visible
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


func _construire_chateau(ligne: HBoxContainer, mode: String) -> void:
	_blason = _icone(_region("crests", maxi(0, _catalog.duches.find(_carte)), _catalog.duches.size()), Vector2.ZERO)
	ligne.add_child(_blason)
	_vie = VBoxContainer.new()
	_vie.theme_type_variation = &"HudVie"
	_vie.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(_vie)
	var mesures_vie: HBoxContainer = HBoxContainer.new()
	_vie.add_child(mesures_vie)
	_texte(mesures_vie, "Château", &"HudTitre")
	mesures_vie.add_child(_spacer())
	_hp = _texte(mesures_vie, "", &"HudPv")
	_bar = CastleBar.new()
	_vie.add_child(_bar)
	_mode = _pictogramme(ligne, 0, mode, &"HudMode", 31)


func _construire_banniere(cadre: Control) -> void:
	_banniere = _icone(_texture("banner"), Vector2.ZERO)
	_banniere.stretch_mode = TextureRect.STRETCH_SCALE
	_banniere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(_banniere)
	_banniere.set_anchors_preset(Control.PRESET_CENTER)
	var titres: VBoxContainer = VBoxContainer.new()
	titres.theme_type_variation = &"HudSerre"
	titres.alignment = BoxContainer.ALIGNMENT_CENTER
	_banniere.add_child(titres)
	titres.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titres.offset_bottom = -5
	_wave = _texte(titres, "", &"HudVague")
	_phase = _texte(titres, "PRÉPARATION", &"HudPhase")


func _construire_tresor(cadre: Control) -> void:
	_tresor = HBoxContainer.new()
	_tresor.theme_type_variation = &"HudSerre"
	_tresor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(_tresor)
	_tresor.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_tresor.grow_vertical = Control.GROW_DIRECTION_BOTH
	_tresor.add_child(_icone(_texture("coin"), Vector2(46, 40)))
	_gold = _texte(_tresor, "", &"HudOr")


func _construire_commandes(ligne: HBoxContainer, joueur: String) -> void:
	var commandes: HBoxContainer = HBoxContainer.new()
	commandes.theme_type_variation = &"HudRangeeCommandes"
	ligne.add_child(commandes)
	_joueur = _pictogramme(commandes, 3, joueur, &"HudJoueur", 35)
	_volume = HSlider.new()
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.tooltip_text = "Volume général"
	_volume.accessibility_name = _volume.tooltip_text
	_volume.value = Sound.volume * 100
	_volume.value_changed.connect(func(valeur: float) -> void: Sound.set_volume(valeur / 100))
	var audio: HBoxContainer = HBoxContainer.new()
	audio.theme_type_variation = &"HudRangeeSerree"
	commandes.add_child(audio)
	audio.add_child(_volume)
	_son = _touche(audio, SON, "Couper le son")
	_son.pressed.connect(func() -> void: Sound.set_muted(not Sound.muted))
	Sound.changed.connect(_presenter_son)
	_presenter_son()
	bouton_vitesse = _touche(commandes, VITESSE_NORMALE, "")
	presenter_vitesse(false)
	bouton_pause = _touche(commandes, PAUSE, "Pause (P)")
	bouton_pause.hide()
	_menu = _touche(commandes, MENU, "Menu de partie")
	_menu.pressed.connect(menu_demande.emit)


func _presenter_son() -> void:
	_son.icon = SON_COUPE if Sound.muted else SON
	_son.tooltip_text = "Réactiver le son" if Sound.muted else "Couper le son"
	_son.accessibility_name = _son.tooltip_text


func _touche(parent: Control, symbole: Texture2D, role: String) -> Button:
	var touche: Button = Button.new()
	touche.theme_type_variation = &"HudTouche"
	touche.icon = symbole
	touche.tooltip_text = role
	touche.accessibility_name = role
	touche.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(touche)
	return touche


func _pictogramme(parent: Control, indice: int, texte: String, style: StringName, cote: float) -> HBoxContainer:
	var groupe: HBoxContainer = HBoxContainer.new()
	groupe.theme_type_variation = &"HudRangeeSerree"
	parent.add_child(groupe)
	groupe.add_child(_icone(_region("../accueil/icons", indice, 12), Vector2.ONE * cote))
	_texte(groupe, texte, style)
	return groupe


func _region(planche: String, indice: int, colonnes: int) -> AtlasTexture:
	return extrait(_texture(planche), indice, colonnes)
