extends ColorRect
## Bilan du versus, selon royal-end dans app/versus/page.tsx.

@export_file("*.png") var icone_trophee: String
@export_file("*.png") var icone_defaite: String
@export_file("*.svg") var filigrane: String
@export_file("*.png") var bouton_dore: String


func _ready() -> void:
	HabillageBataille.habiller_bilan(filigrane, bouton_dore)
	resized.connect(_adapter)
	%MargesDuel.minimum_size_changed.connect(_adapter)


func presenter(gagnant: String, joueur: String, vague: int, vue: VersusViewDto) -> void:
	var victoire: bool = gagnant == joueur
	%Illustration.visible = not gagnant.is_empty()
	%Explication.visible = not gagnant.is_empty()
	if gagnant.is_empty():
		%EndTitle.theme_type_variation = &"TitreConseil"
		%EndTitle.text = "Le duel est terminé"
	else:
		%Illustration.texture = TextureCache.get_texture(icone_defaite)
		if victoire:
			%Illustration.texture = TextureCache.icone_cour(TextureCache.get_texture(icone_trophee), 3)
		%EndTitle.theme_type_variation = &"DuelGagne" if victoire else &"DuelPerdu"
		%EndTitle.text = "Victoire !" if victoire else "Défaite"
		%Explication.text = "Ton château a tenu plus longtemps." if victoire else "Ton château est tombé le premier."
	# Une reprise par code fournit seulement la vague maximale, sans les scores.
	%EndSummary.text = "Duel terminé à la vague %d." % vague if vague > 0 else ""
	if vue != null and vue.status == "FINISHED" and vue.board != null and vue.opponent != null:
		%EndSummary.text = "Toi : vague %d, %d tués — %s : vague %d, %d tués" % [
			vue.board.wave, vue.score, vue.opponent.username, vue.opponent.wave, vue.opponent.score]
	%EndSummary.visible = not %EndSummary.text.is_empty()
	if not visible:
		show()
		%DefilementDuel.scroll_vertical = 0
	_adapter()


func _adapter() -> void:
	%MargesDuel.theme_type_variation = &"MargesDuelEtroit" if size.x <= 520 else &"MargesBilan"
	var hauteur: float = %MargesDuel.get_combined_minimum_size().y
	%DefilementDuel.custom_minimum_size = Vector2(minf(400, size.x * 0.92), minf(hauteur, size.y * 0.94))
