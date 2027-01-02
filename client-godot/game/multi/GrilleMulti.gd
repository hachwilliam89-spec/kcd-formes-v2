class_name GrilleMulti
extends Control
## Affecte aux panneaux du multijoueur les emplacements de MesuresMulti et leur thème.

const HALO: Texture2D = preload("res://game/hud/solo/halo.tres")
const LARGEUR_MENU: float = 290.0
const LARGEUR_CHOIX: float = 980.0
const LARGEUR_SALLE: float = 860.0
## Sous cette largeur, le salon empile ce qu'il montre côte à côte.
const SALON_COTE_A_COTE: float = 640.0
const ENTETE_SALON: float = 60.0

var combat: bool = false
var duel: bool = false
var panneau_ouvert: bool = false
var mesures: MesuresMulti
var _zones: Dictionary = {}


func _ready() -> void:
	duel = has_node("SendBox")
	%Plus.pressed.connect(ouvrir.bind(true))
	%Fermer.pressed.connect(ouvrir.bind(false))
	%Retour.pressed.connect(%Menu.hide)
	%Menu.hide()
	%EndPanel.hide()
	%Voile.gui_input.connect(_hors_panneau)
	%Entete.menu_demande.connect(func() -> void: %Menu.visible = not %Menu.visible)
	get_viewport().size_changed.connect(disposer)
	for fenetre: Control in [%AccueilSalon, %Salon, %Menu, %Gauche, %CentrageBonus]:
		ThemeAccueil.adoucir_textes(fenetre, true)
	if duel:
		%Gauche.move_child(%Adversaire, 2)
		move_child(%SendBox, %Voile.get_index())
	%Box.minimum_size_changed.connect(_placer_salon)
	%Voile.z_index = 3
	%Gauche.z_index = 4
	%Menu.z_index = 5
	%EndPanel.z_index = 6
	# Avant la première disposition, un libellé sans largeur peut compter une
	# ligne par lettre. Reprendre le rectangle CSS quand sa mesure se stabilise.
	for element: Control in [%Defenses, %Gauche, %Pied, %Entete, %AccueilSalon]:
		element.minimum_size_changed.connect(_rendre_taille.bind(element))


func _hors_panneau(evenement: InputEvent) -> void:
	if evenement is InputEventMouseButton and evenement.pressed:
		ouvrir(false)


func ouvrir(valeur: bool) -> void:
	panneau_ouvert = valeur
	%Voile.visible = combat and valeur and _zones.has("plus")
	%Gauche.visible = combat and (valeur or _zones.has("gauche"))


func afficher_avis(texte: String) -> void:
	if not combat:
		%ErreurSalon.text = texte
		return
	%Info.text = texte


func afficher_partie(active: bool) -> void:
	%Info.text = ""
	combat = active
	%Aide.hide()
	panneau_ouvert = false
	%Menu.hide()
	disposer()


func _rendre_taille(element: Control) -> void:
	if element.has_meta("dimensions"):
		element.size = element.get_meta("dimensions")


func _placer(element: Control, zone: Rect2) -> void:
	element.set_meta("dimensions", zone.size)
	element.position = zone.position
	element.size = zone.size


func disposer() -> void:
	adapter_format(PixelsCss.fenetre(get_window()))


func adapter_format(fenetre: Vector2) -> void:
	if fenetre.x <= 0 or fenetre.y <= 0:
		return
	# Les seuils CSS utilisent les pixels logiques de la fenêtre. Le projet travaille en unités 640 × 360.
	var facteur: float = maxf(1, maxf(420 / fenetre.x, 340 / fenetre.y))
	size = (fenetre * facteur).round()
	scale = get_viewport_rect().size / size
	if mesures == null or mesures.taille != size:
		mesures = MesuresMulti.calculer_multi(size, duel)
		_zones = mesures.zones
		theme = ThemeMulti.construire_multi(mesures, HabillageBataille.DOSSIER)
		queue_redraw()
	for element: Control in [%Entete, %MapArea, %Defenses, %Pied]:
		element.visible = combat
	for element: Control in [%Plus, %Gauche, %Voile]:
		element.hide()
	if duel:
		%SendBox.visible = combat
	%Decor.visible = not combat
	if combat:
		_disposer_combat()
	else:
		_disposer_salon()


## Halo bleu nuit des grands écrans, comme en solo.
func _draw() -> void:
	if mesures != null and mesures.grand and combat:
		draw_texture_rect(HALO, Rect2(Vector2.ZERO, size), false)


