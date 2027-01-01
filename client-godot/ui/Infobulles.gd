extends CanvasLayer
## Infobulles de tous les écrans. Celles du moteur suivent le curseur et grandissent avec la
## fenêtre : elles couvraient le plateau. Leur délai est donc rendu inatteignable dans
## project.godot (gui/timers/tooltip_delay_sec), et `tooltip_text` est affiché ici.

## Le plateau d’une partie, que les infobulles laissent visible.
const GROUPE_PLATEAU: StringName = &"plateau"
## Les écrans qui recouvrent la partie. Le moteur ne recalcule l’élément survolé qu’au
## prochain mouvement de souris : sans ce groupe, l’infobulle resterait devant eux.
const GROUPE_VOILES: StringName = &"voile"
const DELAI: float = 0.4
const LARGEUR_MAXIMALE: float = 240
## En dessous, un texte sur le côté serait coupé à chaque mot.
const LARGEUR_MINIMALE: float = 84
const ECART: float = 6
## Ornement du plateau, que l’infobulle peut recouvrir quand la place est étroite.
const BORD_PLATEAU: float = 12

var _cible: Control
var _attente: float = 0
## Pas un conteneur : avant sa première mise en page, un texte qui va à la ligne compte une
## ligne par lettre et l’étirerait.
var _cadre: Panel = Panel.new()
var _texte: Label = Label.new()


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cadre.theme_type_variation = &"CadreInfobulle"
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texte.theme_type_variation = &"TexteInfobulle"
	_texte.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_cadre)
	_cadre.add_child(_texte)
	hide()


func _process(delta: float) -> void:
	var survolee: Control = _element_survole()
	if survolee != null and (not survolee.is_visible_in_tree() or _est_recouvert(survolee)):
		survolee = null
	if survolee != _cible:
		_cible = survolee
		_attente = 0
		hide()
	if _cible == null:
		return
	# Après un clic, l’infobulle ne revient qu’au survol suivant.
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_attente = INF
		hide()
	elif visible:
		montrer(_cible)
	elif _attente < DELAI:
		_attente += delta
		if _attente >= DELAI:
			montrer(_cible)


func montrer(element: Control) -> void:
	var message: String = element.get_tooltip()
	if message.is_empty():
		hide()
		return
	_cible = element
	_texte.text = message
	var echelle: float = PixelsCss.echelle(get_window())
	var place: Rect2 = placer(_zone(element), get_viewport().get_visible_rect(), _plateau(), _mesurer, echelle)
	_cadre.scale = Vector2.ONE * echelle
	_cadre.position = place.position
	_cadre.size = place.size / echelle
	var fond: StyleBox = _cadre.get_theme_stylebox(&"panel")
	_texte.position = fond.get_offset()
	_texte.size = _cadre.size - fond.get_minimum_size()
	show()


func texte() -> String:
	return _texte.text


func cadre() -> Panel:
	return _cadre


## Choisit la place qui couvre le moins le plateau. `mesurer` donne la taille du texte
## encadré pour une largeur permise, en pixels logiques comme les constantes.
static func placer(cible: Rect2, ecran: Rect2, plateau: Rect2, mesurer: Callable, echelle: float) -> Rect2:
	var cotes: Array[Rect2] = _sur_les_cotes(cible, ecran, plateau, mesurer, echelle)
	var verticales: Array[Rect2] = _dessus_dessous(cible, ecran, mesurer, echelle)
	# Dans une colonne de cases, le côté évite de masquer la case voisine.
	var en_colonne: bool = cible.end.y > plateau.position.y and cible.position.y < plateau.end.y
	var places: Array[Rect2] = cotes + verticales if en_colonne else verticales + cotes
	var meilleure: Rect2 = places[0]
	for place: Rect2 in places:
		if _recouvrement(place, plateau) < _recouvrement(meilleure, plateau):
			meilleure = place
	return meilleure


static func _sur_les_cotes(cible: Rect2, ecran: Rect2, plateau: Rect2, mesurer: Callable, echelle: float) -> Array[Rect2]:
	var ecart: float = ECART * echelle
	var gauche: float = ecran.position.x
	var droite: float = ecran.end.x
	if cible.end.y > plateau.position.y and cible.position.y < plateau.end.y:
		if plateau.end.x <= cible.position.x:
			gauche = plateau.end.x
		elif plateau.position.x >= cible.end.x:
			droite = plateau.position.x
	var places: Array[Rect2] = []
	for a_gauche: bool in [true, false]:
		var libre: float = (cible.position.x - gauche if a_gauche else droite - cible.end.x) - ecart
		if libre < LARGEUR_MINIMALE * echelle:
			continue
		var taille: Vector2 = mesurer.call(minf(libre / echelle, LARGEUR_MAXIMALE)) * echelle
		if taille.x > libre:
			continue
		var x: float = cible.position.x - ecart - taille.x if a_gauche else cible.end.x + ecart
		var y: float = clampf(cible.get_center().y - taille.y / 2, ecran.position.y, ecran.end.y - taille.y)
		places.append(Rect2(Vector2(x, y), taille))
	return places


static func _dessus_dessous(cible: Rect2, ecran: Rect2, mesurer: Callable, echelle: float) -> Array[Rect2]:
	var ecart: float = ECART * echelle
	var taille: Vector2 = mesurer.call(LARGEUR_MAXIMALE) * echelle
	var x: float = clampf(cible.get_center().x - taille.x / 2, ecran.position.x + ecart, ecran.end.x - ecart - taille.x)
	var dessous: Rect2 = Rect2(Vector2(x, cible.end.y + ecart), taille)
	var dessus: Rect2 = Rect2(Vector2(x, cible.position.y - ecart - taille.y), taille)
	if dessous.end.y > ecran.end.y:
		return [dessus]
	if dessus.position.y < ecran.position.y:
		return [dessous]
	return [dessous, dessus]


static func _recouvrement(place: Rect2, plateau: Rect2) -> float:
	return place.intersection(plateau).get_area()


## Comme le moteur, un élément sans texte laisse parler son parent s’il lui passe la souris.
func _element_survole() -> Control:
	var element: Control = get_viewport().gui_get_hovered_control()
	while element != null and element.get_tooltip().is_empty():
		if element.mouse_filter == Control.MOUSE_FILTER_STOP:
			return null
		element = element.get_parent() as Control
	return element


func _est_recouvert(element: Control) -> bool:
	for voile: Node in get_tree().get_nodes_in_group(GROUPE_VOILES):
		if (voile as Control).is_visible_in_tree() and not voile.is_ancestor_of(element):
			return true
	return false


func _mesurer(largeur: float) -> Vector2:
	var marges: Vector2 = _cadre.get_theme_stylebox(&"panel").get_minimum_size()
	var police: Font = _texte.get_theme_font(&"font")
	var corps: int = _texte.get_theme_font_size(&"font_size")
	var texte_seul: Vector2 = police.get_multiline_string_size(_texte.text, HORIZONTAL_ALIGNMENT_CENTER,
		largeur - marges.x, corps)
	return texte_seul.ceil() + marges + Vector2(1, 0)


func _plateau() -> Rect2:
	for zone: Node in get_tree().get_nodes_in_group(GROUPE_PLATEAU):
		if (zone as Control).is_visible_in_tree():
			return _zone(zone as Control).grow(-BORD_PLATEAU * PixelsCss.echelle(get_window()))
	return Rect2()


static func _zone(element: Control) -> Rect2:
	return element.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, element.size)
