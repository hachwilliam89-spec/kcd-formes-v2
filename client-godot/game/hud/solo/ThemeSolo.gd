class_name ThemeSolo
extends RefCounted
## Traduit les mesures du HUD solo en variantes de thème. Les tailles suivent la
## fenêtre comme les `clamp()` du web : elles ne peuvent pas être figées dans
## theme.tres. Ce thème complète le thème du projet, sur le seul HUD solo.

const IVOIRE: Color = Color("fff1d2")
const OR: Color = Color("ffda90")
const ARDOISE: Color = Color("c3d0de")

var _theme: Theme = Theme.new()
var _dossier: String
var _mesures: MesuresSolo


static func construire(mesures: MesuresSolo, dossier: String) -> Theme:
	var fabrique: ThemeSolo = ThemeSolo.new()
	fabrique._dossier = dossier
	fabrique._mesures = mesures
	fabrique._textes()
	fabrique._cadres()
	fabrique._commandes()
	fabrique._espacements()
	fabrique._atelier()
	fabrique._aide()
	return fabrique._theme


func _textes() -> void:
	var m: MesuresSolo = _mesures
	_royal(&"HudTitre", m.titre, IVOIRE)
	_royal(&"HudTitreOr", m.titre, OR)
	_royal(&"HudVague", m.vague, Color("fff4bb"), 1.0)
	_royal(&"HudMode", 18, Color("bdcbdb"))
	_royal(&"HudJoueur", 20, IVOIRE)
	_royal(&"HudOr", m.or_, OR)
	_royal(&"HudCaseBestiaire", m.case_bestiaire, IVOIRE)
	_royal(&"HudCaseDefense", m.case_defense, IVOIRE)
	_geist(&"HudPv", m.pv, IVOIRE, 700, 1.35)
	_geist(&"HudPhase", m.phase, OR, 800, 1.2, 1.6)
	_geist(&"HudRubrique", 13, OR, 800, 1.2, 1.6)
	# Le moteur n'a que des corps entiers. Arrondis vers le bas, les paragraphes
	# passent à la ligne aux mêmes endroits que sur le web.
	_geist(&"HudTexte", floorf(m.texte), ARDOISE, 500, 1.35)
	_geist(&"HudFiche", floorf(m.fiche), ARDOISE, 500, 1.24 if m.court else 1.35)
	_geist(&"HudRole", floorf(m.role), ARDOISE, 500, 1.35)
	_geist(&"HudApercu", clampf(1.4 * m.taille.y / 100, 15, 26) if m.grand else 14.0, IVOIRE, 500, 1.35)
	_geist(&"HudIndication", clampf(1.4 * m.taille.y / 100, 15, 26) if m.grand else 14.0, ARDOISE, 500, 1.35)
	_geist(&"HudNouveau", 10, OR, 600, 1.2)
	_geist(&"HudPrix", m.prix, OR, 800, 1.2)
	_geist(&"HudVerrou", m.verrou, OR, 800, 1.2)
	_geist(&"HudRaccourci", 11, Color("c7d7e6"), 700, 1.2)
	_geist(&"HudChiffre", m.chiffres, Color("b9c9de"), 500, 1.35)
	_geist(&"HudValeur", m.chiffres, IVOIRE, 720, 1.35)
	_geist(&"HudAvis", 12, IVOIRE, 500, 1.35)
	_geist(&"HudGardien", 11, Color("ffb982"), 800, 1.2, 1.6)
	var filet: StyleBoxFlat = StyleBoxFlat.new()
	filet.draw_center = false
	filet.border_width_bottom = 1
	filet.border_color = Color("856038")
	# 12 px sous le titre, le filet, puis 4 px avant la liste.
	filet.content_margin_bottom = 17
	filet.expand_margin_bottom = -4
	filet.expand_margin_left = -4
	filet.expand_margin_right = -4
	filet.content_margin_top = clampf(0.9 * m.taille.y / 100, 4, 12)
	_variante(&"HudRubriqueDefenses", &"HudRubrique")
	_theme.set_stylebox(&"normal", &"HudRubriqueDefenses", filet)
	_variante(&"HudRubriqueBestiaire", &"HudRubrique")
	var filet_livre: StyleBoxFlat = filet.duplicate()
	if m.court:
		filet_livre.content_margin_top = 3
		filet_livre.content_margin_bottom = 8
	_theme.set_stylebox(&"normal", &"HudRubriqueBestiaire", filet_livre)


