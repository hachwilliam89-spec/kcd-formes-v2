class_name LigneClassement
extends PanelContainer
## Un joueur du classement : médaille pour les trois premiers, nom et meilleure vague.

const MEDAILLES: Array[Color] = [Color("ffcf4a"), Color("cfd8e6"), Color("d98c4f")]
const MOI: Color = Color("ffdc76")
const TEXTE_MEDAILLE: Color = Color("2a1a12")
const FOND_PAIR: Color = Color("ffffff0a")
const FOND_MOI: Color = Color("54202ea0")


func presenter(joueur: LeaderboardDto.Entry, moi: bool) -> void:
	add_theme_stylebox_override("panel", _fond(joueur.rank, moi))
	var ligne: HBoxContainer = HBoxContainer.new()
	add_child(ligne)
	ligne.add_child(_medaille(joueur.rank, moi))
	var nom: Label = _ecrire(joueur.username, moi)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ligne.add_child(nom)
	ligne.add_child(_ecrire("vague %d" % joueur.best_wave, moi or joueur.rank <= MEDAILLES.size()))


func _fond(rang: int, moi: bool) -> StyleBoxFlat:
	var fond: StyleBoxFlat = StyleBoxFlat.new()
	fond.bg_color = FOND_PAIR if rang % 2 == 1 else Color.TRANSPARENT
	fond.content_margin_left = 4.0
	fond.content_margin_right = 6.0
	if moi:
		fond.bg_color = FOND_MOI
		fond.border_color = MOI
		fond.border_width_left = 2
	return fond


func _medaille(rang: int, moi: bool) -> Label:
	var medaille: Label = _ecrire(str(rang), moi)
	medaille.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medaille.custom_minimum_size.x = 22.0
	# Toutes les lignes ont la hauteur d’une médaille, sinon la liste couperait la dernière.
	var disque: StyleBoxFlat = StyleBoxFlat.new()
	disque.border_width_bottom = 1
	medaille.add_theme_stylebox_override("normal", disque)
	if rang > MEDAILLES.size():
		disque.draw_center = false
		disque.border_color = Color.TRANSPARENT
		return medaille
	disque.bg_color = MEDAILLES[rang - 1]
	disque.border_color = MEDAILLES[rang - 1].darkened(0.35)
	disque.set_corner_radius_all(3)
	disque.corner_detail = 1
	medaille.add_theme_color_override("font_color", TEXTE_MEDAILLE)
	return medaille


func _ecrire(texte: String, en_avant: bool) -> Label:
	var etiquette: Label = Label.new()
	etiquette.text = texte
	etiquette.theme_type_variation = &"DetailsBataille"
	if en_avant:
		etiquette.add_theme_color_override("font_color", MOI)
	return etiquette
