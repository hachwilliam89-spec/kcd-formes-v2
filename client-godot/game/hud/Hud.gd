class_name Hud
extends PanelContainer
## Socle des bandeaux de combat (BattleHeader du web) : or, PV du château, vague et
## phase. BandeauSolo et BandeauMulti composent chacun leur disposition.
##
## Affichage seulement : l'écran lui passe l'état reçu du serveur.

## Sous ce ratio de PV, la barre du château passe au rouge.
const LOW_HP: float = 0.3


## Jauge de PV (`.hud-gauge`) : bandes dégradées, dix crans et double filet.
class CastleBar:
	extends Control
	const PALIERS: Array[float] = [0.0, 0.16, 0.32, 0.53, 0.8, 1.0]
	const SAINE: Array[Color] = [Color("158369"), Color("abffcd"), Color("4fd69e"), Color("23aa8c"), Color("04756b")]
	const CRITIQUE: Array[Color] = [Color("961e32"), Color("ff935b"), Color("eb493b"), Color("ba2735"), Color("7d1025")]

	var ratio: float = 1.0
	var hostile: bool = false
	## Se vide de la gauche vers la droite, pour deux jauges face à face.
	var inverse: bool = false

	func _draw() -> void:
		if inverse:
			draw_set_transform(Vector2(size.x, 0), 0, Vector2(-1, 1))
		draw_rect(Rect2(Vector2.ZERO, size).grow(3), Color("090b18"))
		draw_rect(Rect2(Vector2.ZERO, size).grow(1), Color("bc824a"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("130e18"))
		var interieur: Rect2 = Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_rect(interieur, Color("3c2330"))
		var bandes: Array[Color] = SAINE if not hostile and ratio > Hud.LOW_HP else CRITIQUE
		for i: int in bandes.size():
			var haut: float = interieur.size.y * PALIERS[i]
			var bas: float = interieur.size.y * PALIERS[i + 1]
			draw_rect(Rect2(interieur.position + Vector2(0, haut),
				Vector2(interieur.size.x * clampf(ratio, 0.0, 1.0), bas - haut)), bandes[i])
		for i: int in range(1, 11):
			draw_rect(Rect2(interieur.position + Vector2(interieur.size.x * i / 10 - 2, 0),
				Vector2(2, interieur.size.y)), Color("16092288"))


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
var _phase: Label
var _carte: String
var _blason: TextureRect
var _vie: VBoxContainer
var _mode: HBoxContainer
var _banniere: TextureRect
var _tresor: HBoxContainer
var _piece: TextureRect
var _volume: HSlider
var _son: Button

## Or à cinq chiffres, atteint en fin de longue partie : sa place est gardée d'avance.
const OR_RESERVE: String = "00000"
const SON: Texture2D = preload("res://game/hud/solo/icones/son.svg")
const SON_COUPE: Texture2D = preload("res://game/hud/solo/icones/son-coupe.svg")
const MENU: Texture2D = preload("res://game/hud/solo/icones/menu.svg")
const CADRAGES: Array[Vector2] = [Vector2(0.1, 0.7), Vector2(0.42, 0.7), Vector2(0.78, 0.7), Vector2(1, 0.68)]
const ROLES: Dictionary = {"ARCHER": "Tir rapide", "MAGE": "Rayon continu", "CATAPULT": "Dégâts de zone",
	"BALLISTA": "Longue portée", "WALL": "Barrage"}


func _texte(parent: Control, texte: String, style: StringName = &"TitreBataille") -> Label:
	var nom: Label = Label.new()
	nom.theme_type_variation = style
	nom.text = texte
	nom.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(nom)
	return nom


func phase(texte: String) -> void:
	_phase.text = texte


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


## Case d'une planche dont les images sont alignées sur une seule rangée.
static func extrait(planche: Texture2D, indice: int, colonnes: int) -> AtlasTexture:
	if planche == null:
		return null
	var image: AtlasTexture = AtlasTexture.new()
	image.atlas = planche
	var largeur: float = planche.get_width() / float(colonnes)
	image.region = Rect2(largeur * indice, 0, largeur, planche.get_height())
	return image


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


func _construire_chateau(ligne: BoxContainer, mode: String, symbole: int) -> void:
	_blason = _icone(null, Vector2.ZERO)
	ligne.add_child(_blason)
	_vie = VBoxContainer.new()
	_vie.theme_type_variation = &"HudVie"
	_vie.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(_vie)
	var mesures_vie: HBoxContainer = HBoxContainer.new()
	_vie.add_child(mesures_vie)
	_texte(mesures_vie, "Château", &"HudTitre")
	mesures_vie.add_child(_spacer())
	_hp = _texte(mesures_vie, "", &"HudPv")
	_bar = CastleBar.new()
	_vie.add_child(_bar)
	_mode = _pictogramme(ligne, symbole, mode, &"HudMode", 31)


func _blasonner() -> void:
	_blason.texture = _region("crests", maxi(0, _catalog.duches.find(_carte)), _catalog.duches.size())


func _construire_banniere(cadre: Control) -> void:
	_banniere = _icone(_texture("banner"), Vector2.ZERO)
	_banniere.stretch_mode = TextureRect.STRETCH_SCALE
	_banniere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(_banniere)
	_banniere.set_anchors_preset(Control.PRESET_CENTER)
	var titres: VBoxContainer = VBoxContainer.new()
	titres.theme_type_variation = &"HudSerre"
	titres.alignment = BoxContainer.ALIGNMENT_CENTER
	_banniere.add_child(titres)
	titres.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titres.offset_bottom = -5
	_wave = _texte(titres, "", &"HudVague")
	_phase = _texte(titres, "PRÉPARATION", &"HudPhase")


func _construire_tresor(cadre: Control) -> void:
	_tresor = HBoxContainer.new()
	_tresor.theme_type_variation = &"HudSerre"
	_tresor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(_tresor)
	_tresor.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_tresor.grow_vertical = Control.GROW_DIRECTION_BOTH
	_piece = _icone(_texture("coin"), Vector2(46, 40))
	_tresor.add_child(_piece)
	_gold = _texte(_tresor, "", &"HudOr")


func _largeur_tresor() -> float:
	var chiffres: float = _gold.get_theme_font(&"font").get_string_size(
		OR_RESERVE, HORIZONTAL_ALIGNMENT_LEFT, -1, _gold.get_theme_font_size(&"font_size")).x
	return _tresor.get_combined_minimum_size().x + maxf(chiffres - _gold.get_minimum_size().x, 0)


## Volume général et touche qui coupe le son.
func _construire_audio(parent: Control) -> void:
	_volume = HSlider.new()
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.tooltip_text = "Volume général"
	_volume.accessibility_name = _volume.tooltip_text
	_volume.value = Sound.volume * 100
	_volume.value_changed.connect(func(valeur: float) -> void: Sound.set_volume(valeur / 100))
	var audio: HBoxContainer = HBoxContainer.new()
	audio.theme_type_variation = &"HudRangeeSerree"
	parent.add_child(audio)
	audio.add_child(_volume)
	_son = _touche(audio, SON, "Couper le son")
	_son.pressed.connect(func() -> void: Sound.set_muted(not Sound.muted))
	Sound.changed.connect(_presenter_son)
	_presenter_son()


func _presenter_son() -> void:
	_son.icon = SON_COUPE if Sound.muted else SON
	_son.tooltip_text = "Réactiver le son" if Sound.muted else "Couper le son"
	_son.accessibility_name = _son.tooltip_text


func _touche(parent: Control, symbole: Texture2D, role: String) -> Button:
	var touche: Button = Button.new()
	touche.theme_type_variation = &"HudTouche"
	touche.icon = symbole
	touche.tooltip_text = role
	touche.accessibility_name = role
	touche.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(touche)
	return touche


func _pictogramme(parent: Control, indice: int, texte: String, style: StringName, cote: float) -> HBoxContainer:
	var groupe: HBoxContainer = HBoxContainer.new()
	groupe.theme_type_variation = &"HudRangeeSerree"
	parent.add_child(groupe)
	groupe.add_child(_icone(_region("../accueil/icons", indice, 12), Vector2.ONE * cote))
	_texte(groupe, texte, style)
	return groupe


func _region(planche: String, indice: int, colonnes: int) -> AtlasTexture:
	return extrait(_texture(planche), indice, colonnes)
