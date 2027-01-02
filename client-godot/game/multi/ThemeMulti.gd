class_name ThemeMulti
extends ThemeSolo
## Thème du HUD de la coop et du versus : celui du solo, resserré sur les petits formats,
## et les variantes propres au jeu à deux (envois, score, discussion, salon).

const VERT: Color = Color("8ef0b9")
const BLEU: Color = Color("9fd3ff")
const ROUGE: Color = Color("ff9c86")


static func construire_multi(mesures: MesuresMulti, dossier: String) -> Theme:
	return ThemeMulti.new()._composer(mesures, dossier)


func _composer(mesures: MesuresSolo, dossier: String) -> Theme:
	super(mesures, dossier)
	if not (mesures as MesuresMulti).large:
		_resserrer()
	_duel()
	_discussion()
	_salon()
	_fin()
	return _theme


## Des cadres fins : sur un téléphone, les coins ornés mangeraient les commandes.
func _resserrer() -> void:
	var panneau: Texture2D = _image("panel")
	for variante: StringName in [&"HudPanneau", &"HudPanneauDuche", &"HudPanneauEntete", &"HudPanneauPied"]:
		_panneau(variante, CadreCss.creer(panneau, 30, 14, 7))
	_panneau(&"HudPanneauPied", CadreCss.creer(panneau, 30, 14, 7), 7, 3)
	_pile(&"HudVie", 2)
	# Les envois défilent en largeur : même glissière dorée que les panneaux.
	for partie: StringName in [&"scroll", &"grabber", &"grabber_highlight", &"grabber_pressed"]:
		_theme.set_stylebox(partie, &"HScrollBar", _theme.get_stylebox(partie, &"VScrollBar"))
	_rangee(&"HudRangee", 6)
	_theme.set_constant(&"v_separation", &"HudGrille", 3)
	_theme.set_constant(&"h_separation", &"HudGrille", 3)


func _duel() -> void:
	var m: MesuresMulti = _mesures as MesuresMulti
	var u: float = m.unite
	var nom: float = minf(m.titre, 22 * u) if m.large else 15.0
	_royal(&"DuelNom", nom, IVOIRE)
	_royal(&"DuelNomAdverse", nom, ROUGE)
	_lecture(&"DuelScore", 14 * u if m.large else 12.0, ARDOISE, 650, 1.2)
	_lecture(&"DuelRevenu", 14 * u if m.large else 12.0, VERT, 750, 1.2)
	var ecarte: StyleBoxEmpty = StyleBoxEmpty.new()
	ecarte.content_margin_left = 10 if m.large else 5
	_theme.set_stylebox(&"normal", &"DuelRevenu", ecarte)
	if m.large and m.duel:
		_panneau(&"HudPanneauPied", CadreCss.creer(_image("panel"), 30, 24, 6), 18, 6)
		_pile(&"HudVie", 10)
		_royal(&"HudTitreOr", minf(m.titre, 21 * u), OR)
	_panneau(&"BonusEnLigne", StyleBoxEmpty.new())
	_lecture(&"DuelTours", 15 * u, Color.WHITE, 750, 1.2)
	_royal(&"DuelTitreEnvois", 19 * u, OR)
	_royal(&"EnvoiNom", 17 * u if m.large else 13.0, IVOIRE)
	_lecture(&"EnvoiPrix", 15 * u if m.large else 12.0, OR, 800, 1.2)
	_lecture(&"EnvoiRevenu", 13 * u if m.large else 11.0, VERT, 750, 1.2)
	_lecture(&"AllieEtat", 12 * u, VERT, 650, 1.2)
	_lecture(&"AllieAbsent", 12 * u, ROUGE, 650, 1.2)
	_rangee(&"DuelRangee", 8 if m.large else 4)
	_rangee(&"DuelRangeeLarge", 18 if m.large else 8)
	_variante(&"DuelEquipe", &"BoxContainer")
	_theme.set_constant(&"separation", &"DuelEquipe", 18 if m.large else 8)
	if not m.large and m.zones.pied.size.x < MesuresMulti.PIED_ETROIT:
		_theme.set_constant(&"separation", &"DuelEquipe", 0)
	var plaque: StyleBoxFlat = _fond(Color("0b1220d9"), Color("7c5d35"), 1, 3, Vector2(10, 4))
	_panneau(&"DuelPlaque", plaque)


