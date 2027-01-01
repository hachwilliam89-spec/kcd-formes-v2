class_name LeaderboardPanel
extends Control
## Classement ouvert pendant une partie, par-dessus le plateau. Se ferme en touchant le
## fond ou la croix. Le contenu est partagé avec l’accueil (`TableauClassement`).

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
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	panel.add_child(box)

	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var trophy: Texture2D = TextureCache.icone_cour(TextureCache.get_texture("res://assets/accueil/icons.png"), 3)
	if trophy != null:
		var icon: TextureRect = TextureRect.new()
		icon.texture = trophy
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(16, 16)
		head.add_child(icon)
	var title: Label = Label.new()
	title.text = "Classement"
	title.theme_type_variation = &"HeadingLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_fermer = Button.new()
	_fermer.text = "✕"
	_fermer.accessibility_name = "Fermer le classement"
	_fermer.theme_type_variation = &"FlatButton"
	_fermer.pressed.connect(hide)
	head.add_child(_fermer)

	_tableau = TableauClassement.new()
	box.add_child(_tableau)


## Ouvre le classement sur l'onglet de la carte jouée.
func open(current_map: String) -> void:
	visible = true
	_fermer.grab_focus()
	await _tableau.ouvrir(current_map)
