class_name PiedMulti
extends PanelContainer
## Pied du jeu à deux : face-à-face des deux châteaux en duel, état de l'équipe en coop,
## ou jauge du gardien quand il arrive. Le choix de bonus s'y range sur grand écran.

const EPEES: Texture2D = preload("res://game/hud/solo/icones/epees.svg")
const LARGEUR_JAUGE: float = 90
## Un nom plus long se coupe plutôt que de pousser les jauges.
const LARGEUR_NOM: float = 190
const LARGEUR_NOM_COURTE: float = 110
## Largeur de l'aile du gardien, qui dépasse de sa barre de chaque côté.
const MARGE_AILES: float = 70
## Ce que GardienSolo retire déjà au côté du portrait.
const RETRAIT_PORTRAIT: float = 6

var _catalogue: VisualCatalog
var _mesures: MesuresMulti
@onready var _score: HBoxContainer = HBoxContainer.new()
@onready var _equipe: BoxContainer = BoxContainer.new()
var _camps: Array[Camp] = []
@onready var _epees: TextureRect = TextureRect.new()
var _allies: Array[Allie] = []
var _or_partage: Control
var _etat_equipe: String = ""


## Un château du face-à-face. Celui de gauche se vide vers les épées, comme celui de droite.
class Camp:
	var nom: Label = Label.new()
	var tues: Label = Label.new()
	var jauge: Hud.CastleBar = Hud.CastleBar.new()
	var pv: Label = Label.new()


class Allie:
	var nom: Label
	var etat: Label
	var present: bool


## Ce que le pied montre, du plus complet au plus court : il garde la première façon qui tient.
enum Detail { COMPLET, SANS_PV, NOMS_COURTS, ADVERSAIRE_SEUL, ESSENTIEL }


func _ready() -> void:
	%Place.add_child(_score)
	%Place.add_child(_equipe)
	for rangee: BoxContainer in [_score, _equipe]:
		rangee.theme_type_variation = &"DuelRangeeLarge" if rangee == _score else &"DuelEquipe"
		rangee.alignment = BoxContainer.ALIGNMENT_CENTER
		rangee.size_flags_horizontal = SIZE_EXPAND_FILL
		rangee.mouse_filter = MOUSE_FILTER_IGNORE
		rangee.hide()
	_construire_score()
	%Gardien.visibility_changed.connect(_montrer)
	%BonusBox.visibility_changed.connect(ajuster)
	%BonusBox.minimum_size_changed.connect(ajuster)


func presenter(catalogue: VisualCatalog, carte: String, decor: DecorSet) -> void:
	_catalogue = catalogue
	%Gardien.illustrer(catalogue, carte)
	%Gardien.presenter(decor)


func adapter(mesures: MesuresMulti) -> void:
	_mesures = mesures
	%Gardien.adapter(mesures)
	var cadre: Vector2 = get_theme_stylebox(&"panel").get_minimum_size()
	%Gardien.cadrer_portrait(mesures.zones.pied.size.y - cadre.y + RETRAIT_PORTRAIT)
	%Gardien.etroit = mesures.zones.pied.size.x < MesuresMulti.PIED_ETROIT
	%Gardien.en_ligne = not %Gardien.etroit and (mesures.duel or not mesures.large)
	%Gardien.ailes = mesures.large and not mesures.duel
	var ailes: float = MARGE_AILES if %Gardien.ailes else 0.0
	%MargeGardien.add_theme_constant_override(&"margin_left", roundi(ailes))
	%MargeGardien.add_theme_constant_override(&"margin_right", roundi(ailes))
	_equipe.vertical = %Gardien.etroit
	for camp: Camp in _camps:
		camp.jauge.custom_minimum_size = Vector2(LARGEUR_JAUGE if mesures.large else 64.0, 14 * mesures.unite if mesures.large else 10.0)
		camp.jauge.size_flags_horizontal = SIZE_EXPAND_FILL if mesures.large else SIZE_FILL
	_montrer()


## Retire du détail jusqu'à ce que la rangée tienne à côté du choix de bonus.
func ajuster() -> void:
	if _mesures == null:
		return
	for detail: Detail in Detail.values():
		_detailler(detail)
		if get_combined_minimum_size().x <= _mesures.zones.pied.size.x:
			return


func _detailler(detail: Detail) -> void:
	var limite: float = LARGEUR_NOM if detail < Detail.NOMS_COURTS or detail == Detail.ADVERSAIRE_SEUL else minf(LARGEUR_NOM_COURTE, _mesures.zones.pied.size.x * 0.45)
	for indice: int in _camps.size():
		var camp: Camp = _camps[indice]
		# Le bandeau montre déjà mon château : faute de place, seul l'adversaire reste.
		var montre: bool = indice == 1 or detail < Detail.ADVERSAIRE_SEUL
		camp.nom.visible = montre
		camp.jauge.visible = montre
		camp.tues.visible = montre and detail < Detail.ESSENTIEL
		camp.pv.visible = montre and detail < Detail.SANS_PV
		_mesurer_nom(camp.nom, limite)
	_epees.visible = detail < Detail.ADVERSAIRE_SEUL
	for allie: Allie in _allies:
		allie.etat.visible = detail < (Detail.NOMS_COURTS if allie.present else Detail.ESSENTIEL)
		_mesurer_nom(allie.nom, limite)
	if _or_partage != null:
		_or_partage.visible = detail < Detail.SANS_PV


