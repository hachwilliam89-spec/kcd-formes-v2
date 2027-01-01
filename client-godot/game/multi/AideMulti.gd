extends ColorRect
## Tableau de BattleHeader, défilable sur les fenêtres courtes.

const LIGNES: Array = [
	["Action", "Clavier", "Manette"],
	["Viser", "Flèches · ZQSD / WASD", "Stick gauche ou croix"],
	["Choisir une tour", "1 à 5", "LB / RB"],
	["Valider", "Entrée", "A"],
	["Retour", "Échap", "B"],
	["Parcourir les commandes", "Tab / Maj + Tab", "Y puis croix"],
	["Couper le son", "M", "LT"],
	["Envois", "Tab", "X"],
	["Aide", "?", "Select"],
]

@onready var _cadre: PanelContainer = PanelContainer.new()
@onready var _pages: ScrollContainer = ScrollContainer.new()
@onready var _texte: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	add_child(_cadre)
	_cadre.theme_type_variation = &"PanneauBataille"
	_cadre.add_child(_pages)
	_pages.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pages.follow_focus = true
	_pages.add_child(_texte)
	_texte.size_flags_horizontal = SIZE_EXPAND_FILL
	_libelle(_texte, "Commandes", &"TitleLabel")
	var tableau: GridContainer = GridContainer.new()
	tableau.columns = 3
	_texte.add_child(tableau)
	for ligne: Array in LIGNES:
		if ligne[0] == "Envois" and not get_parent().has_node("SendBox"):
			continue
		for valeur: String in ligne:
			_libelle(tableau, valeur, &"Rubrique" if ligne == LIGNES[0] else &"DetailsBataille")
	tableau.draw.connect(_separer.bind(tableau))
	_libelle(_texte, "Sans curseur, la première validation affiche la case visée.", &"Rubrique")
	var fermer: Button = Button.new()
	fermer.text = "Fermer"
	fermer.theme_type_variation = &"CommandeBataille"
	fermer.custom_minimum_size = Vector2(110, 44)
	fermer.size_flags_horizontal = SIZE_SHRINK_CENTER
	fermer.pressed.connect(hide)
	_texte.add_child(fermer)
	%Commandes.pressed.connect(ouvrir)
	resized.connect(_adapter)
	_texte.minimum_size_changed.connect(_adapter)


func _libelle(parent: Control, valeur: String, style: StringName) -> void:
	var texte: Label = Label.new()
	texte.text = valeur
	texte.theme_type_variation = style
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.size_flags_horizontal = SIZE_EXPAND_FILL
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if parent == _texte else HORIZONTAL_ALIGNMENT_LEFT
	texte.custom_minimum_size.y = 31
	parent.add_child(texte)


func _separer(tableau: GridContainer) -> void:
	for i: int in range(0, tableau.get_child_count(), tableau.columns):
		var cellule: Control = tableau.get_child(i)
		var bas: float = cellule.get_rect().end.y
		tableau.draw_line(Vector2(0, bas), Vector2(tableau.size.x, bas), Color("bb985642"))


func _adapter() -> void:
	_cadre.size = Vector2(minf(600, size.x * 0.96), minf(_texte.get_combined_minimum_size().y + 40, size.y * 0.92))
	_cadre.position = (size - _cadre.size) / 2


func ouvrir() -> void:
	%Menu.hide()
	get_viewport().gui_release_focus()
	show()
	_adapter()
	_pages.scroll_vertical = 0


func _gui_input(evenement: InputEvent) -> void:
	if evenement is InputEventMouseButton and evenement.pressed and evenement.button_index == MOUSE_BUTTON_LEFT:
		hide()