func _cadres() -> void:
	var panneau: Texture2D = _image("panel")
	_panneau(&"HudPanneau", CadreCss.creer(panneau, 30, 24, 14))
	_panneau(&"HudPanneauDuche", CadreCss.creer(panneau, 30, 24, 10), 10, 15)
	_panneau(&"HudPanneauEntete", CadreCss.creer(panneau, 30, 24, 10), 10 + _mesures.taille.x / 100, 10)
	_panneau(&"HudPanneauPied", CadreCss.creer(panneau, 30, 24, 10), 22, 10)
	_panneau(&"HudPortraitGardien", CadreCss.creer(panneau, 30, 24, 10))
	var plateau: CadreCss = CadreCss.creer(panneau, 18, 10, 6)
	plateau.rempli = false
	_panneau(&"HudCadrePlateau", plateau)
	var avis: StyleBoxFlat = StyleBoxFlat.new()
	avis.bg_color = Color("1b2836")
	avis.border_color = Color("c79953")
	avis.set_border_width_all(2)
	avis.content_margin_left = 14
	avis.content_margin_right = 14
	avis.content_margin_top = 6
	avis.content_margin_bottom = 6
	_panneau(&"HudPanneauAvis", avis)
	var etiquette: StyleBoxFlat = StyleBoxFlat.new()
	etiquette.bg_color = Color("691f2a")
	etiquette.set_content_margin_all(3)
	etiquette.content_margin_left = 8
	etiquette.content_margin_right = 8
	_panneau(&"HudEtiquetteGardien", etiquette)


func _commandes() -> void:
	var repos: CadreCss = CadreCss.creer(_image("slot"), 12, 12, 6)
	var actif: CadreCss = CadreCss.creer(_image("active"), 18, 18, 6)
	for variante: StringName in [&"HudCase", &"HudTouche", &"CommandeBataille"]:
		_variante(variante, &"Button")
		for etat: StringName in [&"normal", &"disabled"]:
			_theme.set_stylebox(etat, variante, repos)
		for etat: StringName in [&"hover", &"pressed", &"hover_pressed"]:
			_theme.set_stylebox(etat, variante, actif)
	_variante(&"HudCaseChoisie", &"Button")
	for etat: StringName in [&"normal", &"disabled", &"hover", &"pressed", &"hover_pressed"]:
		_theme.set_stylebox(etat, &"HudCaseChoisie", actif)
	_variante(&"HudLancement", &"Button")
	for etat: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var suffixe: String = ""
		if etat == &"hover":
			suffixe = "-hover"
		elif etat == &"pressed" or etat == &"hover_pressed":
			suffixe = "-down"
		var cadre: CadreCss = CadreCss.creer(_image("btn-crimson" + suffixe), 8, 14, 14)
		cadre.content_margin_left = 10 + _mesures.taille.x * 0.018
		cadre.content_margin_right = cadre.content_margin_left
		_theme.set_stylebox(etat, &"HudLancement", cadre)
	_theme.set_font(&"font", &"HudLancement", _police("Grenze", _mesures.lancement, 800, 1.04))
	_theme.set_font_size(&"font_size", &"HudLancement", roundi(_mesures.lancement))
	for couleur: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_disabled_color"]:
		_theme.set_color(couleur, &"HudLancement", IVOIRE)
	_theme.set_constant(&"h_separation", &"HudLancement", 12)
	_theme.set_constant(&"icon_max_width", &"HudLancement", 22)


func _espacements() -> void:
	_pile(&"HudColonne", roundi(_mesures.ecart))
	_pile(&"HudPanneauColonne", roundi(_mesures.ecart_panneau))
	_pile(&"HudTitres", 5)
	_pile(&"HudSerre", 0)
	_pile(&"HudListe", 4)
	_pile(&"HudVie", roundi(_mesures.marge_vie))
	_rangee(&"HudRangee", 12)
	_rangee(&"HudRangeeCommandes", roundi(_mesures.ecart_commandes))
	_rangee(&"HudRangeeSerree", 4)
	_variante(&"HudMargeChiffres", &"MarginContainer")
	for bord: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_theme.set_constant(bord, &"HudMargeChiffres", 6)
	_variante(&"HudGrille", &"GridContainer")
	_theme.set_constant(&"v_separation", &"HudGrille", 4)
	_theme.set_constant(&"h_separation", &"HudGrille", 4)
	var glissiere: StyleBoxFlat = StyleBoxFlat.new()
	glissiere.bg_color = Color("111728")
	glissiere.content_margin_left = 6
	var curseur: StyleBoxFlat = StyleBoxFlat.new()
	curseur.bg_color = Color("936635")
	_theme.set_stylebox(&"scroll", &"VScrollBar", glissiere)
	for etat: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		_theme.set_stylebox(etat, &"VScrollBar", curseur)
	_volume()


## Curseur de volume : rail sombre, partie réglée et bouton dorés (`accent-color`).
func _volume() -> void:
	var rail: StyleBoxFlat = StyleBoxFlat.new()
	rail.bg_color = Color("3b3b3b")
	rail.set_corner_radius_all(4)
	rail.content_margin_top = 4
	rail.content_margin_bottom = 4
	var regle: StyleBoxFlat = rail.duplicate()
	regle.bg_color = Color("edb64a")
	_variante(&"HudVolume", &"HSlider")
	_theme.set_stylebox(&"slider", &"HudVolume", rail)
	_theme.set_stylebox(&"grabber_area", &"HudVolume", regle)
	_theme.set_stylebox(&"grabber_area_highlight", &"HudVolume", regle)
	var bouton: GradientTexture2D = GradientTexture2D.new()
	bouton.width = 16
	bouton.height = 16
	bouton.fill = GradientTexture2D.FILL_RADIAL
	bouton.fill_from = Vector2(0.5, 0.5)
	bouton.fill_to = Vector2(1, 0.5)
	bouton.gradient = Gradient.new()
	bouton.gradient.offsets = PackedFloat32Array([0.9, 1.0])
	bouton.gradient.colors = PackedColorArray([Color("edb64a"), Color("edb64a", 0)])
	for etat: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		_theme.set_icon(etat, &"HudVolume", bouton)


