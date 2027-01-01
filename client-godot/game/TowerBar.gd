class_name TowerBar
extends GridContainer
## Barre de construction : un bouton par tour du catalogue serveur (GET /api/v1/towers),
## partagée par le solo et le multijoueur.
##
## L'écran renseigne l'état (or, tours posées, meilleure vague, occupation) puis
## appelle refresh(). Affichage seulement : le serveur revalide tout à la pose.

signal tower_selected(spec: TowerSpecDto)

var catalog: Array[TowerSpecDto] = []
## Déblocages par meilleure vague du compte : vérifiés en solo ; le multijoueur
## ne les applique pas (MatchService), l'écran le désactive alors.
var check_unlocks: bool = true
var best_wave: int = 0
var gold: int = 0
## Tours posées sur la carte (plafond simultané, ex. 6 murs).
var placed: Array[TowerDto] = []
## Écran occupé (appel en cours, vague rejouée, partie absente) : boutons grisés.
var busy: bool = false

var _group: ButtonGroup = ButtonGroup.new()


## Un bouton par tour, dans l'ordre du serveur ; la première est sélectionnée.
func setup(specs: Array[TowerSpecDto]) -> void:
	catalog = specs
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for spec: TowerSpecDto in catalog:
		var button: Button = _nouvelle_case()
		button.toggle_mode = true
		button.button_group = _group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_meta("tower_type", spec.type)
		button.toggled.connect(_on_toggled.bind(spec))
		add_child(button)
	refresh()
	if get_child_count() > 0:
		(get_child(0) as Button).button_pressed = true


## Libellés et disponibilité : coût, verrou de vague, plafond, or.
func refresh() -> void:
	for child: Node in get_children():
		var button: Button = child as Button
		var spec: TowerSpecDto = spec_of(str(button.get_meta("tower_type", "")))
		if spec == null:
			continue
		if _locked(spec):
			button.text = "%s\nvague %d" % [TowerNames.short(spec.type), spec.unlock_wave]
		elif spec.max_count > 0:
			button.text = "%s\n%d · %d/%d" % [TowerNames.short(spec.type), spec.cost, count_of(spec.type), spec.max_count]
		else:
			button.text = "%s\n%d or" % [TowerNames.short(spec.type), spec.cost]
		if button.has_node("Libelle"):
			var libelle: Label = button.get_node("Libelle")
			libelle.text = TowerNames.label(spec.type)
			var prix: Label = button.get_node("Prix")
			prix.text = "Vague %d" % spec.unlock_wave if _locked(spec) else "%d or" % spec.cost
			button.text = ""
			libelle.modulate = Color("acb3c2") if _locked(spec) else Color.WHITE
		button.tooltip_text = indication(spec)
		button.disabled = busy or not unavailable_reason(spec).is_empty()


func _nouvelle_case() -> Button:
	var case_simple: Button = Button.new()
	case_simple.theme_type_variation = &"SmallButton"
	return case_simple


func selected_spec() -> TowerSpecDto:
	var pressed: BaseButton = _group.get_pressed_button()
	if pressed == null:
		return null
	return spec_of(str(pressed.get_meta("tower_type", "")))


func select_slot(index: int) -> String:
	if index < 0 or index >= get_child_count():
		return ""
	var button: Button = get_child(index) as Button
	if button.disabled:
		return unavailable_reason(catalog[index])
	button.button_pressed = true
	return ""


func clear_selection() -> void:
	var button: BaseButton = _group.get_pressed_button()
	if button != null:
		button.button_pressed = false


func spec_of(type: String) -> TowerSpecDto:
	for spec: TowerSpecDto in catalog:
		if spec.type == type:
			return spec
	return null


func count_of(type: String) -> int:
	var count: int = 0
	for tower: TowerDto in placed:
		if tower.type == type:
			count += 1
	return count


## Pourquoi la tour ne peut pas être posée maintenant ; "" si rien ne l'empêche.
func unavailable_reason(spec: TowerSpecDto) -> String:
	var motif: String = _empechement(spec)
	if motif.is_empty():
		return ""
	return "%s : %s." % [TowerNames.label(spec.type), motif.left(1).to_lower() + motif.substr(1)]


func _empechement(spec: TowerSpecDto) -> String:
	if _locked(spec):
		return "Se débloque à la vague %d" % spec.unlock_wave
	if spec.max_count > 0 and count_of(spec.type) >= spec.max_count:
		return "%d au maximum en même temps" % spec.max_count
	if gold < spec.cost:
		return "Il te manque %d or" % (spec.cost - gold)
	return ""


