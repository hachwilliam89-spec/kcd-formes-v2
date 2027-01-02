class_name HabillageBataille
extends RefCounted
## Décline les styles de frontend-web/app/battle.css dans le thème commun.

const DOSSIER: String = "res://assets/hud"


static func charger(dossier: String = DOSSIER) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme.has_stylebox("panel", "PanneauBataille"):
		return
	_police(theme, dossier, "Grenze", ["TitreBataille", "VagueBataille", "LancementBataille",
		"ModeBataille", "OrBataille", "TitreConseil", "CommandeAtlas", "TitreAtlas", "NomFanion", "SortieAccueil", "TitreBonus",
		"HeadingLabel", "TitleLabel"])
	_police(theme, dossier, "Alegreya", ["DetailsBataille", "Rubrique", "CommandeBataille", "PhaseBataille",
		"RepliqueConseil", "TexteBilan", "ErreurBilan", "LegendeAtlas", "LienConseils",
		"TexteInfobulle", "SmallButton", "SmallLabel", "LineEdit", "ChatLog"])
	_curseur(theme)
	var panneau: StyleBoxTexture = _cadre(dossier.path_join("panel.png"), 30, 8)
	if panneau != null:
		panneau.content_margin_left = 12
		panneau.content_margin_right = 12
		theme.set_stylebox("panel", "PanneauBataille", panneau)
		var entete: StyleBoxTexture = panneau.duplicate()
		entete.content_margin_top = 2
		entete.content_margin_bottom = 2
		theme.set_stylebox("panel", "EnteteBataille", entete)
	var case_normale: StyleBoxTexture = _cadre(dossier.path_join("slot.png"), 12, 6)
	var active: StyleBoxTexture = _cadre(dossier.path_join("active.png"), 18, 6)
	var lancement: StyleBoxTexture = _cadre(dossier.path_join("btn-crimson.png"), 8, 6)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var survol: bool = etat != "normal" and etat != "disabled"
		var touche: StyleBoxTexture = active if survol else case_normale
		if touche != null:
			touche.content_margin_left = 10
			touche.content_margin_right = 10
			theme.set_stylebox(etat, "CommandeBataille", touche)
			theme.set_stylebox(etat, "SmallButton", touche)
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


## Curseurs de réglage : rail sombre, partie réglée et bouton dorés (`accent-color`).
static func _curseur(theme: Theme) -> void:
	var rail: StyleBoxFlat = StyleBoxFlat.new()
	rail.bg_color = Color("3b3b3b")
	rail.set_corner_radius_all(4)
	rail.content_margin_top = 4
	rail.content_margin_bottom = 4
	var regle: StyleBoxFlat = rail.duplicate()
	regle.bg_color = Color("edb64a")
	theme.set_stylebox("slider", "HSlider", rail)
	theme.set_stylebox("grabber_area", "HSlider", regle)
	theme.set_stylebox("grabber_area_highlight", "HSlider", regle)
	var bouton: GradientTexture2D = GradientTexture2D.new()
	bouton.width = 16
	bouton.height = 16
	bouton.fill = GradientTexture2D.FILL_RADIAL
	bouton.fill_from = Vector2(0.5, 0.5)
	bouton.fill_to = Vector2(1, 0.5)
	bouton.gradient = Gradient.new()
	bouton.gradient.offsets = PackedFloat32Array([0.9, 1.0])
	bouton.gradient.colors = PackedColorArray([Color("edb64a"), Color("edb64a", 0)])
	for etat: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(etat, "HSlider", bouton)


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
		theme.set_font("normal_font" if variante == "ChatLog" else "font", variante, police)
