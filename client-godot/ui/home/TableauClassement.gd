class_name TableauClassement
extends VBoxContainer
## Classement par meilleure vague (GET /api/v1/leaderboard) : onglets Global et un par carte,
## les premiers, et ta ligne si tu es hors du haut du tableau. Le cadre appartient à l’écran.

const COULEUR_MOI: Color = Color("ffdc76")

## Nombre de joueurs demandés.
var limite: int = 5

var _onglet: String = ""
var _cartes: Array[String] = []
var _onglets: HFlowContainer = HFlowContainer.new()
var _lignes: VBoxContainer = VBoxContainer.new()
var _groupe: ButtonGroup = ButtonGroup.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_onglets.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(_onglets)
	_lignes.theme_type_variation = &"LignesClassement"
	add_child(_lignes)


## Ouvre le tableau sur l’onglet de la carte jouée.
func ouvrir(carte: String) -> void:
	if _cartes.is_empty():
		_annoncer("Chargement…")
		var resultat: ApiResult = await Api.list_maps()
		if not is_inside_tree():
			return
		if resultat.ok:
			_cartes.assign(DtoParse.strings(resultat.data))
		_dresser_onglets()
	await _choisir(carte if _cartes.has(carte) else "")


func _dresser_onglets() -> void:
	_vider(_onglets)
	var onglets: Array[String] = [""]
	onglets.append_array(_cartes)
	for carte: String in onglets:
		var bouton: Button = Button.new()
		bouton.text = "Global" if carte.is_empty() else MapNames.label(carte)
		bouton.toggle_mode = true
		bouton.button_group = _groupe
		bouton.theme_type_variation = &"SmallButton"
		bouton.set_meta(&"carte", carte)
		bouton.pressed.connect(_choisir.bind(carte))
		_onglets.add_child(bouton)


func _choisir(carte: String) -> void:
	_onglet = carte
	for bouton: Button in _onglets.get_children():
		bouton.set_pressed_no_signal(str(bouton.get_meta(&"carte")) == carte)
	_annoncer("Chargement…")
	var resultat: ApiResult = await Api.get_leaderboard(limite, carte)
	if _onglet != carte or not is_inside_tree():
		return # un autre onglet a été choisi entre-temps
	if not resultat.ok:
		_annoncer(resultat.error)
		return
	_presenter(LeaderboardDto.from_variant(resultat.data))


func _presenter(classement: LeaderboardDto) -> void:
	if classement == null or classement.top.is_empty():
		_annoncer("Aucun score sur cette carte pour l’instant.")
		return
	_vider(_lignes)
	var present: bool = false
	for joueur: LeaderboardDto.Entry in classement.top:
		var moi: bool = joueur.username == Session.username
		present = present or moi
		_ajouter_ligne(joueur, moi)
	if classement.me != null and not present:
		_ajouter_ligne(classement.me, true)


func _ajouter_ligne(joueur: LeaderboardDto.Entry, moi: bool) -> void:
	var ligne: HBoxContainer = HBoxContainer.new()
	_lignes.add_child(ligne)
	_ecrire(ligne, "%d." % joueur.rank, moi).custom_minimum_size.x = 22
	var nom: Label = _ecrire(ligne, joueur.username, moi)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ecrire(ligne, "vague %d" % joueur.best_wave, moi)


func _ecrire(ligne: HBoxContainer, texte: String, moi: bool) -> Label:
	var etiquette: Label = Label.new()
	etiquette.text = texte
	etiquette.theme_type_variation = &"DetailsBataille"
	if moi:
		etiquette.add_theme_color_override("font_color", COULEUR_MOI)
	ligne.add_child(etiquette)
	return etiquette


func _annoncer(message: String) -> void:
	_vider(_lignes)
	var etiquette: Label = Label.new()
	etiquette.text = message
	etiquette.theme_type_variation = &"DetailsBataille"
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lignes.add_child(etiquette)


func _vider(conteneur: Container) -> void:
	for enfant: Node in conteneur.get_children():
		conteneur.remove_child(enfant)
		enfant.queue_free()