func _discussion() -> void:
	var u: float = (_mesures as MesuresMulti).unite
	_panneau(&"BulleMoi", _fond(Color("20405e"), Color("5b93bb"), 1, 5, Vector2(9, 5)))
	_panneau(&"BulleAutre", _fond(Color("151d2c"), Color("4a566b"), 1, 5, Vector2(9, 5)))
	_panneau(&"BulleHeraut", _fond(Color("5c1b26"), Color("d5a35a"), 1, 5, Vector2(9, 6)))
	var corps: float = clampf(_mesures.texte + 2, 13, 19)
	_lecture(&"BulleTexte", corps, IVOIRE, 500, 1.3)
	_lecture(&"BulleNomMoi", 11 * u, BLEU, 750, 1.2)
	_lecture(&"BulleNomAutre", 11 * u, OR, 750, 1.2)
	_lecture(&"BulleVide", corps, Color("8795a8"), 500, 1.35)
	_pile(&"BulleColonne", 1)
	_pile(&"FilDiscussion", 5)
	_variante(&"BulleDecalee", &"MarginContainer")
	_saisie(&"SaisieDiscussion", 14 * u, IVOIRE)
	_variante(&"EnvoiMessage", &"HudTouche")
	_couleurs_bouton(&"EnvoiMessage", IVOIRE, OR)


func _salon() -> void:
	var u: float = (_mesures as MesuresMulti).unite
	var m: MesuresSolo = _mesures
	var grand: float = clampf(m.taille.y * 0.052, 26, 52)
	_royal(&"SalonTitre", grand, Color("fff4bb"), 1.0)
	_lecture(&"SalonTexte", clampf(m.taille.y * 0.02, 13, 20), Color("d5deea"), 500, 1.4)
	_lecture(&"SalonErreur", 14 * u, ROUGE, 650, 1.35)
	_lecture(&"SalonRubrique", 12 * u, OR, 800, 1.2, 1.6)
	_royal(&"SalonDuche", clampf(m.taille.y * 0.027, 17, 26), IVOIRE)
	_royal(&"SalonJoueur", clampf(m.taille.y * 0.028, 18, 27), IVOIRE)
	_lecture(&"SalonPret", 13 * u, VERT, 700, 1.2)
	_lecture(&"SalonAttente", 13 * u, Color("b3bfce"), 600, 1.2)
	_lecture(&"SalonOu", 15 * u, OR, 700, 1.2)
	_pile(&"SalonColonne", 14 if m.taille.y > 620 else 8)
	_pile(&"SalonSerre", 4)
	_rangee(&"SalonRangee", 14)
	_pile(&"MenuPartie", 6)
	_variante(&"SalonFlux", &"BoxContainer")
	_theme.set_constant(&"separation", &"SalonFlux", 16 if m.taille.y > 620 else 10)
	_variante(&"SalonGrille", &"GridContainer")
	_theme.set_constant(&"h_separation", &"SalonGrille", 12)
	_theme.set_constant(&"v_separation", &"SalonGrille", 10)
	var marge: float = clampf(m.taille.x * 0.02, 14, 30)
	_panneau(&"FinPanneau", CadreCss.creer(_image("panel"), 30, 24, marge))
	# La ligne gardée pour une erreur sépare déjà le contenu du bas du cadre.
	_panneau(&"SalonPanneau", CadreCss.creer(_image("panel"), 30, 24, marge), marge, 8)
	_panneau(&"SalonBloc", _fond(Color("0a111fd9"), Color("6d5334"), 1, 4, Vector2(16, 14)))
	_panneau(&"SalonPlace", _fond(Color("111b2c"), Color("a8793f"), 2, 4, Vector2(12, 9)))
	_panneau(&"SalonPlaceLibre", _fond(Color("0c1422b3"), Color("46536a"), 1, 4, Vector2(12, 9)))
	_saisie(&"SalonCode", clampf(m.taille.y * 0.036, 22, 34), Color("ffd66b"))
	for choix: StringName in [&"SalonCarte", &"SalonCarteChoisie"]:
		_variante(choix, &"Button")
		var vide: StyleBoxEmpty = StyleBoxEmpty.new()
		for etat: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			_theme.set_stylebox(etat, choix, vide)
	_variante(&"SalonAction", &"HudLancement")
	_theme.set_font(&"font", &"SalonAction", _police("Grenze", 24 * u, 800, 1.04))
	_theme.set_font_size(&"font_size", &"SalonAction", roundi(24 * u))
	# « Démarrer » attend les deux joueurs : éteint, il ne se confond pas avec un bouton prêt à servir.
	var eteint: CadreCss = CadreCss.creer(_image("btn-crimson"), 8, 14, 14)
	eteint.teinte = Color(0.5, 0.5, 0.58)
	_theme.set_stylebox(&"disabled", &"SalonAction", eteint)
	_theme.set_color(&"font_disabled_color", &"SalonAction", Color(IVOIRE, 0.5))
	_variante(&"SalonCommande", &"CommandeBataille")
	_theme.set_font_size(&"font_size", &"SalonCommande", roundi(16 * u))
	_couleurs_bouton(&"SalonCommande", IVOIRE, OR)
	_variante(&"SalonLien", &"LienConseils")
	_theme.set_font_size(&"font_size", &"SalonLien", roundi(15 * u))


