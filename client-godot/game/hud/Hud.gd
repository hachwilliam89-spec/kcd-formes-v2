class_name Hud
extends PanelContainer
## Bandeau au-dessus du plateau, comme celui du jeu web (app/game/page.tsx) : or,
## PV du château (barre verte, rouge sous 30 %), numéro de vague, et l'aperçu de la
## prochaine vague — types d'ennemis présents, nouveautés cerclées d'or, alerte Boss.
##
## Affichage seulement : l'écran lui passe l'état reçu du serveur.

## Sous ce ratio de PV, la barre du château passe au rouge.
const LOW_HP: float = 0.3


## Barre de PV du château (fond sombre, bord, remplissage).
class CastleBar:
	extends Control
	var ratio: float = 1.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("120a06"))
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color("2a1810"))
		var fill: Color = Color("59cca9") if ratio > Hud.LOW_HP else Color("d64545")
		draw_rect(Rect2(Vector2(2, 2), Vector2((size.x - 4.0) * clampf(ratio, 0.0, 1.0), size.y - 4.0)), fill)
		for i: int in range(1, 10):
			draw_line(Vector2(size.x * i / 10, 2), Vector2(size.x * i / 10, size.y - 2), Color("183137"))


## Ennemi de l'aperçu : première image de sa planche (pose de marche), comme
## EnemyIcon du web ; pastille de sa couleur si le sprite manque.
class EnemyIcon:
	extends Control
	var visual: EnemyVisual
	var anime: bool = false
	var _temps: float = 0.0
	var _image: int = 0

	func _ready() -> void:
		set_process(anime)

	func _process(delta: float) -> void:
		if visual == null:
			return
		_temps += delta
		var image: int = EnemyVisual.anim_frame(visual.walk_frames, visual.walk_fps, _temps, true)
		if image != _image:
			_image = image
			queue_redraw()

	func _draw() -> void:
		var texture: Texture2D = visual.texture() if visual != null else null
		if texture != null:
			var image: int = clampi(_image, visual.walk_frames.x, visual.walk_frames.y) if anime else 0
			draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), visual.frame_rect(image))
		elif visual != null:
			draw_circle(size * 0.5, size.x * 0.32, visual.color)


var _catalog: VisualCatalog
var _gold: Label
var _bar: CastleBar
var _hp: Label
var _wave: Label
var _preview: HBoxContainer


var _phase: Label
var _presentation: Dictionary
var _carte: String
var _fiche: VBoxContainer

const DUCHES: Array[String] = ["DUCHÉ DU PRINTEMPS", "DUCHÉ DE L’ÉTÉ", "DUCHÉ DE L’AUTOMNE", "DUCHÉ DE L’HIVER"]
const CADRAGES: Array[Vector2] = [Vector2(0.1, 0.7), Vector2(0.42, 0.7), Vector2(0.78, 0.7), Vector2(1, 0.68)]
const ROLES: Dictionary = {"ARCHER": "Tir rapide", "MAGE": "Rayon continu", "CATAPULT": "Dégâts de zone",
	"BALLISTA": "Longue portée", "WALL": "Barrage"}


