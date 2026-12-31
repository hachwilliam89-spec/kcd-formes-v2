class_name HabillageBataille
extends RefCounted
## Décline les styles de frontend-web/app/battle.css dans le thème commun.

const DOSSIER: String = "res://assets/hud"
const DOSSIER_BILAN: String = "res://assets/bilan_solo"


static func charger(dossier: String = DOSSIER) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme.has_stylebox("panel", "PanneauBataille"):
		return
	_police(theme, dossier, "Grenze", ["TitreBataille", "VagueBataille", "LancementBataille",
		"ModeBataille", "OrBataille", "TitreConseil", "CommandeAtlas", "TitreAtlas", "SortieAccueil", "NouvelleSurvie"])
	_police(theme, dossier, "Geist", ["DetailsBataille", "Rubrique", "CommandeBataille", "PhaseBataille",
		"RepliqueConseil", "TexteBilan", "DescriptionRenfort", "CommandeBilan", "ErreurBilan"])
	_habiller_bilan(theme)
	var panneau: StyleBoxTexture = _cadre(dossier, "panel", 30, 8)
	if panneau != null:
		panneau.content_margin_left = 12
		panneau.content_margin_right = 12
		theme.set_stylebox("panel", "PanneauBataille", panneau)
		var entete: StyleBoxTexture = panneau.duplicate()
		entete.content_margin_top = 2
		entete.content_margin_bottom = 2
		theme.set_stylebox("panel", "EnteteBataille", entete)
	var case_normale: StyleBoxTexture = _cadre(dossier, "slot", 12, 4)
	var active: StyleBoxTexture = _cadre(dossier, "active", 18, 4)
	var lancement: StyleBoxTexture = _cadre(dossier, "btn-crimson", 8, 6)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var survol: bool = etat != "normal" and etat != "disabled"
		var touche: StyleBoxTexture = active if survol else case_normale
		if touche != null:
			theme.set_stylebox(etat, "CommandeBataille", touche)
		var cramoisi: StyleBoxTexture = lancement
		if etat == "hover":
			cramoisi = _cadre(dossier, "btn-crimson-hover", 8, 6)
		elif etat == "pressed" or etat == "hover_pressed":
			cramoisi = _cadre(dossier, "btn-crimson-down", 8, 6)
		if cramoisi != null:
			theme.set_stylebox(etat, "LancementBataille", cramoisi)
	var fond: StyleBoxFlat = StyleBoxFlat.new()
	fond.bg_color = Color("080e1a")
	theme.set_stylebox("panel", "EcranBataille", fond)


static func _habiller_bilan(theme: Theme) -> void:
	var ornement: StyleBoxTexture = _cadre(DOSSIER_BILAN, "filigrane", 43, 0, ".svg")
	if ornement != null:
		theme.set_stylebox("panel", "CadreBilan", ornement)
	var bouton: StyleBoxTexture = _cadre(DOSSIER_BILAN, "btn-gold", 5, 6)
	if bouton == null:
		return
	var survol: StyleBoxTexture = bouton.duplicate()
	survol.modulate_color = Color(1.13, 1.13, 1.13)
	theme.set_stylebox("normal", "NouvelleSurvie", bouton)
	theme.set_stylebox("pressed", "NouvelleSurvie", bouton)
	theme.set_stylebox("hover", "NouvelleSurvie", survol)
	theme.set_stylebox("hover_pressed", "NouvelleSurvie", survol)


static func _cadre(dossier: String, nom: String, bord: int, marge: int, extension: String = ".png") -> StyleBoxTexture:
	var texture: Texture2D = TextureCache.get_texture(dossier.path_join(nom + extension))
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
