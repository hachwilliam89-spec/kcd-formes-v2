class_name ThemeAccueil
extends RefCounted
## Styles des écrans d’accueil, aux mesures de la maquette : tout se compte en `unite`, un
## centième de la largeur de l’image, borné pour rester lisible dans une petite fenêtre.

const OR: Color = Color("ffdc76")
const IVOIRE: Color = Color("fff1d2")
const ENCRE: Color = Color("100a22")
const BOIS: Color = Color("876646")
const NUIT: Color = Color("0e1728")
const IMAGES: String = "res://assets/"
## Variation, type de base, police, taille en unités, taille minimale en pixels et couleur.
const TEXTES: Array[Array] = [
	[&"TitreFeuille", &"Label", &"TitreBataille", 2.3, 22, OR],
	[&"PhraseFeuille", &"Label", &"DetailsBataille", 1.08, 13, IVOIRE],
	[&"SurtitreDuche", &"Label", &"DetailsBataille", 1.15, 13, IVOIRE],
	[&"TitreDuche", &"Label", &"TitreBataille", 3.0, 22, OR],
	[&"TexteDuche", &"Label", &"DetailsBataille", 1.2, 13, IVOIRE],
	[&"LibelleGardien", &"Label", &"DetailsBataille", 1.05, 13, Color("d8cdb8")],
	[&"NomGardien", &"Label", &"TitreBataille", 1.75, 16, IVOIRE],
	[&"ChampConnexion", &"Label", &"DetailsBataille", 1.0, 13, IVOIRE],
	[&"AideConnexion", &"Label", &"DetailsBataille", 1.0, 13, Color("ffd682")],
	[&"ErrorLabel", &"Label", &"DetailsBataille", 1.08, 13, Color("ff9c8a")],
	[&"TitreAtlas", &"Label", &"TitreBataille", 1.9, 18, OR],
	[&"TitreBataille", &"Label", &"TitreBataille", 1.45, 15, OR],
	[&"DetailsBataille", &"Label", &"DetailsBataille", 1.15, 13, IVOIRE],
	[&"Rubrique", &"Label", &"DetailsBataille", 1.08, 13, Color("ffd682")],
]

static var _polices: Dictionary[FontFile, FontFile] = {}

var _theme: Theme = Theme.new()
var _commun: Theme = ThemeDB.get_project_theme()
var _unite: float
## Taille d’un pixel de l’écran dans l’interface.
var _pixel: float


## `pixel` : taille d’un pixel de l’écran, pour garder des textes lisibles dans une petite fenêtre.
static func creer(unite: float, pixel: float) -> Theme:
	var atelier: ThemeAccueil = ThemeAccueil.new()
	atelier._unite = unite
	atelier._pixel = pixel
	atelier._composer()
	return atelier._theme


## Le filtre du jeu, au plus proche, sert les images en gros pixels. Sur des lettres de cette
## taille, il efface une ligne sur quinze : le bas des « p » et les virgules disparaissent.
## `boutons` : les y joindre quand leur cadre est dessiné à sa taille, comme pendant une partie.
## Sur l’accueil, il est agrandi et deviendrait flou.
static func adoucir_textes(racine: Node, boutons: bool = false) -> void:
	var types: Array[String] = ["Label", "LineEdit"]
	if boutons:
		types.append("Button")
	for type: String in types:
		for texte: Node in racine.find_children("*", type, true, false):
			(texte as Control).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _composer() -> void:
	for texte: Array in TEXTES:
		_texte(texte[0], texte[1], texte[2], _taille(float(texte[3]), float(texte[4])))
		_theme.set_color(&"font_color", texte[0], texte[5])
		_theme.set_constant(&"line_spacing", texte[0], 0)
	_feuille()
	_bouton(&"BoutonCramoisi", "hud/btn-crimson.png", "hud/btn-crimson-hover.png", _taille(1.9, 18), _unite)
	_bouton(&"BoutonFeuille", "hud/btn-crimson.png", "hud/btn-crimson-hover.png", _taille(1.5, 17), _unite * 0.85)
	_bouton(&"BoutonDiscret", "accueil/btn-slate.png", "accueil/btn-slate.png", _taille(1.5, 15), _unite * 0.7)
	_saisie()
	_onglets()
	_arsenal()
	_retour(&"RetourAccueil", 1.7)
	_retour(&"SortieAccueil", 1.6)
	_retour(&"SaisonBlason", 1.5)
	_glissiere()
	# Dix lignes et ta place tiennent dans la feuille.
	_theme.set_type_variation(&"LignesClassement", &"VBoxContainer")
	_theme.set_constant(&"separation", &"LignesClassement", roundi(0.35 * _unite))