func setup(catalog: VisualCatalog, carte: String) -> void:
	_catalog = catalog
	_carte = carte
	HabillageBataille.charger(catalog.habillage)
	_preview = %Apercu
	var entete: HBoxContainer = HBoxContainer.new()
	entete.theme_type_variation = &"LigneBataille"
	add_child(entete)
	var gauche: HBoxContainer = HBoxContainer.new()
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauche.theme_type_variation = &"LigneBataille"
	entete.add_child(gauche)
	var indice: int = maxi(0, catalog.duches.find(carte))
	%Saison.text = DUCHES[indice]
	var panorama: Texture2D = _texture("duches")
	if panorama != null:
		var paysage: AtlasTexture = AtlasTexture.new()
		paysage.atlas = panorama
		var taille: Vector2 = Vector2(1, 0.17) * panorama.get_width() / 4.8
		paysage.region = Rect2((panorama.get_size() - taille) * CADRAGES[indice], taille)
		%Panorama.texture = paysage
	var blasons: Texture2D = _texture("crests")
	if blasons != null:
		var blason: AtlasTexture = AtlasTexture.new()
		blason.atlas = blasons
		var taille: Vector2 = blasons.get_size() / Vector2(catalog.duches.size(), 1)
		blason.region = Rect2(Vector2(taille.x * indice, 0), taille)
		gauche.add_child(_icone(blason, Vector2(42, 42)))
	var vie: VBoxContainer = VBoxContainer.new()
	vie.theme_type_variation = &"ColonneBataille"
	vie.custom_minimum_size.x = 205
	gauche.add_child(vie)
	var ligne: HBoxContainer = HBoxContainer.new()
	vie.add_child(ligne)
	_texte(ligne, "Château")
	ligne.add_child(_spacer())
	_hp = _texte(ligne, "", &"DetailsBataille")
	_bar = CastleBar.new()
	_bar.custom_minimum_size.y = 12
	vie.add_child(_bar)
	_texte(gauche, "Campagne" if Router.est_campagne_solkar() else "Survie solo", &"ModeBataille")
	var banniere: TextureRect = _icone(_texture("banner"), Vector2(292, 59))
	banniere.stretch_mode = TextureRect.STRETCH_SCALE
	entete.add_child(banniere)
	var titres: VBoxContainer = VBoxContainer.new()
	titres.theme_type_variation = &"BanniereBataille"
	titres.alignment = BoxContainer.ALIGNMENT_CENTER
	banniere.add_child(titres)
	titres.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titres.offset_bottom = -8
	_wave = _texte(titres, "", &"VagueBataille")
	_phase = _texte(titres, "PRÉPARATION", &"PhaseBataille")
	var droite: HBoxContainer = HBoxContainer.new()
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.theme_type_variation = &"LigneBataille"
	entete.add_child(droite)
	droite.add_child(_icone(_texture("coin"), Vector2(46, 40)))
	_gold = _texte(droite, "", &"OrBataille")
	droite.add_child(_spacer())
	var volume: HSlider = HSlider.new()
	volume.custom_minimum_size.x = 86
	volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume.tooltip_text = "Volume général"
	volume.value = Sound.volume * 100
	volume.value_changed.connect(func(valeur: float) -> void: Sound.set_volume(valeur / 100))
	droite.add_child(volume)
	var son: Button = _commande(droite, "Son")
	son.tooltip_text = "Couper ou réactiver le son"
	son.pressed.connect(func() -> void: Sound.set_muted(not Sound.muted))
	Sound.changed.connect(_actualiser_son.bind(son))
	_actualiser_son(son)
	var menu: Button = _commande(droite, "☰")
	menu.tooltip_text = "Menu de partie"
	menu.pressed.connect(func() -> void: %Menu.visible = not %Menu.visible)


func _actualiser_son(bouton: Button) -> void:
	bouton.text = "Muet" if Sound.muted else "Son"


func _commande(parent: Control, texte: String) -> Button:
	var bouton: Button = Button.new()
	bouton.theme_type_variation = &"CommandeBataille"
	bouton.custom_minimum_size = Vector2(44, 36)
	bouton.text = texte
	parent.add_child(bouton)
	return bouton


func _texte(parent: Control, texte: String, style: StringName = &"TitreBataille") -> Label:
	var nom: Label = Label.new()
	nom.theme_type_variation = style
	nom.text = texte
	nom.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if parent is VBoxContainer and style == &"DetailsBataille":
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(nom)
	return nom


func phase(texte: String) -> void:
	_phase.text = texte


func presenter_carte(decor: DecorSet) -> void:
	_presentation = decor.presentation if decor != null else {}
	%MapTitle.text = _presentation.get("nom", MapNames.label(_carte))
	%Description.text = _presentation.get("description", "")


func presenter_tour(spec: TowerSpecDto) -> void:
	if spec == null:
		%Role.text = ""
		%Conseil.text = ""
		return
	%Role.text = ROLES.get(spec.type, "")
	%Conseil.text = _presentation.get("tours", {}).get(spec.type, "")


