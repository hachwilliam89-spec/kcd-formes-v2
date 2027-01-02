class_name CarteDuche
extends Button
## Duché à choisir pour une nouvelle partie : sa vue, son blason, sa saison et son nom.

const OR: Color = Color("ffdc72")
const REPOS: Color = Color("8a6a3f")
const ETEINTE: Color = Color(0.62, 0.64, 0.74)

var _vue: VueDuche = VueDuche.new()
var _blason: TextureRect = TextureRect.new()
var _saison: Label = Label.new()
var _nom: Label = Label.new()


func _init() -> void:
	toggle_mode = true
	theme_type_variation = &"SalonCarte"
	var colonne: VBoxContainer = VBoxContainer.new()
	colonne.theme_type_variation = &"SalonSerre"
	colonne.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(colonne)
	colonne.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	_vue.size_flags_vertical = SIZE_EXPAND_FILL
	colonne.add_child(_vue)
	_blason.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_blason.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_blason.mouse_filter = MOUSE_FILTER_IGNORE
	_vue.add_child(_blason)
	_blason.set_anchors_preset(PRESET_TOP_LEFT)
	_blason.position = Vector2(6, 6)
	_blason.size = Vector2(32, 36)
	for texte: Array in [[_saison, &"SalonRubrique"], [_nom, &"SalonDuche"]]:
		var libelle: Label = texte[0]
		libelle.theme_type_variation = texte[1]
		libelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		libelle.texture_filter = TEXTURE_FILTER_LINEAR
		libelle.mouse_filter = MOUSE_FILTER_IGNORE
		libelle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		colonne.add_child(libelle)
	toggled.connect(func(_choisie: bool) -> void: queue_redraw())
	draw.connect(_eclairer)


func presenter(catalogue: VisualCatalog, carte: String) -> void:
	_vue.presenter(TextureCache.get_texture(catalogue.habillage.path_join("duches.png")), carte)
	var blasons: Texture2D = TextureCache.get_texture(catalogue.habillage.path_join("crests.png"))
	_blason.texture = Hud.extrait(blasons, maxi(0, catalogue.duches.find(carte)), catalogue.duches.size())
	_saison.text = str(MapNames.SAISONS.get(carte, "")).to_upper()
	_nom.text = MapNames.label(carte)
	accessibility_name = "%s, %s" % [_nom.text, MapNames.SAISONS.get(carte, "")]


func _eclairer() -> void:
	_vue.modulate = Color.WHITE if button_pressed or is_hovered() or has_focus() else ETEINTE


func _draw() -> void:
	var cadre: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(cadre, Color("0c1422"))
	if button_pressed:
		draw_rect(cadre.grow(-1.5), OR, false, 3)
		# Un losange en haut au centre : le choix ne tient pas qu'à la couleur.
		var centre: Vector2 = Vector2(size.x * 0.5, 2)
		draw_colored_polygon([centre + Vector2(-9, 0), centre + Vector2(0, -9), centre + Vector2(9, 0), centre + Vector2(0, 9)], OR)
	else:
		draw_rect(cadre.grow(-1), OR if is_hovered() or has_focus() else REPOS, false, 2)
