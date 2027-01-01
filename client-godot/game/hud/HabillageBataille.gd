class_name HabillageBataille
extends RefCounted
## Décline les styles de frontend-web/app/battle.css dans le thème commun.

const DOSSIER: String = "res://assets/hud"


static func charger(dossier: String = DOSSIER) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme.has_stylebox("panel", "PanneauBataille"):
		return
	_police(theme, dossier, "Grenze", ["TitreBataille", "VagueBataille", "LancementBataille",
		"ModeBataille", "OrBataille", "TitreConseil", "CommandeAtlas", "TitreAtlas", "NomFanion", "SortieAccueil", "NouvelleSurvie", "TitreBonus"])
	_police(theme, dossier, "Geist", ["DetailsBataille", "Rubrique", "CommandeBataille", "PhaseBataille",
		"RepliqueConseil", "TexteBilan", "DescriptionRenfort", "CommandeBilan", "ErreurBilan",
		"ChoixBonus", "LegendeAtlas"])
	_bonus(theme)
	var panneau: StyleBoxTexture = _cadre(dossier.path_join("panel.png"), 30, 8)
	if panneau != null:
		panneau.content_margin_left = 12
		panneau.content_margin_right = 12
		theme.set_stylebox("panel", "PanneauBataille", panneau)
		var entete: StyleBoxTexture = panneau.duplicate()
		entete.content_margin_top = 2
		entete.content_margin_bottom = 2
		theme.set_stylebox("panel", "EnteteBataille", entete)
	var case_normale: StyleBoxTexture = _cadre(dossier.path_join("slot.png"), 12, 4)
	var active: StyleBoxTexture = _cadre(dossier.path_join("active.png"), 18, 4)
	var lancement: StyleBoxTexture = _cadre(dossier.path_join("btn-crimson.png"), 8, 6)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var survol: bool = etat != "normal" and etat != "disabled"
		var touche: StyleBoxTexture = active if survol else case_normale
		if touche != null:
			theme.set_stylebox(etat, "CommandeBataille", touche)
		var cramoisi: StyleBoxTexture = lancement
		if etat == "hover":
			cramoisi = _cadre(dossier.path_join("btn-crimson-hover.png"), 8, 6)
		elif etat == "pressed" or etat == "hover_pressed":
			cramoisi = _cadre(dossier.path_join("btn-crimson-down.png"), 8, 6)
		if cramoisi != null:
			theme.set_stylebox(etat, "LancementBataille", cramoisi)
	var fond: StyleBoxFlat = StyleBoxFlat.new()
	fond.bg_color = Color("080e1a")
	theme.set_stylebox("panel", "EcranBataille", fond)


static func habiller_bilan(filigrane: String, bouton_dore: String) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	var ornement: StyleBoxTexture = _cadre(filigrane, 43, 0)
	if ornement != null:
		theme.set_stylebox("panel", "CadreBilan", ornement)
	var bouton: StyleBoxTexture = _cadre(bouton_dore, 5, 6)
	if bouton == null:
		return
	var survol: StyleBoxTexture = bouton.duplicate()
	survol.modulate_color = Color(1.13, 1.13, 1.13)
	theme.set_stylebox("normal", "NouvelleSurvie", bouton)
	theme.set_stylebox("pressed", "NouvelleSurvie", bouton)
	theme.set_stylebox("hover", "NouvelleSurvie", survol)
	theme.set_stylebox("hover_pressed", "NouvelleSurvie", survol)


static func _bonus(theme: Theme) -> void:
	var fond: StyleBoxFlat = StyleBoxFlat.new()
	fond.bg_color = Color("15272c")
	fond.set_border_width_all(2)
	fond.border_color = Color("edc372")
	fond.set_content_margin_all(10)
	theme.set_stylebox("panel", "BandeauBonus", fond)
	# Le filet et le reflet intérieur de .kcd-btn restent fixes quand le texte élargit la touche.
	var tuile: Image = Image.create_empty(8, 56, false, Image.FORMAT_RGBA8)
	tuile.fill(Color("b8945e"))
	tuile.fill_rect(Rect2i(1, 1, 6, 54), Color("142126"))
	tuile.fill_rect(Rect2i(2, 2, 4, 1), Color("58686c"))
	for ligne: int in range(3, 53):
		var teinte: Color = Color("314b54").lerp(Color("243b47"), (ligne - 3) / 24.0)
		if ligne >= 28:
			teinte = Color("1e303b").lerp(Color("182433"), (ligne - 28) / 24.0)
		tuile.fill_rect(Rect2i(3, ligne, 2, 1), teinte)
	var touche: StyleBoxTexture = StyleBoxTexture.new()
	touche.texture = ImageTexture.create_from_image(tuile)
	touche.set_texture_margin_all(3)
	touche.set_content_margin_all(5)
	touche.content_margin_left = 9
	touche.content_margin_right = 9
	theme.set_stylebox("normal", "ChoixBonus", touche)
	var survol: StyleBoxTexture = touche.duplicate()
	survol.modulate_color = Color(1.16, 1.16, 1.16)
	for etat: String in ["hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(etat, "ChoixBonus", survol)
	var attente: StyleBoxTexture = touche.duplicate()
	attente.modulate_color = Color(0.77, 0.77, 0.77)
	theme.set_stylebox("disabled", "ChoixBonus", attente)


static func _cadre(chemin: String, bord: int, marge: int) -> StyleBoxTexture:
	var texture: Texture2D = TextureCache.get_texture(chemin)
	if texture == null:
		return null
	var cadre: StyleBoxTexture = StyleBoxTexture.new()
	cadre.texture = texture
	cadre.set_texture_margin_all(bord)
	cadre.set_content_margin_all(marge)
	return cadre


static func _police(theme: Theme, dossier: String, nom: String, variantes: Array[String]) -> void:
	var chemin: String = dossier.path_join(nom + ".woff2")
	# L’export contient la ressource .fontdata et le remappage. Le fichier
	# .woff2 brut n’est pas nécessairement disponible via FileAccess.
	if not ResourceLoader.exists(chemin):
		return
	var police: Font = ResourceLoader.load(chemin) as Font
	if police == null:
		return
	for variante: String in variantes:
		theme.set_font("font", variante, police)
