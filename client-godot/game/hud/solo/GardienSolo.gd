class_name GardienSolo
extends BarreGardien
## Jauge du gardien en solo (BossBar) : portrait, ailes, nom et PV sur une ligne.

const AILE: Vector2 = Vector2(92, 66)

var _portrait: Hud.EnemyIcon = Hud.EnemyIcon.new()
var _cadre: PanelContainer = PanelContainer.new()
var _nom_gardien: Label = Label.new()
var _pv: Label = Label.new()
var _aile: Texture2D
var _vie: BoxContainer = BoxContainer.new()
var _textes: HBoxContainer = HBoxContainer.new()
## Nom, jauge et PV côte à côte, pour un pied trop bas pour deux étages.
var en_ligne: bool = false:
	set(valeur):
		en_ligne = valeur
		_vie.vertical = not en_ligne
		_textes.size_flags_horizontal = Control.SIZE_FILL if en_ligne else Control.SIZE_EXPAND_FILL
		_pv.reparent(_vie if en_ligne else _textes, false)
		_pv.size_flags_horizontal = Control.SIZE_FILL if en_ligne else Control.SIZE_EXPAND_FILL
var _etiquette: PanelContainer = PanelContainer.new()
## Pied trop étroit pour tout dire : le nom se coupe, l'étiquette et les PV s'effacent.
var etroit: bool = false:
	set(valeur):
		etroit = valeur
		_etiquette.visible = not etroit
		_pv.visible = not etroit
		_nom_gardien.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if etroit else TextServer.OVERRUN_NO_TRIMMING
		_nom_gardien.size_flags_horizontal = Control.SIZE_EXPAND_FILL if etroit else Control.SIZE_FILL
## Les ailes dépassent de la barre : elles demandent une marge de chaque côté.
var ailes: bool = true:
	set(valeur):
		ailes = valeur
		queue_redraw()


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
	_vie.vertical = true
	_vie.theme_type_variation = &"HudVie"
	_vie.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vie.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(_vie)
	_textes.theme_type_variation = &"HudRangeeSerree"
	_vie.add_child(_textes)
	_ajouter(_textes, _nom_gardien, &"HudTitreOr")
	_etiquette.theme_type_variation = &"HudEtiquetteGardien"
	_etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_textes.add_child(_etiquette)
	var boss: Label = Label.new()
	boss.text = "BOSS"
	_ajouter(_etiquette, boss, &"HudGardien")
	_ajouter(_textes, _pv, &"HudPv")
	_pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	jauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vie.add_child(jauge)


func illustrer(catalogue: VisualCatalog, carte: String) -> void:
	_portrait.visual = catalogue.combattant("BOSS_WARLORD", "", carte)
	_aile = TextureCache.get_texture(catalogue.habillage.path_join("wing.png"))
	queue_redraw()


func adapter(mesures: MesuresSolo) -> void:
	cadrer_portrait(mesures.zones.pied.size.y)
	jauge.custom_minimum_size.y = mesures.jauge


func cadrer_portrait(cote: float) -> void:
	_cadre.custom_minimum_size = Vector2.ONE * (cote - 6)
	# Des marges autour du centre : la fenêtre peut ne pas avoir encore sa taille.
	_portrait.offset_left = -cote * 0.5
	_portrait.offset_right = cote * 0.5
	_portrait.offset_top = -cote * 0.55
	_portrait.offset_bottom = cote * 0.45


func _montrer(nombre: int, pv: int, maximum: int) -> void:
	_nom_gardien.text = _nom + (" ×%d" % nombre if nombre > 1 else "")
	_pv.text = "%d / %d" % [pv, maximum]


func _ajouter(parent: Control, label: Label, style: StringName) -> void:
	label.theme_type_variation = style
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(label)


func _draw() -> void:
	if _aile == null or not ailes:
		return
	var haut: float = (size.y - AILE.y) * 0.5
	draw_texture_rect(_aile, Rect2(Vector2(size.x, haut), AILE), false)
	draw_set_transform(Vector2(0, haut), 0, Vector2(-1, 1))
	draw_texture_rect(_aile, Rect2(Vector2.ZERO, AILE), false)