func _disposer_salon() -> void:
	for element: Control in [%Salon, %AccueilSalon]:
		element.visible = not %EndPanel.visible
	_placer(%AccueilSalon, Rect2(6, 6, size.x - 12, _entete_salon() - 8))
	var largeur: float = _largeur_salon()
	%Logo.custom_minimum_size.x = minf(220 * mesures.unite, size.x * 0.32)
	%Marque.visible = size.x >= 900
	%Cartes.columns = 4 if largeur >= SALON_COTE_A_COTE else 2
	for carte: Control in %Cartes.get_children():
		carte.custom_minimum_size.y = clampf(size.y * 0.24, 96, 330)
		carte.size_flags_horizontal = SIZE_EXPAND_FILL
	for flux: BoxContainer in [%Entree, %Salle]:
		flux.vertical = largeur < SALON_COTE_A_COTE
	%Invitation.vue.custom_minimum_size.y = clampf(size.y * 0.2, 72, 260)
	_placer_salon()


func _entete_salon() -> float:
	return ENTETE_SALON * mesures.unite


func _largeur_salon() -> float:
	return minf((LARGEUR_SALLE if %Invitation.visible else LARGEUR_CHOIX) * mesures.unite, size.x - 16)


## Le panneau prend la hauteur de son contenu, centré sous l'en-tête, et défile s'il déborde.
func _placer_salon() -> void:
	if combat or mesures == null:
		return
	var bordures: Vector2 = %Salon.get_theme_stylebox(&"panel").get_minimum_size()
	var libre: float = size.y - _entete_salon() - 10
	var hauteur: float = minf(%Box.get_combined_minimum_size().y + bordures.y + 2, libre)
	var largeur: float = _largeur_salon()
	_placer(%Salon, Rect2((size.x - largeur) / 2, _entete_salon() + (libre - hauteur) * 0.5, largeur, hauteur).abs())


func _disposer_combat() -> void:
	%Salon.hide()
	%AccueilSalon.hide()
	%Entete.adapter(mesures)
	_placer(%Entete, _zones.entete)
	_placer(%MapArea, _zones.plateau)
	%Pied.adapter(mesures)
	_placer(%Pied, _zones.pied)
	%Defenses.adapter(mesures)
	_placer(%Defenses, _zones.defenses)
	if duel:
		%TitreEnvois.visible = mesures.large and size.x >= 1250
		%SendBar.disposer(mesures)
		_placer(%SendBox, _zones.envois)
		%Adversaire.adapter(mesures)
	%Fermer.visible = not mesures.large
	%Domaine.visible = not duel and (mesures.large or mesures.portrait)
	%Domaine.adapter(mesures)
	_ranger_bonus(mesures.large)
	%Pied.ajuster()
	_placer_menu()
	if mesures.large:
		_placer(%Gauche, _zones.gauche)
	else:
		%Plus.show()
		_placer(%Plus, _zones.plus)
		_placer(%Voile, Rect2(Vector2.ZERO, size))
		_placer(%Gauche, _centre(Vector2(380, size.y * 0.92)))
	ouvrir(panneau_ouvert)


## Sous le bouton du menu, aligné sur le bord intérieur du bandeau ; au centre sinon.
func _placer_menu() -> void:
	var hauteur: float = %Menu.get_combined_minimum_size().y
	if not mesures.large:
		_placer(%Menu, _centre(Vector2(LARGEUR_MENU, hauteur)))
		return
	var entete: Rect2 = _zones.entete
	var droite: float = entete.end.x - 10 - mesures.taille.x / 100
	_placer(%Menu, Rect2(droite - LARGEUR_MENU, entete.get_center().y + mesures.touche * 0.5, LARGEUR_MENU, hauteur))


## Sur grand écran, le choix de bonus tient dans le pied : en haut du plateau, il couvrait
## des cases de pose tant que le joueur n'avait pas choisi.
func _ranger_bonus(large: bool) -> void:
	var place: Control = %Place if large else %CentrageBonus
	if %BonusBox.get_parent() != place:
		%BonusBox.reparent(place, false)
	%BonusBox.adapter(large)


func _centre(dimensions: Vector2) -> Rect2:
	var limite: Vector2 = dimensions.min(size * 0.94)
	return Rect2((size - limite) / 2, limite)
