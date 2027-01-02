class_name BilanMulti
extends Control
## Fin d'une partie à deux : victoire ou défaite et score du duel, ou vague atteinte en coop.

const LARGEUR: float = 620
const COURONNE: int = 3
## Sous cette hauteur, les deux choix se placent côte à côte.
const BAS: float = 520

## Ambiance du panorama derrière le bilan : lumineuse, éteinte ou neutre.
const AMBIANCES: Dictionary[StringName, Color] = {
	&"FinVictoire": Color(0.86, 0.8, 0.7), &"FinDefaite": Color(0.42, 0.28, 0.36), &"FinNeutre": Color(0.5, 0.52, 0.66),
}

@export_file("*.png") var icone_trophee: String
@export_file("*.png") var icone_defaite: String


func _ready() -> void:
	ThemeAccueil.adoucir_textes(self, true)
	resized.connect(_adapter)
	%MargesDuel.minimum_size_changed.connect(_adapter)
	visibility_changed.connect(_teinter)


func presenter_coop(vague: int) -> void:
	_intituler("Le château est tombé", &"FinDefaite", icone_defaite)
	%Explication.text = "Vous avez tenu jusqu’à la vague %d." % vague if vague > 0 else "La partie est terminée."
	%Tableau.hide()
	%Replay.text = "Nouvelle partie"
	_ouvrir()


func presenter(gagnant: String, joueur: String, vague: int, vue: VersusViewDto) -> void:
	var victoire: bool = gagnant == joueur
	%Explication.text = "Duel terminé à la vague %d." % vague if vague > 0 else ""
	if gagnant.is_empty():
		_intituler("Le duel est terminé", &"FinNeutre", "")
	elif victoire:
		_intituler("Victoire !", &"FinVictoire", icone_trophee)
		%Explication.text = "Ton château a tenu plus longtemps."
	else:
		_intituler("Défaite", &"FinDefaite", icone_defaite)
		%Explication.text = "Ton château est tombé le premier."
	# Une reprise par code fournit seulement la vague maximale, sans les scores.
	%Tableau.visible = vue != null and vue.status == "FINISHED" and vue.board != null and vue.opponent != null
	if %Tableau.visible:
		_remplir(vue)
	_ouvrir()


func _intituler(titre: String, style: StringName, image: String) -> void:
	%EndTitle.text = titre
	%EndTitle.theme_type_variation = style
	%Illustration.visible = not image.is_empty()
	if image.is_empty():
		return
	%Illustration.texture = TextureCache.get_texture(image)
	if image == icone_trophee:
		%Illustration.texture = TextureCache.icone_cour(TextureCache.get_texture(image), COURONNE)


func _remplir(vue: VersusViewDto) -> void:
	for ancien: Node in %Tableau.get_children():
		%Tableau.remove_child(ancien)
		ancien.queue_free()
	var adverse: VersusViewDto.Opponent = vue.opponent
	_ajouter_ligne("Toi", "", adverse.username, &"FinNom")
	_ajouter_ligne(str(vue.board.wave), "Vague", str(adverse.wave), &"FinNombre")
	_ajouter_ligne(str(vue.score), "Ennemis tués", str(adverse.score), &"FinNombre")
	_ajouter_ligne(str(maxi(0, vue.board.castle_hp)), "PV du château", str(maxi(0, adverse.castle_hp)), &"FinNombre")


func _ajouter_ligne(moi: String, mesure: String, autre: String, style: StringName) -> void:
	for cellule: Array in [[moi, style], [mesure, &"FinMesure"], [autre, style]]:
		var libelle: Label = Label.new()
		libelle.text = cellule[0]
		libelle.theme_type_variation = cellule[1]
		libelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		libelle.texture_filter = TEXTURE_FILTER_LINEAR
		libelle.size_flags_horizontal = SIZE_EXPAND_FILL
		libelle.size_flags_vertical = SIZE_SHRINK_CENTER
		libelle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		libelle.custom_minimum_size.x = 84
		%Tableau.add_child(libelle)


func _teinter() -> void:
	%Decor.self_modulate = AMBIANCES.get(%EndTitle.theme_type_variation, AMBIANCES[&"FinNeutre"]) if visible else AMBIANCES[&"FinNeutre"]


func _ouvrir() -> void:
	%Explication.visible = not %Explication.text.is_empty()
	if not visible:
		show()
		%DefilementDuel.scroll_vertical = 0
		_apparaitre()
	_teinter()
	_adapter()


func _apparaitre() -> void:
	if MouvementReduit.actif:
		return
	var panneau: Control = %DefilementDuel.get_parent()
	panneau.modulate.a = 0
	panneau.create_tween().tween_property(panneau, "modulate:a", 1.0, 0.35)


func _adapter() -> void:
	var bas: bool = size.y < BAS
	%Illustration.custom_minimum_size = Vector2.ONE * (44.0 if bas else 96.0)
	%ChoixFin.vertical = not bas
	var hauteur: float = %MargesDuel.get_combined_minimum_size().y
	%DefilementDuel.custom_minimum_size = Vector2(minf(LARGEUR * clampf(size.y / 900, 1, 1.6), size.x * 0.94 - 60), minf(hauteur, size.y * 0.94 - 60))
