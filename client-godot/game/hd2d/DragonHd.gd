class_name DragonHd
extends SubViewport
## Dragon solaire au cou dressé, assemblé par DragonSolaire à la taille d’origine des pixels,
## puis affiché debout dans le décor comme les autres planches.

## Marge autour de la planche : la tête peut en sortir.
const MARGE: int = 28

var planche: PlancheHd

var _toile: Node2D = Node2D.new()
var _visuel: EnemyVisual
var _tete: DragonSolaire
var _a_gauche: bool
var _corps: int


func installer(visuel: EnemyVisual, pied: float) -> void:
	_visuel = visuel
	var cote: int = visuel.frame_size.x + 2 * MARGE
	size = Vector2i.ONE * cote
	transparent_bg = true
	disable_3d = true
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	# DragonSolaire dessine en pixels du plateau : l’agrandissement rend un pixel par pixel.
	_toile.scale = Vector2.ONE / GesteEnnemi.echelle(visuel)
	_toile.position = Vector2.ONE * cote * 0.5
	_toile.draw.connect(_dessiner)
	add_child(_toile)
	planche = PlancheHd.creer(get_texture(), Vector2.ONE * cote, visuel.display_cells * cote / visuel.frame_size.x,
		(pied * visuel.frame_size.y + MARGE) / cote)
	planche.cerner()
	planche.visible = false


func montrer(tete: DragonSolaire, a_gauche: bool, corps: int) -> void:
	_tete = tete
	_a_gauche = a_gauche
	_corps = corps
	planche.visible = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_toile.queue_redraw()


func cacher() -> void:
	planche.visible = false


func _dessiner() -> void:
	if _tete != null:
		_tete.dessiner(_toile, _visuel, Vector2.ZERO, _a_gauche, _corps)
