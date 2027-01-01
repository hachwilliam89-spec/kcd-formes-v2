class_name GrilleMulti
extends Control
## Affecte aux panneaux du multijoueur les emplacements de ZonesBataille.

var combat: bool = false
var duel: bool = false
var panneau_ouvert: bool = false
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
	for fenetre: Control in [%AccueilSalon, %Salon, %Menu]:
		ThemeAccueil.adoucir_textes(fenetre, true)
	if duel:
		%Gauche.move_child($Gauche/Adversaire, 2)
		move_child($SendBox, %Voile.get_index())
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
	for element: Control in [%Salon, %AccueilSalon]:
		element.visible = not combat and not %EndPanel.visible
	for element: Control in [%Entete, %MapArea, %Defenses, %Pied]:
		element.visible = combat
	%Plus.hide()
	%Gauche.hide()
	%Voile.hide()
	if duel:
		$SendBox.visible = combat
	_placer(%Menu, _centre(Vector2(290, %Menu.get_combined_minimum_size().y)))
	if not combat:
		_placer(%AccueilSalon, Rect2(5, 5, size.x - 10, 52))
		var avec_code: bool = %Invitation.visible
		var largeur: float = minf(580 if avec_code else 960, size.x * 0.94)
		var hauteur: float = minf(515, size.y - 74)
		var haut: float = 66 + (size.y - 74 - hauteur) / 2 if avec_code else 66
		%Cartes.columns = 4 if largeur >= 700 else 2
		_placer(%Salon, Rect2((size.x - largeur) / 2, haut, largeur, hauteur))
		return
	_zones = ZonesBataille.zones(size, duel)
	var large: bool = _zones.has("gauche")
	var portrait: bool = _zones.defenses.position.y > _zones.plateau.position.y
	var vertical: bool = _zones.entete.end.x <= _zones.plateau.position.x
	%Entete.adapter(size, vertical, large)
	_placer(%Entete, _zones.entete)
	_placer(%MapArea, _zones.plateau)
	_placer(%Pied, _zones.pied)
	%Stats.theme_type_variation = &"DetailsBataille" if large else &"SmallLabel"
	%TitreTours.visible = large and size.y > 700
	%Role.visible = large
	%Conseil.visible = large and _zones.defenses.size.y > 455
	%Chiffres.visible = large and _zones.defenses.size.y > 540
	%TowerBar.adapter_multi(large, portrait)
	_placer(%Defenses, _zones.defenses)
	if duel:
		$SendBox/DefilementEnvois/SendBar.disposer(not large and not portrait)
		_placer($SendBox, _zones.envois)
	%Fermer.visible = not large
	%Domaine.visible = not duel and (large or portrait)
	%Description.visible = size.y > 630
	_ranger_bonus(large)
	if large:
		_placer(%Gauche, _zones.gauche)
	else:
		%Plus.show()
		_placer(%Plus, _zones.plus)
		_placer(%Voile, Rect2(Vector2.ZERO, size))
		_placer(%Gauche, _centre(Vector2(360, size.y * 0.9)))
	ouvrir(panneau_ouvert)


## Sur grand écran, le choix de bonus tient dans le pied : en haut du plateau, il couvrait
## des cases de pose tant que le joueur n'avait pas choisi.
func _ranger_bonus(large: bool) -> void:
	var place: Control = %Equipe if large else %CentrageBonus
	if %BonusBox.get_parent() != place:
		%BonusBox.reparent(place, false)
	%BonusBox.adapter(large)


func _centre(dimensions: Vector2) -> Rect2:
	var limite: Vector2 = dimensions.min(size * 0.94)
	return Rect2((size - limite) / 2, limite)
