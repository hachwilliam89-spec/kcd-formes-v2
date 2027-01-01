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
	fabrique._menu()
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


## Le menu de partie garde ses variantes communes, à l'échelle du HUD.
func _menu() -> void:
	_theme.set_font_size(&"font_size", &"CommandeBataille", roundi(_mesures.chiffres + 1))


## Fiche d'une tour posée (`.workshop`).
func _atelier() -> void:
	var serre: bool = _mesures.atelier_marge < 14
	_panneau(&"AtelierCadre", CadreCss.creer(_image("panel"), 30, 20, 2 + _mesures.atelier_marge))
	_pile(&"AtelierColonne", roundi(_mesures.atelier_ecart))
	_pile(&"AtelierIdentite", 7)
	_pile(&"AtelierPriorites", 7)
	_rangee(&"AtelierEntete", 5)
	_rangee(&"AtelierLigne", 6)
	_variante(&"AtelierGrille", &"GridContainer")
	_theme.set_constant(&"h_separation", &"AtelierGrille", 10)
	_theme.set_constant(&"v_separation", &"AtelierGrille", 7)
	var filet: StyleBoxFlat = StyleBoxFlat.new()
	filet.draw_center = false
	filet.border_width_top = 1
	filet.border_color = Color("d5ad673d")
	filet.content_margin_top = 11
	_panneau(&"AtelierFilet", filet)
	# Sans l'espacement du web : le niveau y passe sous le bouton de fermeture, et
	# les colonnes du tableau débordent du panneau étroit.
	_geist(&"AtelierSurtitre", 10, Color("e6c997"), 700, 1.25)
	_geist(&"AtelierRubrique", 9 if serre else 10, Color("e6c997"), 700, 1.25)
	_geist(&"AtelierTexte", 13, IVOIRE, 500, 1.4)
	_geist(&"AtelierValeur", 13, IVOIRE, 700, 1.4)
	_geist(&"AtelierVie", 12, Color("dfd6c5"), 500, 1.4)
	_geist(&"AtelierVieValeur", 12, Color("dfd6c5"), 700, 1.4)
	_geist(&"AtelierNote", 12, Color("c9d4d7"), 500, 1.4)
	_geist(&"AtelierManque", 12, Color("ffb8a0"), 500, 1.4)
	_royal(&"AtelierNom", _mesures.atelier_titre, IVOIRE, 0.98)
	_royal(&"AtelierValeurSuivante", _mesures.titre, Color("95ecbe"))
	_royal(&"AtelierLegende", 21, IVOIRE, 1.1)
	_royal(&"AtelierMaximum", 21, OR, 1.1)
	var maximum: StyleBoxFlat = filet.duplicate()
	maximum.border_width_bottom = 1
	maximum.border_color = Color("a7855e")
	maximum.set_content_margin_all(10)
	_theme.set_stylebox(&"normal", &"AtelierMaximum", maximum)
	var rang: StyleBoxFlat = StyleBoxFlat.new()
	rang.bg_color = Color("15151f")
	rang.border_color = Color("a87c44")
	rang.set_border_width_all(1)
	rang.content_margin_left = 4
	rang.content_margin_right = 4
	_geist(&"AtelierRang", 10, OR, 800, 1.3)
	_theme.set_stylebox(&"normal", &"AtelierRang", rang)
	_atelier_boutons()


