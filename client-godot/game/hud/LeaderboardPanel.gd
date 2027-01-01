class_name LeaderboardPanel
extends Control
## Classement ouvert pendant une partie, par-dessus le plateau. Se ferme en touchant le
## fond ou la croix. Le contenu est partagé avec l’accueil (`TableauClassement`).

## Titre, onglets, marges et place du joueur, en pixels logiques.
const HAUTEUR_FIXE: float = 250
const HAUTEUR_LIGNE: float = 26
const LARGEUR_GLISSIERE: float = 6

var _fermer: Button
var _tableau: TableauClassement


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	# Au-dessus des repères et des voiles du plateau (z 2 à 4).
	z_index = 10
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.pressed:
			hide())
	add_child(shade)

	var center: CenterContainer = CenterContainer.new()
	resized.connect(_adapter.bind(center))
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"PanneauBilan"
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)
	var margins: MarginContainer = MarginContainer.new()
	margins.theme_type_variation = &"MargesBilan"
	panel.add_child(margins)
	var box: VBoxContainer = VBoxContainer.new()
	box.theme_type_variation = &"ColonneBilan"
	margins.add_child(box)

	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var trophy: Texture2D = TextureCache.icone_cour(TextureCache.get_texture("res://assets/accueil/icons.png"), 3)
	if trophy != null:
		var icon: TextureRect = TextureRect.new()
		icon.texture = trophy
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(24, 24)
		head.add_child(icon)
	var title: Label = Label.new()
	title.text = "Classement"
	title.theme_type_variation = &"TitreFenetre"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_fermer = Button.new()
	_fermer.text = "×"
	_fermer.accessibility_name = "Fermer le classement"
	_fermer.theme_type_variation = &"CommandeBataille"
	_fermer.custom_minimum_size = Vector2(36, 36)
	_fermer.pressed.connect(hide)
	head.add_child(_fermer)

	_tableau = TableauClassement.new()
	_tableau.theme = _theme_de_glissiere()
	box.add_child(_tableau)
	ThemeAccueil.adoucir_textes(self, true)
	_adapter(center)


## La barre de défilement reprend les couleurs du HUD, et un espace la sépare des vagues.
func _theme_de_glissiere() -> Theme:
	var glissiere: StyleBoxFlat = StyleBoxFlat.new()
	glissiere.bg_color = Color("111728")
	glissiere.content_margin_left = LARGEUR_GLISSIERE * 2
	glissiere.expand_margin_left = -LARGEUR_GLISSIERE
	var curseur: StyleBoxFlat = glissiere.duplicate()
	curseur.bg_color = Color("936635")
	var habillage: Theme = Theme.new()
	habillage.set_stylebox(&"scroll", &"VScrollBar", glissiere)
	for etat: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		habillage.set_stylebox(etat, &"VScrollBar", curseur)
	return habillage


## Le panneau garde sa taille en pixels logiques, comme le HUD.
func _adapter(center: CenterContainer) -> void:
	var zoom: float = PixelsCss.echelle(get_window())
	center.scale = Vector2.ONE * zoom
	center.size = size / zoom
	_tableau.lignes_visibles = clampi(int((center.size.y - HAUTEUR_FIXE) / HAUTEUR_LIGNE), 4, 10)


## Ouvre le classement sur l'onglet de la carte jouée.
func open(current_map: String) -> void:
	visible = true
	_fermer.grab_focus()
	await _tableau.ouvrir(current_map)
