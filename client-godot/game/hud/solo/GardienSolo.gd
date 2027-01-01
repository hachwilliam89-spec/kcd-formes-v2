class_name GardienSolo
extends BarreGardien
## Jauge du gardien en solo (BossBar) : portrait, ailes, nom et PV sur une ligne.

const AILE: Vector2 = Vector2(92, 66)

var _portrait: Hud.EnemyIcon = Hud.EnemyIcon.new()
var _cadre: PanelContainer = PanelContainer.new()
var _nom_gardien: Label = Label.new()
var _pv: Label = Label.new()
var _aile: Texture2D


func _init() -> void:
	super()
	_titre.hide()
	remove_child(jauge)
	var ligne: HBoxContainer = HBoxContainer.new()
	ligne.theme_type_variation = &"HudRangee"
	add_child(ligne)
	_cadre.theme_type_variation = &"HudPortraitGardien"
	_cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(_cadre)
	var fenetre: Control = Control.new()
	_cadre.add_child(fenetre)
	fenetre.add_child(_portrait)
	_portrait.set_anchors_preset(Control.PRESET_CENTER)
	var vie: VBoxContainer = VBoxContainer.new()
	vie.theme_type_variation = &"HudVie"
	vie.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vie.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(vie)
	var textes: HBoxContainer = HBoxContainer.new()
	textes.theme_type_variation = &"HudRangeeSerree"
	vie.add_child(textes)
	_ajouter(textes, _nom_gardien, &"HudTitreOr")
	var etiquette: PanelContainer = PanelContainer.new()
	etiquette.theme_type_variation = &"HudEtiquetteGardien"
	etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	textes.add_child(etiquette)
	var boss: Label = Label.new()
	boss.text = "BOSS"
	_ajouter(etiquette, boss, &"HudGardien")
	_ajouter(textes, _pv, &"HudPv")
	_pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vie.add_child(jauge)


func illustrer(catalogue: VisualCatalog, carte: String) -> void:
	_portrait.visual = catalogue.combattant("BOSS_WARLORD", "", carte)
	_aile = TextureCache.get_texture(catalogue.habillage.path_join("wing.png"))
	queue_redraw()


func adapter(mesures: MesuresSolo) -> void:
	var cote: float = mesures.zones.entete.size.y
	_cadre.custom_minimum_size = Vector2.ONE * (cote - 6)
	_portrait.size = Vector2.ONE * cote
	_portrait.position = -_portrait.size * Vector2(0.5, 0.55)
	jauge.custom_minimum_size.y = mesures.jauge


func _montrer(nombre: int, pv: int, maximum: int) -> void:
	_nom_gardien.text = _nom + (" ×%d" % nombre if nombre > 1 else "")
	_pv.text = "%d / %d" % [pv, maximum]


func _ajouter(parent: Control, label: Label, style: StringName) -> void:
	label.theme_type_variation = style
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(label)


func _draw() -> void:
	if _aile == null:
		return
	var haut: float = (size.y - AILE.y) * 0.5
	draw_texture_rect(_aile, Rect2(Vector2(size.x, haut), AILE), false)
	draw_set_transform(Vector2(0, haut), 0, Vector2(-1, 1))
	draw_texture_rect(_aile, Rect2(Vector2.ZERO, AILE), false)
