class_name TableauClassement
extends VBoxContainer
## Classement par meilleure vague (GET /api/v1/leaderboard) : onglets Global et un par carte,
## ta place, toujours visible, et les vingt premiers dans une liste qui défile. Le cadre
## appartient à l’écran.

const COULEUR_MOI: Color = Color("ffdc76")

const JOUEURS: int = 20
const HORS_CLASSEMENT: String = "Repousse une vague pour entrer au classement."
const INVITE_HORS_CLASSEMENT: String = "Crée un compte pour entrer au classement."

## Lignes montrées sans défiler.
var lignes_visibles: int = 10:
	set(nombre):
		lignes_visibles = nombre
		_borner()

var _onglet: String = ""
var _cartes: Array[String] = []
var _onglets: HFlowContainer = HFlowContainer.new()
var _place: Label = Label.new()
var _liste: ScrollContainer = ScrollContainer.new()
var _lignes: VBoxContainer = VBoxContainer.new()
var _groupe: ButtonGroup = ButtonGroup.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_onglets.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(_onglets)
	_place.theme_type_variation = &"DetailsBataille"
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place.add_theme_color_override("font_color", COULEUR_MOI)
	_place.hide()
	add_child(_place)
	_liste.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_liste.focus_mode = Control.FOCUS_ALL
	_liste.draw_focus_border = true
	_liste.gui_input.connect(_defiler)
	add_child(_liste)
	_lignes.theme_type_variation = &"LignesClassement"
	_lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lignes.minimum_size_changed.connect(_borner)
	_liste.add_child(_lignes)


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
	var resultat: ApiResult = await Api.get_leaderboard(JOUEURS, carte)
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
	for joueur: LeaderboardDto.Entry in classement.top:
		_ajouter_ligne(joueur, joueur.username == Session.username)
	_place.text = _phrase_de_place(classement)
	_place.show()
	_liste.scroll_vertical = 0
	_borner()


func _phrase_de_place(classement: LeaderboardDto) -> String:
	var moi: LeaderboardDto.Entry = classement.me
	if moi == null:
		return INVITE_HORS_CLASSEMENT if Session.invite else HORS_CLASSEMENT
	var rang: String = "1er" if moi.rank == 1 else "%de" % moi.rank
	return "Toi : %s sur %d · vague %d" % [rang, classement.total, moi.best_wave]


func _hauteur_de_ligne() -> float:
	var premiere: Control = _lignes.get_child(0)
	return premiere.get_combined_minimum_size().y + _lignes.get_theme_constant(&"separation")


## La liste prend la hauteur de son contenu, jusqu’à `lignes_visibles`.
func _borner() -> void:
	if not is_node_ready() or _lignes.get_child_count() == 0:
		return
	var contenu: float = ceilf(_lignes.get_combined_minimum_size().y)
	# Le contour du focus prend sa place à l'intérieur de la liste.
	var contour: float = _liste.get_theme_stylebox(&"focus").get_minimum_size().y
	_liste.custom_minimum_size.y = minf(contenu + contour, _hauteur_de_ligne() * lignes_visibles)


## Au clavier et à la manette, haut et bas font défiler ; aux deux bouts, le focus repart.
func _defiler(evenement: InputEvent) -> void:
	var sens: int = int(evenement.is_action_pressed("ui_down", true)) - int(evenement.is_action_pressed("ui_up", true))
	if sens == 0:
		return
	var avant: int = _liste.scroll_vertical
	_liste.scroll_vertical += sens * ceili(_hauteur_de_ligne())
	if _liste.scroll_vertical != avant:
		_liste.accept_event()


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
	_place.hide()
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
