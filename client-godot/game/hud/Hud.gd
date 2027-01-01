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

	func _draw() -> void:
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
var _presentation: Dictionary
var _carte: String

const DUCHES: Array[String] = ["DUCHÉ DU PRINTEMPS", "DUCHÉ DE L’ÉTÉ", "DUCHÉ DE L’AUTOMNE", "DUCHÉ DE L’HIVER"]
const CADRAGES: Array[Vector2] = [Vector2(0.1, 0.7), Vector2(0.42, 0.7), Vector2(0.78, 0.7), Vector2(1, 0.68)]
const ROLES: Dictionary = {"ARCHER": "Tir rapide", "MAGE": "Rayon continu", "CATAPULT": "Dégâts de zone",
	"BALLISTA": "Longue portée", "WALL": "Barrage"}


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
	%Role.possibles = PackedStringArray(ROLES.values())
	%Conseil.possibles = PackedStringArray(_presentation.get("tours", {}).values())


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
