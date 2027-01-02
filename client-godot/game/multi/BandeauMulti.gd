class_name BandeauMulti
extends Hud
## Bandeau du jeu à deux : celui du solo, avec le revenu du duel et sans pause ni vitesse.
## Il se range aussi en colonne, à gauche d'un plateau très large.

signal menu_demande

const DUREE_COMPTE: float = 0.35
const TOUCHE_CHATEAU: Color = Color(1.9, 0.75, 0.7)
const HAUTEUR_RUBAN: float = 84.0 / 416.0
## Or à cinq chiffres, atteint en fin de longue partie.
const OR_RESERVE: String = "00000"
## Bas des commandes superposées quand le bandeau est en colonne.
## Un pseudo plus long se coupe plutôt que de pousser le trésor.
const LARGEUR_PSEUDO: float = 130.0
const PAS_COLONNE: float = 40.0

## Or affiché : il rejoint l'or réel en comptant, sauf quand les animations sont réduites.
var or_affiche: float = -1:
	set(valeur):
		or_affiche = valeur
		_gold.text = str(roundi(valeur))

var _ligne: BoxContainer
var _commandes: HBoxContainer
var _joueur: HBoxContainer
var _pseudo: Label
var _revenu: Label
var _menu: Button
var _montre_joueur: bool = false
var _montre_volume: bool = false
var _revenu_lisible: bool = true
var _vague: int = -1
var _pv_connus: int = -1
var _compte: Tween
var _alerte: Tween


func construire(catalogue: VisualCatalog, mode: String, joueur: String) -> void:
	_catalog = catalogue
	# Le blason et la bannière débordent du cadre : ils ne doivent pas l'agrandir.
	var cadre: Control = Control.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cadre)
	_ligne = BoxContainer.new()
	_ligne.theme_type_variation = &"HudRangee"
	_ligne.resized.connect(_faire_place)
	cadre.add_child(_ligne)
	_construire_chateau(_ligne, mode, 2 if mode == "Versus" else 1)
	var espace: Control = _spacer()
	espace.size_flags_vertical = SIZE_EXPAND_FILL
	_ligne.add_child(espace)
	_commandes = HBoxContainer.new()
	_commandes.theme_type_variation = &"HudRangeeCommandes"
	_ligne.add_child(_commandes)
	_joueur = _pictogramme(_commandes, 3, joueur, &"HudJoueur", 35)
	_pseudo = _joueur.get_child(-1)
	_pseudo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_construire_audio(_commandes)
	_menu = _touche(_commandes, MENU, "Menu de partie")
	_menu.pressed.connect(menu_demande.emit)
	_construire_banniere(cadre)
	_phase.text = "EN COMBAT"
	_construire_tresor(cadre)
	_revenu = _texte(_tresor, "", &"DuelRevenu")
	_revenu.mouse_filter = Control.MOUSE_FILTER_PASS
	_revenu.tooltip_text = "Or gagné à chaque vague. Tes envois l’augmentent."


func terrain(carte: String) -> void:
	_carte = carte
	_blasonner()


func adapter(mesures: MesuresMulti) -> void:
	_blason.visible = mesures.large
	_blason.custom_minimum_size = Vector2(mesures.blason, mesures.blason * 34 / 32)
	_vie.custom_minimum_size.x = mesures.vie
	_bar.custom_minimum_size.y = mesures.jauge
	_mode.visible = mesures.mode_visible
	_montre_joueur = mesures.joueur_visible and not mesures.vertical
	_joueur.visible = _montre_joueur
	var naturelle: float = _pseudo.get_theme_font(&"font").get_string_size(
		_pseudo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _pseudo.get_theme_font_size(&"font_size")).x
	_pseudo.custom_minimum_size.x = minf(ceilf(naturelle) + 2, LARGEUR_PSEUDO)
	_montre_volume = mesures.volume > 0
	_volume.visible = _montre_volume
	_volume.custom_minimum_size.x = mesures.volume
	_piece.custom_minimum_size = Vector2(46, 40) if mesures.large else Vector2(26, 23)
	# Une rangée courte n'a pas la place du revenu.
	_revenu_lisible = mesures.large or (not mesures.vertical and mesures.taille.x >= 800)
	_revenu.visible = _revenu_lisible
	for touche: Button in [_son, _menu]:
		touche.custom_minimum_size = Vector2.ONE * mesures.touche
	_ligne.vertical = mesures.vertical
	_commandes.alignment = BoxContainer.ALIGNMENT_END
	if mesures.vertical:
		_ranger_en_colonne(mesures)
	else:
		_ranger_en_ligne(mesures)
	_faire_place()