func _atelier_boutons() -> void:
	_atelier_choix(&"AtelierNiveau", Color("55616a"), Vector2(1, 3), 3)
	_atelier_choix(&"AtelierNiveauConstruit", Color("b48c56"), Vector2(1, 3), 3)
	# Sous une icône placée en haut, Button réserve déjà une ligne de texte de trop.
	_atelier_choix(&"AtelierPriorite", Color("55616a"), Vector2(1, 4), 0)
	_atelier_choix(&"AtelierPrioriteChoisie", OR, Vector2(1, 4), 0)
	_theme.set_stylebox(&"disabled", &"AtelierPrioriteChoisie", _theme.get_stylebox(&"pressed", &"AtelierPrioriteChoisie"))
	for variante: StringName in [&"AtelierPriorite", &"AtelierPrioriteChoisie"]:
		_police_bouton(variante, _police("Geist", 11, 650, 1.3), 11, 18, 4)
		_couleurs_bouton(variante, Color("c4cbd0"), Color("ffdf97"))
	_theme.set_color(&"font_disabled_color", &"AtelierPrioriteChoisie", Color("ffdf97b3"))
	_theme.set_color(&"icon_disabled_color", &"AtelierPrioriteChoisie", Color("ffdf97b3"))
	var creux: Array[float] = [0.0, 0.49, 0.5, 1.0]
	var dore: Array[Color] = [Color("ffda79"), Color("f1b34d"), Color("e09a39"), Color("bc6922")]
	var filets: Array[Color] = [Color("ffe7a8"), Color("a56427"), Color("a56427"), Color("ffeab0a6")]
	_variante(&"AtelierAmeliorer", &"Button")
	for etat: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var eclat: Callable = _eclat.bind(etat)
		var fond: Array[Color] = []
		fond.assign(dore.map(eclat))
		var bords: Array[Color] = []
		bords.assign(filets.map(eclat))
		var plaque: PlaqueCss = PlaqueCss.creer(fond, creux, bords, Vector2(8, 10))
		# La flèche, dessinée par l'atelier, occupe cette place avant le texte.
		plaque.content_margin_left += AtelierTour.COTE_FLECHE + AtelierTour.ECART_FLECHE
		_theme.set_stylebox(etat, &"AtelierAmeliorer", plaque)
	_police_bouton(&"AtelierAmeliorer", _police("Grenze", 21, 800, 1.1), 21, 18, 6)
	_couleurs_bouton(&"AtelierAmeliorer", Color("381e15"), Color("381e15"))
	_variante(&"AtelierFermer", &"Button")
	for etat: StringName in [&"normal", &"hover", &"pressed"]:
		var cadre: StyleBoxFlat = StyleBoxFlat.new()
		cadre.bg_color = Color("294049") if etat == &"normal" else Color("8f2c33")
		cadre.border_color = Color("ddaf62")
		cadre.set_border_width_all(2)
		_theme.set_stylebox(etat, &"AtelierFermer", cadre)
	_police_bouton(&"AtelierFermer", _police("Geist", 12, 700, 1), 12, 17, 0)
	_couleurs_bouton(&"AtelierFermer", OR, OR)


## Case à choisir : niveau regardé ou priorité de tir (`[aria-pressed]`).
func _atelier_choix(variante: StringName, bord: Color, marge: Vector2, bas: float) -> void:
	_variante(variante, &"Button")
	var repos: StyleBoxFlat = StyleBoxFlat.new()
	repos.bg_color = Color("101923")
	repos.border_color = bord
	repos.set_border_width_all(1)
	repos.set_corner_radius_all(2)
	repos.content_margin_left = marge.x
	repos.content_margin_right = marge.x
	repos.content_margin_top = marge.y
	repos.content_margin_bottom = bas
	var survol: StyleBoxFlat = repos.duplicate()
	survol.border_color = Color("dbb878")
	_theme.set_stylebox(&"normal", variante, repos)
	_theme.set_stylebox(&"disabled", variante, repos)
	_theme.set_stylebox(&"hover", variante, survol)
	var choisi: PlaqueCss = PlaqueCss.creer([Color("80582e"), Color("423123")], [0.0, 1.0], [OR, Color("14141c")], marge)
	choisi.content_margin_bottom = bas
	for etat: StringName in [&"pressed", &"hover_pressed"]:
		_theme.set_stylebox(etat, variante, choisi)


## `filter` des boutons du web, au survol et hors service.
static func _eclat(couleur: Color, etat: StringName) -> Color:
	if etat == &"hover":
		return Color(couleur.r * 1.16, couleur.g * 1.16, couleur.b * 1.16, couleur.a).clamp()
	if etat != &"disabled":
		return couleur
	var gris: float = couleur.r * 0.2126 + couleur.g * 0.7152 + couleur.b * 0.0722
	var terni: Color = couleur.lerp(Color(gris, gris, gris, couleur.a), 0.65)
	return Color(terni.r * 0.77, terni.g * 0.77, terni.b * 0.77, couleur.a)


func _police_bouton(variante: StringName, police: Font, corps: int, icone: int, ecart: int) -> void:
	_theme.set_font(&"font", variante, police)
	_theme.set_font_size(&"font_size", variante, corps)
	_theme.set_constant(&"icon_max_width", variante, icone)
	_theme.set_constant(&"h_separation", variante, ecart)


func _couleurs_bouton(variante: StringName, repos: Color, choisi: Color) -> void:
	for prefixe: String in ["font_", "icon_"]:
		for etat: String in ["", "hover_", "focus_", "disabled_"]:
			var opacite: float = 0.7 if etat == "disabled_" and repos != choisi else 1.0
			var nom: String = "icon_normal_color" if prefixe == "icon_" and etat.is_empty() else prefixe + etat + "color"
			_theme.set_color(nom, variante, Color(repos, opacite))
		for etat: String in ["pressed_", "hover_pressed_"]:
			_theme.set_color(prefixe + etat + "color", variante, choisi)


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