func _taille(unites: float, minimum: float) -> int:
	return roundi(maxf(unites * _unite, minimum * _pixel))


func _texte(nom: StringName, base: StringName, police: StringName, taille: int) -> void:
	if nom != base:
		_theme.set_type_variation(nom, base)
	_theme.set_font(&"font", nom, _lisser(_commun.get_font(&"font", police)))
	_theme.set_font_size(&"font_size", nom, taille)


## L’interface compte 640 points de large : une police de 7 points y arrondit la largeur de
## chaque lettre, et l’espacement devient irrégulier une fois agrandi. On garde les fractions.
func _lisser(police: Font) -> Font:
	var fichier: FontFile = police as FontFile
	if fichier == null:
		return police
	if not _polices.has(fichier):
		var lissee: FontFile = fichier.duplicate() as FontFile
		lissee.hinting = TextServer.HINTING_NONE
		lissee.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
		_polices[fichier] = lissee
	return _polices[fichier]


func _feuille() -> void:
	_theme.set_type_variation(&"FeuilleAccueil", &"PanelContainer")
	var bord: float = maxf(_unite * 2.9, 14.0 * _pixel)
	var cadre: CadrePixel = CadrePixel.creer(IMAGES + "hud/panel.png", 22.0, bord, Vector2(bord, bord))
	if cadre != null:
		_theme.set_stylebox(&"panel", &"FeuilleAccueil", cadre)


func _bouton(nom: StringName, image: String, image_vive: String, taille: int, bord: float) -> void:
	_texte(nom, &"Button", &"TitreBataille", taille)
	_theme.set_color(&"font_outline_color", nom, Color("190e1c"))
	_theme.set_constant(&"outline_size", nom, maxi(2, roundi(taille * 0.16)))
	for couleur: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		_theme.set_color(couleur, nom, Color("fff1cf"))
	_theme.set_color(&"font_disabled_color", nom, Color("fff1cf80"))
	_theme.set_stylebox(&"focus", nom, _contour())
	# Les lettres ont déjà de l’air au-dessus et au-dessous : le bord mord un peu dessus.
	var marges: Vector2 = Vector2(bord * 1.4, bord * 0.6)
	var cadre: CadrePixel = CadrePixel.creer(IMAGES + image, 8.0, bord, marges)
	if cadre == null:
		return
	var vif: CadrePixel = CadrePixel.creer(IMAGES + image_vive, 8.0, bord, marges)
	vif = (vif if vif != null else cadre).eclairer(1.1)
	for etat: StringName in [&"normal", &"disabled"]:
		_theme.set_stylebox(etat, nom, cadre)
	_theme.set_stylebox(&"hover", nom, vif)
	for etat: StringName in [&"pressed", &"hover_pressed"]:
		_theme.set_stylebox(etat, nom, cadre.eclairer(0.85))
	var surbrillance: CadrePixel = vif.eclairer(1.1)
	surbrillance.filet = maxf(0.14 * _unite, _pixel)
	_theme.set_stylebox(&"focus", nom, surbrillance)


func _contour() -> StyleBoxFlat:
	var contour: StyleBoxFlat = StyleBoxFlat.new()
	contour.draw_center = false
	contour.border_color = OR
	contour.set_border_width_all(maxi(1, roundi(2.0 * _pixel)))
	contour.set_expand_margin_all(2.0 * _pixel)
	return contour


func _saisie() -> void:
	_texte(&"SaisieArdoise", &"LineEdit", &"DetailsBataille", _taille(1.15, 15))
	var marges: Vector2 = Vector2(0.86, 0.7) * _unite
	for etat: StringName in [&"normal", &"read_only"]:
		_theme.set_stylebox(etat, &"SaisieArdoise", _aplat(NUIT, BOIS, marges))
	_theme.set_stylebox(&"focus", &"SaisieArdoise", _contour())
	_theme.set_color(&"caret_color", &"SaisieArdoise", OR)
	_theme.set_type_variation(&"OeilSaisie", &"Button")
	_theme.set_constant(&"icon_max_width", &"OeilSaisie", roundi(2.0 * _unite))
	for etat: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		_theme.set_stylebox(etat, &"OeilSaisie", StyleBoxEmpty.new())
	_theme.set_stylebox(&"focus", &"OeilSaisie", _contour())