func _ranger_en_ligne(mesures: MesuresMulti) -> void:
	_ligne.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_ligne.grow_vertical = Control.GROW_DIRECTION_BOTH
	var hauteur: float = maxf(mesures.banniere * HAUTEUR_RUBAN, 0.0 if mesures.large else 40.0)
	# En portrait, le trésor et les deux touches tiennent à droite d'une bannière décalée.
	var centre: float = -26.0 if mesures.portrait else 0.0
	_placer(_banniere, Vector2(0.5, 0.5), Rect2(centre - mesures.banniere * 0.5, -hauteur * 0.5, mesures.banniere, hauteur))
	_tresor.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_tresor.grow_horizontal = Control.GROW_DIRECTION_END
	_tresor.grow_vertical = Control.GROW_DIRECTION_BOTH
	# La pièce se termine 2 px avant le montant, lui-même calé sur la bannière.
	_tresor.offset_left = centre + mesures.banniere * 0.5 + 2


func _ranger_en_colonne(mesures: MesuresMulti) -> void:
	_placer(_banniere, Vector2(0.5, 0), Rect2(-mesures.banniere * 0.5, -2, mesures.banniere, 40))
	_ligne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ligne.offset_top = PAS_COLONNE + 2
	_tresor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_tresor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tresor.offset_bottom = -5


func _placer(element: Control, ancre: Vector2, zone: Rect2) -> void:
	element.anchor_left = ancre.x
	element.anchor_right = ancre.x
	element.anchor_top = ancre.y
	element.anchor_bottom = ancre.y
	element.offset_left = zone.position.x
	element.offset_right = zone.end.x
	element.offset_top = zone.position.y
	element.offset_bottom = zone.end.y


func show_state(gold: int, castle_hp: int, castle_max_hp: int, wave: int) -> void:
	_compter(gold)
	if _pv_connus > castle_hp:
		_eclairer(_vie, TOUCHE_CHATEAU)
	_pv_connus = castle_hp
	set_castle(castle_hp, castle_max_hp)
	_alerter(castle_hp > 0 and _bar.ratio <= LOW_HP)
	if _vague != -1 and wave > _vague:
		_annoncer_vague()
	_vague = wave
	set_wave(wave)


## Une nouvelle partie ne compte pas depuis l'or de la précédente.
func recommencer() -> void:
	_vague = -1
	_pv_connus = -1
	or_affiche = -1
	_gold.text = ""
	_alerter(false)


func revenu(valeur: int) -> void:
	var texte: String = "+%d / vague" % valeur
	# Le revenu arrive à chaque tick : ne refaire la mise en page que s'il change.
	if texte == _revenu.text:
		return
	_revenu.text = texte
	_faire_place()


## Quand le trésor et les commandes se rejoindraient, le pseudo s'efface, puis le volume
## (le bouton du son reste), puis le revenu.
func _faire_place() -> void:
	if _ligne.vertical:
		return
	_joueur.visible = _montre_joueur
	_volume.visible = _montre_volume
	_revenu.visible = _revenu_lisible
	for element: Control in [_joueur, _volume, _revenu]:
		if _tient_en_ligne():
			return
		element.hide()


func _tient_en_ligne() -> bool:
	var chiffres: float = _gold.get_theme_font(&"font").get_string_size(
		OR_RESERVE, HORIZONTAL_ALIGNMENT_LEFT, -1, _gold.get_theme_font_size(&"font_size")).x
	var tresor: float = _tresor.get_combined_minimum_size().x + maxf(chiffres - _gold.get_minimum_size().x, 0)
	var libre: float = _ligne.size.x * 0.5 - _tresor.offset_left
	return tresor + _commandes.get_combined_minimum_size().x + 12 <= libre


func _compter(gold: int) -> void:
	if _compte != null:
		_compte.kill()
	if MouvementReduit.actif or or_affiche < 0 or not is_inside_tree():
		or_affiche = gold
		return
	_compte = create_tween()
	_compte.tween_property(self, "or_affiche", float(gold), DUREE_COMPTE)


func _eclairer(element: CanvasItem, teinte: Color) -> void:
	if MouvementReduit.actif:
		return
	element.modulate = teinte
	element.create_tween().tween_property(element, "modulate", Color.WHITE, 0.3)


func _annoncer_vague() -> void:
	if MouvementReduit.actif:
		return
	_banniere.pivot_offset = _banniere.size * 0.5
	_banniere.scale = Vector2.ONE * 1.14
	var rebond: Tween = _banniere.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rebond.tween_property(_banniere, "scale", Vector2.ONE, 0.45)


## La jauge bat lentement tant que le château menace de tomber.
func _alerter(active: bool) -> void:
	if active == (_alerte != null):
		return
	if _alerte != null:
		_alerte.kill()
		_alerte = null
		_bar.modulate = Color.WHITE
	elif not MouvementReduit.actif:
		_alerte = _bar.create_tween().set_loops()
		_alerte.tween_property(_bar, "modulate", Color(1.5, 1.3, 1.3), 0.45)
		_alerte.tween_property(_bar, "modulate", Color.WHITE, 0.45)
