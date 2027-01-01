class_name GrilleSolo
extends Container
## Place les panneaux du HUD solo. Il ne connaît ni la partie ni le rendu du
## plateau : `%MapArea` annonce la surface libre, et l'écran y met la vue de son choix.

const HALO: Texture2D = preload("res://game/hud/solo/halo.tres")
const LARGEUR_MENU: float = 290.0

var mesures: MesuresSolo

@onready var _panneaux: Dictionary[String, Control] = {
	"entete": %Hud, "gauche": %Gauche, "plateau": %MapArea, "defenses": %Droite, "pied": %Pied,
}


func _ready() -> void:
	var catalogue: VisualCatalog = %BattleView.catalog
	HabillageBataille.charger(catalogue.habillage)
	%MapArea.gemme = TextureCache.get_texture(catalogue.habillage.path_join("gem.png"))
	var mode: String = "Campagne" if Router.est_campagne_solkar() else "Survie solo"
	%Hud.construire(catalogue, Router.current_map_id, mode, Session.username)
	get_viewport().size_changed.connect(disposer)
	disposer()


## Les seuils CSS portent sur des pixels logiques : un écran Retina en compte deux fois moins.
func disposer() -> void:
	var fenetre: Window = get_window()
	var densite: float = maxf(1, DisplayServer.screen_get_scale(fenetre.current_screen))
	adapter_format(Vector2(fenetre.size) / densite)


func adapter_format(fenetre: Vector2) -> void:
	if fenetre.x <= 0 or fenetre.y <= 0:
		return
	var surface: Vector2 = MesuresSolo.surface(fenetre)
	size = surface
	scale = get_viewport_rect().size / surface
	# Ces deux fenêtres reprennent les tailles CSS du web, comme le HUD.
	for fenetre_solo: Control in [%BilanSolo, %TutorielSolo]:
		fenetre_solo.set_anchors_preset(PRESET_TOP_LEFT)
		fenetre_solo.size = surface
		fenetre_solo.scale = scale
	if mesures != null and mesures.taille == surface:
		return
	mesures = MesuresSolo.calculer(surface)
	theme = ThemeSolo.construire(mesures, HabillageBataille.DOSSIER)
	%Hud.adapter(mesures)
	%Duche.adapter(mesures)
	%Livre.adapter(mesures)
	%Droite.adapter(mesures)
	%Atelier.adapter(mesures)
	%Pied.adapter(mesures)
	queue_sort()
	queue_redraw()


## Halo bleu nuit des grands écrans (`radial-gradient`).
func _draw() -> void:
	if mesures != null and mesures.grand:
		draw_texture_rect(HALO, Rect2(Vector2.ZERO, size), false)


func _notification(evenement: int) -> void:
	if evenement != NOTIFICATION_SORT_CHILDREN or mesures == null:
		return
	for nom: String in _panneaux:
		fit_child_in_rect(_panneaux[nom], mesures.zones[nom])
	fit_child_in_rect(%Atelier, mesures.zones.defenses)
	# Sous le bouton du menu, aligné sur le bord intérieur du bandeau.
	var entete: Rect2 = mesures.zones.entete
	var droite: float = entete.end.x - 10 - mesures.taille.x / 100
	var haut: float = entete.get_center().y + mesures.touche * 0.5
	fit_child_in_rect(%Menu, Rect2(droite - LARGEUR_MENU, haut, LARGEUR_MENU, 0))
	fit_child_in_rect(%Aide, Rect2(Vector2.ZERO, size))