## Infobulle d'une case : ce qui manque pour poser la tour, sinon ses chiffres. Le panneau
## montre déjà le nom et le prix de chaque tour, et la fiche de celle qui est choisie.
func indication(spec: TowerSpecDto) -> String:
	var motif: String = _empechement(spec)
	if not motif.is_empty():
		return motif
	return "" if spec == selected_spec() else fiche(spec)


## Chiffres au niveau 1.
func fiche(spec: TowerSpecDto) -> String:
	var stats: TowerSpecDto.Level = spec.level(1)
	if stats == null:
		return ""
	if spec.on_corridor:
		return "%d\u00a0PV · se pose sur la route, %d au maximum" % [stats.max_hp, spec.max_count]
	return "Dégâts %d · portée %s · %d\u00a0PV" % [stats.damage, Nombres.francais(stats.range_cells), stats.max_hp]


## Règle commune au survol, qui colore la case, et au clic, qui explique le
## refus. Elle n'anticipe pas le débit du serveur.
func motif_refus(spec: TowerSpecDto, carte: MapLayoutDto, cellule: Vector2i) -> String:
	for tour: TowerDto in placed:
		if tour.cell == cellule:
			return "Case occupée"
	if spec.on_corridor:
		if not carte.is_corridor(cellule):
			return "Mur sur le couloir uniquement"
	elif not carte.is_buildable(cellule):
		return "Pas sur le couloir" if carte.is_corridor(cellule) else "Pose impossible"
	return unavailable_reason(spec)


func _locked(spec: TowerSpecDto) -> bool:
	return check_unlocks and not spec.is_unlocked(best_wave)


func _on_toggled(pressed: bool, spec: TowerSpecDto) -> void:
	for case_tour: Node in get_children():
		(case_tour as Button).tooltip_text = indication(catalog[case_tour.get_index()])
	if pressed:
		tower_selected.emit(spec)


## Portraits de la grille multijoueur. Le solo compose ses propres cases (CasesDefense).
func illustrer(atlas: Fortifications, visuels: VisualCatalog) -> void:
	if atlas.texture == null:
		return
	for enfant: Node in get_children():
		var bouton: Button = enfant as Button
		bouton.theme_type_variation = &"CommandeBataille"
		bouton.custom_minimum_size.y = 60
		bouton.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var portrait: PortraitTour = PortraitTour.new()
		portrait.name = "Portrait"
		portrait.type = str(bouton.get_meta("tower_type"))
		portrait.atlas = atlas
		portrait.repli = visuels.tower("WALL").base_texture()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bouton.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		portrait.scale = Vector2.ONE * 1.65
		portrait.position = Vector2(15, bouton.size.y * 0.5 - 26)
		var libelle: Label = Label.new()
		libelle.name = "Libelle"
		libelle.theme_type_variation = &"TitreBataille"
		libelle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bouton.add_child(libelle)
		libelle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		libelle.offset_left = 65
		libelle.offset_bottom = -18
		var prix: Label = Label.new()
		prix.name = "Prix"
		prix.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prix.theme_type_variation = &"Rubrique"
		prix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bouton.add_child(prix)
		prix.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		prix.offset_top = 23
		prix.offset_left = 65
	refresh()


## En portrait le web place les cinq emplacements sur une rangée.
func adapter_multi(large: bool, portrait: bool) -> void:
	columns = maxi(1, get_child_count()) if portrait else 1
	for enfant: Node in get_children():
		var bouton: Button = enfant as Button
		bouton.custom_minimum_size.y = 0
		bouton.size_flags_vertical = SIZE_EXPAND_FILL
		bouton.clip_text = true
		if not bouton.has_node("Libelle"):
			continue
		var image: PortraitTour = bouton.get_node("Portrait")
		var nom: Label = bouton.get_node("Libelle")
		var prix: Label = bouton.get_node("Prix")
		image.grand = true
		image.scale = Vector2.ONE
		image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		image.anchor_right = 0.3
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		prix.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nom.theme_type_variation = &"TitreBataille" if large else &"DetailsBataille"
		nom.offset_left = 0
		nom.anchor_left = 0.3
		nom.offset_bottom = -18 if large else -13
		prix.offset_top = 23 if large else 13
		prix.anchor_left = 0.3
		prix.offset_left = 0
		if portrait:
			image.anchor_right = 1
			image.anchor_bottom = 0.52
			nom.anchor_left = 0
			nom.anchor_top = 0.46
			nom.theme_type_variation = &"SmallLabel"
			nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			prix.anchor_left = 0
			prix.anchor_top = 0.74
			prix.offset_top = 0
			prix.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			nom.anchor_top = 0
			prix.anchor_top = 0