## La fiche d'une tour garde ses variantes communes, à l'échelle de ce panneau.
func _atelier() -> void:
	_theme.set_font_size(&"font_size", &"TitreBataille", roundi(_mesures.titre))
	_theme.set_font_size(&"font_size", &"CommandeBataille", roundi(_mesures.chiffres + 1))
	_theme.set_font_size(&"font_size", &"SmallLabel", roundi(_mesures.chiffres))


## Panneau « Commandes » (`.hud-help`).
func _aide() -> void:
	var largeur: float = _mesures.taille.x / 100
	var corps: float = clampf(1.5 * largeur, 12, 16)
	_royal(&"HudAideTitre", 32, OR, 1.47)
	_geist(&"HudAideNote", corps, OR, 600, 1.35)
	var cellule: StyleBoxEmpty = StyleBoxEmpty.new()
	cellule.set_content_margin_all(4)
	cellule.content_margin_top = 7
	cellule.content_margin_bottom = 8
	_geist(&"HudAideEntete", corps, OR, 700, 1.35)
	_geist(&"HudAideCase", corps, IVOIRE, 600, 1.35)
	for variante: StringName in [&"HudAideEntete", &"HudAideCase"]:
		_theme.set_stylebox(&"normal", variante, cellule)
	_panneau(&"HudPanneauAide", CadreCss.creer(_image("panel"), 30, 24, 10 + clampf(2 * largeur, 8, 24)))
	_variante(&"HudAideTableau", &"GridContainer")
	_theme.set_constant(&"h_separation", &"HudAideTableau", 0)
	_theme.set_constant(&"v_separation", &"HudAideTableau", 0)
	_pile(&"HudAideColonne", 12)
	_variante(&"HudAideFermer", &"CommandeBataille")
	_theme.set_font(&"font", &"HudAideFermer", _police("Geist", 17, 700, 1))
	_theme.set_font_size(&"font_size", &"HudAideFermer", 17)
	_theme.set_color(&"font_color", &"HudAideFermer", OR)


func _royal(nom: StringName, corps: float, couleur: Color, interligne: float = 1.04) -> void:
	_label(nom, "Grenze", corps, couleur, 800, interligne)
	_theme.set_color(&"font_shadow_color", nom, Color("090915"))
	_theme.set_constant(&"shadow_offset_x", nom, 0)
	_theme.set_constant(&"shadow_offset_y", nom, 2)


func _geist(nom: StringName, corps: float, couleur: Color, graisse: int, interligne: float,
		espacement: float = 0.0) -> void:
	_label(nom, "Geist", corps, couleur, graisse, interligne, espacement)


func _label(nom: StringName, famille: String, corps: float, couleur: Color, graisse: int,
		interligne: float, espacement: float = 0.0) -> void:
	_variante(nom, &"Label")
	_theme.set_font(&"font", nom, _police(famille, corps, graisse, interligne, espacement))
	_theme.set_font_size(&"font_size", nom, roundi(corps))
	_theme.set_color(&"font_color", nom, couleur)
	_theme.set_constant(&"line_spacing", nom, 0)


## L'interligne CSS répartit l'espace, parfois négatif, de part et d'autre du texte.
func _police(famille: String, corps: float, graisse: int, interligne: float, espacement: float = 0.0) -> Font:
	var police: FontVariation = FontVariation.new()
	var chemin: String = _dossier.path_join(famille + ".woff2")
	police.base_font = load(chemin) as Font if ResourceLoader.exists(chemin) else ThemeDB.fallback_font
	police.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): graisse}
	police.spacing_glyph = roundi(espacement)
	var manque: int = roundi(corps * interligne - police.base_font.get_height(roundi(corps)))
	police.spacing_top = floori(manque * 0.5)
	police.spacing_bottom = manque - police.spacing_top
	return police


func _panneau(nom: StringName, cadre: StyleBox, horizontale: float = -1, bas: float = -1) -> void:
	_variante(nom, &"PanelContainer")
	if horizontale >= 0:
		cadre.content_margin_left = horizontale
		cadre.content_margin_right = horizontale
	if bas >= 0:
		cadre.content_margin_bottom = bas
	_theme.set_stylebox(&"panel", nom, cadre)


func _pile(nom: StringName, separation: int) -> void:
	_variante(nom, &"VBoxContainer")
	_theme.set_constant(&"separation", nom, separation)


func _rangee(nom: StringName, separation: int) -> void:
	_variante(nom, &"HBoxContainer")
	_theme.set_constant(&"separation", nom, separation)


func _variante(nom: StringName, base: StringName) -> void:
	_theme.add_type(nom)
	_theme.set_type_variation(nom, base)


func _image(nom: String) -> Texture2D:
	return TextureCache.get_texture(_dossier.path_join(nom + ".png"))