func marquer(moi: String, vue: VersusViewDto) -> void:
	var adverse: VersusViewDto.Opponent = vue.opponent
	if adverse == null or vue.board == null:
		return
	_remplir(_camps[0], moi, vue.score, vue.board.castle_hp, vue.board.castle_max_hp)
	_remplir(_camps[1], adverse.username, adverse.score, adverse.castle_hp, adverse.castle_max_hp)
	_score.set_meta("rempli", true)
	_montrer()


## Qui défend le château, et qui est encore là. L'or est commun.
func equiper(joueurs: Array[MatchStateDto.Player], moi: String) -> void:
	var etat: String = ""
	for joueur: MatchStateDto.Player in joueurs:
		etat += "%s %s " % [joueur.id, joueur.connected]
	if etat == _etat_equipe:
		return
	_etat_equipe = etat
	for ancien: Node in _equipe.get_children():
		_equipe.remove_child(ancien)
		ancien.queue_free()
	_allies.clear()
	for joueur: MatchStateDto.Player in joueurs:
		_ajouter_allie(joueur, joueur.id == moi)
	_or_partage = _icone_et_texte(_equipe, 10, "Or partagé", &"DuelScore")
	_equipe.set_meta("rempli", not joueurs.is_empty())
	_montrer()


func oublier() -> void:
	_etat_equipe = ""
	for rangee: BoxContainer in [_score, _equipe]:
		rangee.set_meta("rempli", false)
	%Gardien.hide()
	_montrer()


func _montrer() -> void:
	var gardien: bool = %Gardien.visible
	%MargeGardien.visible = gardien
	for rangee: BoxContainer in [_score, _equipe]:
		rangee.visible = not gardien and rangee.get_meta("rempli", false)
	ajuster()


func _construire_score() -> void:
	for indice: int in 2:
		var camp: Camp = Camp.new()
		_camps.append(camp)
		var rangee: Array[Control] = [camp.nom, camp.tues, camp.pv, camp.jauge]
		if indice == 1:
			rangee.reverse()
			_epees.texture = EPEES
			_epees.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_epees.custom_minimum_size = Vector2(24, 24)
			_epees.size_flags_vertical = SIZE_SHRINK_CENTER
			_score.add_child(_epees)
		camp.jauge.inverse = indice == 0
		camp.jauge.size_flags_vertical = SIZE_SHRINK_CENTER
		camp.nom.theme_type_variation = &"DuelNom" if indice == 0 else &"DuelNomAdverse"
		camp.nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		camp.tues.theme_type_variation = &"DuelScore"
		camp.pv.theme_type_variation = &"HudPv"
		for element: Control in rangee:
			element.texture_filter = TEXTURE_FILTER_LINEAR if element is Label else TEXTURE_FILTER_PARENT_NODE
			_score.add_child(element)


func _remplir(camp: Camp, nom: String, tues: int, pv: int, maximum: int) -> void:
	camp.nom.text = nom
	camp.tues.text = "%d tués" % tues
	camp.pv.text = "%d PV" % maxi(pv, 0)
	camp.jauge.ratio = float(pv) / maxi(1, maximum)
	camp.jauge.queue_redraw()


func _mesurer_nom(nom: Label, limite: float) -> void:
	var police: Font = nom.get_theme_font(&"font")
	var naturelle: float = police.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size(&"font_size")).x
	nom.custom_minimum_size.x = minf(ceilf(naturelle) + 2, limite)


func _ajouter_allie(joueur: MatchStateDto.Player, moi: bool) -> void:
	var large: bool = _mesures != null and _mesures.large
	var plaque: Container = PanelContainer.new() if large else HBoxContainer.new()
	plaque.theme_type_variation = &"DuelPlaque" if large else &"DuelRangee"
	plaque.size_flags_vertical = SIZE_SHRINK_CENTER
	_equipe.add_child(plaque)
	var ligne: HBoxContainer = _icone_et_texte(plaque, 1, joueur.username, &"DuelNom")
	var etat: String = "toi" if moi else "en ligne"
	var allie: Allie = Allie.new()
	allie.present = joueur.connected
	allie.nom = ligne.get_child(-1)
	allie.nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	allie.etat = _libelle(ligne, etat if joueur.connected else "déconnecté", &"AllieEtat" if joueur.connected else &"AllieAbsent")
	if not joueur.connected:
		allie.nom.theme_type_variation = &"DuelNomAdverse"
	_allies.append(allie)


func _icone_et_texte(parent: Control, symbole: int, texte: String, style: StringName) -> HBoxContainer:
	var ligne: HBoxContainer = HBoxContainer.new()
	ligne.theme_type_variation = &"DuelRangee"
	ligne.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(ligne)
	var image: TextureRect = TextureRect.new()
	if _catalogue != null:
		image.texture = Hud.extrait(TextureCache.get_texture(_catalogue.habillage.path_join("../accueil/icons.png")), symbole, 12)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2.ONE * (24 if _mesures != null and _mesures.large else 18)
	image.size_flags_vertical = SIZE_SHRINK_CENTER
	ligne.add_child(image)
	_libelle(ligne, texte, style)
	return ligne


func _libelle(parent: Control, texte: String, style: StringName) -> Label:
	var libelle: Label = Label.new()
	libelle.text = texte
	libelle.theme_type_variation = style
	libelle.texture_filter = TEXTURE_FILTER_LINEAR
	parent.add_child(libelle)
	return libelle