func _texture(nom: String) -> Texture2D:
	return TextureCache.get_texture(_catalog.habillage.path_join(nom + ".png"))


func show_state(gold: int, castle_hp: int, castle_max_hp: int, wave: int) -> void:
	_gold.text = str(gold)
	set_castle(castle_hp, castle_max_hp)
	_wave.text = "Vague %d" % wave


## PV du château, en direct pendant une vague (siège).
func set_castle(hp: int, max_hp: int) -> void:
	_bar.ratio = float(hp) / max_hp if max_hp > 0 else 0.0
	_bar.queue_redraw()
	_hp.text = "%d / %d" % [maxi(hp, 0), max_hp]


func set_wave(wave: int) -> void:
	_wave.text = "Vague %d" % wave


## Prochaine vague (null : rien à annoncer, pendant une vague ou partie finie).
func show_preview(preview: WavePreviewDto) -> void:
	for child: Node in %Bestiaire.get_children():
		child.queue_free()
	for child: Node in _preview.get_children():
		_preview.remove_child(child)
		child.queue_free()
	%Resume.text = ""
	if preview == null or preview.enemy_types.is_empty():
		return
	var noms: PackedStringArray = []
	var groupe: ButtonGroup = ButtonGroup.new()
	var selection: String = preview.enemy_types[0]
	if preview.enemy_types.has("BOSS_WARLORD"):
		selection = "BOSS_WARLORD"
	elif preview.enemy_types.has("BRISEUR"):
		selection = "BRISEUR"
	_texte(%Bestiaire, "BESTIAIRE", &"Rubrique")
	for type: String in preview.enemy_types:
		var fiche: Dictionary = _presentation.get("bestiaire", {}).get(type, {})
		var nom: String = fiche.get("title", EnemyNames.label(type))
		noms.append(nom)
		var visuel: EnemyVisual = _catalog.combattant(type, "", _carte)
		var icone: EnemyIcon = _portrait(_preview, visuel, 38)
		icone.tooltip_text = nom
		var bouton: Button = _commande(%Bestiaire, "")
		bouton.toggle_mode = true
		bouton.button_group = groupe
		bouton.button_pressed = type == selection
		var ligne: HBoxContainer = HBoxContainer.new()
		bouton.add_child(ligne)
		ligne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ligne.offset_left = 10
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_portrait(ligne, visuel, 38)
		var libelle: Label = _texte(ligne, nom)
		libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if preview.wave_number > 1 and preview.is_new(type):
			bouton.tooltip_text = "Nouveau"
			_texte(ligne, "✦", &"Rubrique")
		bouton.pressed.connect(_decrire.bind(type))
	%Bestiaire.add_child(_icone(_texture("rune"), Vector2(140, 16)))
	_fiche = VBoxContainer.new()
	_fiche.theme_type_variation = &"ColonneBataille"
	%Bestiaire.add_child(_fiche)
	_decrire(selection)
	%Resume.text = "Vague %d\n%s" % [preview.wave_number, " · ".join(noms)]
	%Resume.tooltip_text = %Resume.text


func _portrait(parent: Control, visuel: EnemyVisual, cote: int) -> EnemyIcon:
	var portrait: EnemyIcon = EnemyIcon.new()
	portrait.visual = visuel
	portrait.custom_minimum_size = Vector2.ONE * cote
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(portrait)
	return portrait


func _decrire(type: String) -> void:
	for enfant: Node in _fiche.get_children():
		enfant.queue_free()
	var fiche: Dictionary = _presentation.get("bestiaire", {}).get(type, {})
	if type == "BRISEUR":
		fiche = {"body": "Il traverse la ligne des héros et frappe les tours sur sa route. Un mur peut ralentir sa charge vers le palais."}
	_portrait(_fiche, _catalog.combattant(type, "", _carte), 76)
	_fiche.add_child(_icone(_texture("base"), Vector2(130, 9)))
	_texte(_fiche, fiche.get("title", EnemyNames.label(type)))
	_texte(_fiche, fiche.get("body", ""), &"DetailsBataille")


func _icone(texture: Texture2D, dimensions: Vector2) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = dimensions
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


func _spacer() -> Control:
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spacer
