class_name AideCommandes
extends ColorRect
## Tableau « Commandes » de BattleHeader, défilable sur les fenêtres courtes.

const LIGNES: Array = [
	["Action", "Clavier", "Manette"],
	["Viser", "Flèches · ZQSD / WASD", "Stick gauche ou croix"],
	["Choisir une tour", "1 à 5", "LB / RB"],
	["Valider", "Entrée", "A"],
	["Retour", "Échap", "B"],
	["Parcourir les commandes", "Tab / Maj + Tab", "Y puis croix"],
	["Couper le son", "M", "LT"],
]
const ENVOIS: Array = ["Envois", "Tab", "X"]
const LANCEMENT: Array = ["Lancer la vague", "Espace", "X"]
const PAUSE: Array = ["Pause", "P", "Start"]
const VITESSE: Array = ["Vitesse x1 ou x2", "V", "RT"]
const AIDE: Array = ["Aide", "?", "Select"]

## Le solo suit les tailles du web ; le multijoueur garde le thème commun.
const STYLES_MULTI: Dictionary[String, StringName] = {
	"cadre": &"PanneauBataille", "colonne": &"", "titre": &"TitleLabel", "tableau": &"",
	"entete": &"Rubrique", "case": &"DetailsBataille", "note": &"Rubrique", "fermer": &"CommandeBataille",
}
const STYLES_SOLO: Dictionary[String, StringName] = {
	"cadre": &"HudPanneauAide", "colonne": &"HudAideColonne", "titre": &"HudAideTitre", "tableau": &"HudAideTableau",
	"entete": &"HudAideEntete", "case": &"HudAideCase", "note": &"HudAideNote", "fermer": &"HudAideFermer",
}
## Parts de largeur des colonnes du tableau dans le navigateur.
const COLONNES_SOLO: Array[float] = [193, 174, 164]
const HAUTEUR_LIGNE_MULTI: float = 31

enum Mode { MULTI, SURVIE_SOLO }

@export var mode: Mode = Mode.MULTI

var _styles: Dictionary[String, StringName]

@onready var _cadre: PanelContainer = PanelContainer.new()
@onready var _pages: ScrollContainer = ScrollContainer.new()
@onready var _texte: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	_styles = STYLES_SOLO if mode == Mode.SURVIE_SOLO else STYLES_MULTI
	add_child(_cadre)
	_cadre.theme_type_variation = _styles.cadre
	_cadre.add_child(_pages)
	_pages.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pages.follow_focus = true
	_pages.add_child(_texte)
	_texte.theme_type_variation = _styles.colonne
	_texte.size_flags_horizontal = SIZE_EXPAND_FILL
	_libelle(_texte, "Commandes", _styles.titre)
	_remplir_tableau()
	_libelle(_texte, "Sans curseur, la première validation affiche la case visée.", _styles.note)
	var fermer: Button = Button.new()
	fermer.text = "Fermer"
	fermer.theme_type_variation = _styles.fermer
	fermer.custom_minimum_size = Vector2(110, 44)
	fermer.size_flags_horizontal = SIZE_SHRINK_CENTER
	fermer.pressed.connect(hide)
	_texte.add_child(fermer)
	%Commandes.pressed.connect(ouvrir)
	resized.connect(_adapter)
	_texte.minimum_size_changed.connect(_adapter)


func _remplir_tableau() -> void:
	var tableau: GridContainer = GridContainer.new()
	tableau.theme_type_variation = _styles.tableau
	tableau.columns = 3
	_texte.add_child(tableau)
	for ligne: Array in _lignes():
		for colonne: int in tableau.columns:
			var cellule: Label = _libelle(tableau, ligne[colonne], _styles.entete if ligne == LIGNES[0] else _styles.case)
			cellule.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			cellule.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cellule.size_flags_vertical = SIZE_FILL
			if mode == Mode.SURVIE_SOLO:
				cellule.size_flags_stretch_ratio = COLONNES_SOLO[colonne]
	tableau.draw.connect(_separer.bind(tableau))


func _lignes() -> Array:
	var lignes: Array = LIGNES.duplicate()
	if mode == Mode.SURVIE_SOLO:
		lignes.append(LANCEMENT)
		# La campagne se rejoue sans pause ni accélération : Start y ouvre le menu.
		if not Router.est_campagne_solkar():
			lignes.append(PAUSE)
			lignes.append(VITESSE)
	elif get_parent().has_node("SendBox"):
		lignes.append(ENVOIS)
	lignes.append(AIDE)
	return lignes


func _libelle(parent: Control, valeur: String, style: StringName) -> Label:
	var texte: Label = Label.new()
	texte.text = valeur
	texte.theme_type_variation = style
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.size_flags_horizontal = SIZE_EXPAND_FILL
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if mode == Mode.MULTI:
		texte.custom_minimum_size.y = HAUTEUR_LIGNE_MULTI
	parent.add_child(texte)
	return texte


func _separer(tableau: GridContainer) -> void:
	for i: int in range(0, tableau.get_child_count(), tableau.columns):
		var cellule: Control = tableau.get_child(i)
		var bas: float = cellule.get_rect().end.y
		tableau.draw_line(Vector2(0, bas), Vector2(tableau.size.x, bas), Color("bb985642"))


func _adapter() -> void:
	_cadre.size = Vector2(minf(600, size.x * 0.96), minf(_texte.get_combined_minimum_size().y + _bordures(), size.y * 0.92))
	_cadre.position = (size - _cadre.size) / 2


func _bordures() -> float:
	return _cadre.get_theme_stylebox(&"panel").get_minimum_size().y


func ouvrir() -> void:
	%Menu.hide()
	get_viewport().gui_release_focus()
	show()
	_adapter()
	_pages.scroll_vertical = 0


func _gui_input(evenement: InputEvent) -> void:
	if evenement is InputEventMouseButton and evenement.pressed and evenement.button_index == MOUSE_BUTTON_LEFT:
		hide()
