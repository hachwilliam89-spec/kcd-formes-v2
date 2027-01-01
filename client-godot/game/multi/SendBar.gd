class_name SendBar
extends GridContainer
## Barre d'envoi du versus : un bouton par ennemi du catalogue serveur
## (GET /api/v1/versus/sends) — coût en or et revenu passif gagné.
##
## L'écran renseigne l'or et l'état (busy) puis appelle refresh(). Affichage
## seulement : le serveur revalide l'or à l'envoi (MatchService.sendCreep).

signal send_requested(type: String)

var catalog: Array[SendSpecDto] = []
var gold: int = 0
## Partie absente, finie, ou château tombé : boutons grisés.
var busy: bool = true


func setup(specs: Array[SendSpecDto], visuels: VisualCatalog) -> void:
	catalog = specs
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for spec: SendSpecDto in catalog:
		var button: Button = Button.new()
		button.theme_type_variation = &"CommandeBataille"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ligne: HBoxContainer = HBoxContainer.new()
		ligne.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(ligne)
		ligne.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		ligne.alignment = BoxContainer.ALIGNMENT_CENTER
		var portrait: Hud.EnemyIcon = Hud.EnemyIcon.new()
		portrait.visual = visuels.enemy(spec.type)
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		portrait.size_flags_vertical = SIZE_SHRINK_CENTER
		portrait.custom_minimum_size = Vector2(30, 30)
		ligne.add_child(portrait)
		var texte: Label = Label.new()
		texte.theme_type_variation = &"Rubrique"
		texte.mouse_filter = MOUSE_FILTER_IGNORE
		texte.text = "%s\n%d  +%d" % [EnemyNames.short(spec.type), spec.cost, spec.income]
		ligne.add_child(texte)
		button.accessibility_name = EnemyNames.label(spec.type)
		button.set_meta("send_type", spec.type)
		button.pressed.connect(func() -> void: send_requested.emit(spec.type))
		add_child(button)
	refresh()


func refresh() -> void:
	for child: Node in get_children():
		var button: Button = child as Button
		var spec: SendSpecDto = spec_of(str(button.get_meta("send_type", "")))
		if spec != null:
			button.disabled = busy or gold < spec.cost
			button.tooltip_text = "Revenu +%d par vague" % spec.income
			if gold < spec.cost:
				button.tooltip_text = "Il te manque %d or" % (spec.cost - gold)
			button.modulate = Color(0.65, 0.65, 0.65) if button.disabled else Color.WHITE


func spec_of(type: String) -> SendSpecDto:
	for spec: SendSpecDto in catalog:
		if spec.type == type:
			return spec
	return null


func disposer(vertical: bool) -> void:
	columns = 1 if vertical else maxi(1, catalog.size())
	for enfant: Node in get_children():
		var bouton: Button = enfant as Button
		bouton.custom_minimum_size = Vector2(0, 42) if vertical else Vector2(124, 42)
		bouton.size_flags_vertical = SIZE_EXPAND_FILL