func _onglets() -> void:
	for nom: StringName in [&"SmallButton", &"CommandeBataille"]:
		_texte(nom, &"Button", &"DetailsBataille", _taille(1.1, 13))
		_theme.set_color(&"font_color", nom, IVOIRE)
		_theme.set_color(&"font_pressed_color", nom, OR)
		_theme.set_color(&"font_hover_color", nom, Color.WHITE)
		_theme.set_stylebox(&"normal", nom, _onglet(Color("111c30"), Color("3b4560")))
		_theme.set_stylebox(&"hover", nom, _onglet(Color("1d2b47"), BOIS))
		for etat: StringName in [&"pressed", &"hover_pressed"]:
			_theme.set_stylebox(etat, nom, _onglet(Color("54202e"), OR))
		_theme.set_stylebox(&"focus", nom, _contour())


## Onglet en relief : une arête claire en haut, une ombre dessous.
func _onglet(fond: Color, bord: Color) -> StyleBoxFlat:
	var onglet: StyleBoxFlat = _aplat(fond, bord, Vector2(1.1, 0.55) * _unite)
	onglet.border_width_bottom *= 2
	onglet.set_corner_radius_all(roundi(0.3 * _unite))
	onglet.corner_detail = 1
	onglet.anti_aliasing = false
	onglet.shadow_color = Color(0.02, 0.02, 0.06, 0.55)
	onglet.shadow_size = maxi(1, roundi(0.25 * _unite))
	onglet.shadow_offset = Vector2(0, 0.2) * _unite
	return onglet


func _arsenal() -> void:
	_theme.set_type_variation(&"PanneauArsenal", &"PanelContainer")
	var carte: StyleBoxFlat = _onglet(Color("141f35"), Color("76583a"))
	carte.content_margin_top = 1.1 * _unite
	carte.content_margin_bottom = 1.3 * _unite
	_theme.set_stylebox(&"panel", &"PanneauArsenal", carte)
	_theme.set_type_variation(&"MesureArsenal", &"ProgressBar")
	for partie: Array in [[&"background", Color("0a101d")], [&"fill", Color("e0b04f")]]:
		var barre: StyleBoxFlat = StyleBoxFlat.new()
		barre.bg_color = partie[1]
		_theme.set_stylebox(partie[0], &"MesureArsenal", barre)


func _aplat(fond: Color, bord: Color, marges: Vector2) -> StyleBoxFlat:
	var aplat: StyleBoxFlat = StyleBoxFlat.new()
	aplat.bg_color = fond
	aplat.border_color = bord
	aplat.set_border_width_all(maxi(1, roundi(_unite * 0.14)))
	aplat.content_margin_left = marges.x
	aplat.content_margin_right = marges.x
	aplat.content_margin_top = marges.y
	aplat.content_margin_bottom = marges.y
	return aplat


func _retour(nom: StringName, unites: float) -> void:
	var taille: int = _taille(unites, 16 if unites > 1.5 else 14)
	_texte(nom, &"Button", &"TitreBataille", taille)
	_theme.set_color(&"font_outline_color", nom, ENCRE)
	_theme.set_constant(&"outline_size", nom, maxi(2, roundi(taille * 0.25)))
	_theme.set_constant(&"icon_max_width", nom, roundi(taille * 1.6))
	_theme.set_color(&"font_color", nom, IVOIRE)
	for couleur: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		_theme.set_color(couleur, nom, OR)
	for etat: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		_theme.set_stylebox(etat, nom, StyleBoxEmpty.new())


## La barre de défilement ne sert que dans une petite fenêtre. Elle garde les couleurs du jeu.
func _glissiere() -> void:
	var largeur: float = maxf(_unite * 0.6, 8.0 * _pixel)
	_theme.set_stylebox(&"scroll", &"VScrollBar", _rail(Color("111728"), Color("3a2f3f"), largeur))
	_theme.set_stylebox(&"grabber", &"VScrollBar", _rail(Color("936635"), Color("5c3d22"), largeur))
	for etat: StringName in [&"grabber_highlight", &"grabber_pressed"]:
		_theme.set_stylebox(etat, &"VScrollBar", _rail(OR, Color("936635"), largeur))


## La barre réserve deux largeurs et n’en dessine qu’une : le texte ne la touche pas.
func _rail(fond: Color, bord: Color, largeur: float) -> StyleBoxFlat:
	var rail: StyleBoxFlat = _aplat(fond, bord, Vector2(largeur, 0))
	rail.expand_margin_left = -largeur
	return rail