func _fin() -> void:
	var grand: float = clampf(_mesures.taille.y * 0.085, 38, 84)
	_royal(&"FinVictoire", grand, Color("ffe08a"), 1.0)
	_royal(&"FinDefaite", grand, Color("ff9d84"), 1.0)
	_royal(&"FinNeutre", grand * 0.7, IVOIRE, 1.0)
	_royal(&"FinNom", clampf(_mesures.taille.y * 0.032, 19, 30), IVOIRE)
	_royal(&"FinNombre", clampf(_mesures.taille.y * 0.036, 22, 34), OR)
	_lecture(&"FinMesure", 14 * (_mesures as MesuresMulti).unite, ARDOISE, 600, 1.2)
	_variante(&"FinTableau", &"GridContainer")
	_theme.set_constant(&"h_separation", &"FinTableau", 26)
	_theme.set_constant(&"v_separation", &"FinTableau", 8)


func _saisie(nom: StringName, corps: float, couleur: Color) -> void:
	_variante(nom, &"LineEdit")
	_theme.set_font(&"font", nom, _police("Alegreya", corps, 600, 1.2))
	_theme.set_font_size(&"font_size", nom, roundi(corps))
	_theme.set_color(&"font_color", nom, couleur)
	_theme.set_color(&"font_uneditable_color", nom, couleur)
	_theme.set_color(&"font_placeholder_color", nom, Color("7c899c"))
	_theme.set_stylebox(&"normal", nom, _fond(Color("080e1a"), Color("7c5d35"), 1, 3, Vector2(10, 7)))
	_theme.set_stylebox(&"read_only", nom, _fond(Color("080e1a"), Color("7c5d35"), 1, 3, Vector2(10, 7)))
	var saisie: StyleBoxFlat = _fond(Color("080e1a00"), Color("ffd66b"), 2, 3, Vector2(10, 7))
	_theme.set_stylebox(&"focus", nom, saisie)


func _fond(couleur: Color, bord: Color, epaisseur: int, rayon: int, marge: Vector2) -> StyleBoxFlat:
	var fond: StyleBoxFlat = StyleBoxFlat.new()
	fond.bg_color = couleur
	fond.border_color = bord
	fond.set_border_width_all(epaisseur)
	fond.set_corner_radius_all(rayon)
	fond.content_margin_left = marge.x
	fond.content_margin_right = marge.x
	fond.content_margin_top = marge.y
	fond.content_margin_bottom = marge.y
	return fond
