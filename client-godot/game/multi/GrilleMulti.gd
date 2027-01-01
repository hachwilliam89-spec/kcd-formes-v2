class_name GrilleMulti
extends Control
## Ordre des requêtes média de frontend-web/app/battle.css. Le format très
## large est le dernier et remplace les règles du paysage compact.

var combat: bool = false
var duel: bool = false
var panneau_ouvert: bool = false
var _zones: Dictionary = {}
@onready var _duree_avis: Timer = Timer.new()


static func zones(taille: Vector2, versus: bool) -> Dictionary:
	var l: float = taille.x
	var h: float = taille.y
	if l >= 540 and h <= 460 and l >= 2 * h:
		return _panoramique(l, h, versus)
	if l <= 1000 or h <= 570 or l <= h:
		if l >= 1.2 * h:
			return _paysage(l, h, versus)
		return _portrait(l, h, versus)
	var marge: float = roundf(clampf(0.0075 * h, 4, 10))
	var cote: float = roundf(clampf(0.152 * l, 196, 264))
	var haut: float = roundf(clampf(0.082 * h, 60, 88))
	var bord: float = marge
	if l >= 1800 and h >= 900:
		cote = roundf(clampf(0.22 * h, 270, 440))
		haut = roundf(clampf(0.08 * h, 86, 148))
		bord = maxf(marge, roundf((l - 1.1 * h) / 2 - cote))
	var bas: float = 42 if versus else haut
	var envois: float = 78 + marge if versus else 0
	var milieu: float = h - haut - bas - envois - 4 * marge
	var y: float = haut + 2 * marge
	var resultat: Dictionary = {
		"entete": Rect2(bord, marge, l - 2 * bord, haut),
		"gauche": Rect2(bord, y, cote, milieu),
		"plateau": Rect2(cote + bord + marge, y, l - 2 * (cote + bord + marge), milieu),
		"defenses": Rect2(l - cote - bord, y, cote, milieu),
		"pied": Rect2(bord, h - marge - bas - envois, l - 2 * bord, bas),
	}
	if versus:
		resultat.envois = Rect2(bord, h - envois, l - 2 * bord, 78)
	return resultat


static func _portrait(l: float, h: float, versus: bool) -> Dictionary:
	var envois: float = 68 if versus else 0
	var bas: float = h - 194 - envois
	var resultat: Dictionary = {
		"entete": Rect2(4, 4, l - 8, 56),
		"plateau": Rect2(4, 64, l - 8, bas - 68),
		"pied": Rect2(4, bas, l - 8, 42),
		"defenses": Rect2(4, bas + 46, l - 8, 100),
		"plus": Rect2(4, h - 44, l - 8, 40),
	}
	if versus:
		resultat.envois = Rect2(4, h - 112, l - 8, 64)
	return resultat


static func _paysage(l: float, h: float, versus: bool) -> Dictionary:
	var droite: float = roundf(clampf(l * 0.23, 148, 216))
	var gauche: float = roundf(clampf(l * 0.2, 116, 184)) + 4 if versus else 0
	var resultat: Dictionary = {
		"entete": Rect2(4, 4, l - 8, 50),
		"plateau": Rect2(gauche + 4, 58, l - gauche - droite - 12, h - 106),
		"defenses": Rect2(l - droite - 4, 58, droite, h - 106),
		"pied": Rect2(4, h - 44, l - droite - 12, 40),
		"plus": Rect2(l - droite - 4, h - 44, droite, 40),
	}
	if versus:
		resultat.envois = Rect2(4, 58, gauche - 4, h - 106)
	return resultat


static func _panoramique(l: float, h: float, versus: bool) -> Dictionary:
	var cote: float = roundf(clampf((l - 1.25 * h) / 2, 148, 242))
	var droite: float = l - cote - 4
	var resultat: Dictionary = {
		"entete": Rect2(4, 4, cote, 138 if versus else h - 112),
		"plateau": Rect2(cote + 8, 4, l - 2 * cote - 16, h - 8),
		"defenses": Rect2(droite, 4, cote, h - 68 if versus else h - 8),
		"pied": Rect2(droite if versus else 4, h - 60 if versus else h - 104, cote, 56),
		"plus": Rect2(4, h - 44, cote, 40),
	}
	if versus:
		resultat.envois = Rect2(4, 146, cote, h - 194)
	return resultat


func _ready() -> void:
	duel = has_node("SendBox")
	%BonusBox.visibility_changed.connect(_placer_avis)
	add_child(_duree_avis)
	_duree_avis.one_shot = true
	_duree_avis.timeout.connect(func() -> void: %Info.text = "")
	%Plus.pressed.connect(ouvrir.bind(true))
	%Fermer.pressed.connect(ouvrir.bind(false))
	%Retour.pressed.connect(%Menu.hide)
	%Menu.hide()
	%EndPanel.hide()
	%Voile.gui_input.connect(_hors_panneau)
	%Entete.menu_demande.connect(func() -> void: %Menu.visible = not %Menu.visible)
	get_viewport().size_changed.connect(disposer)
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
	_duree_avis.start(3.0)


func afficher_partie(active: bool) -> void:
	_duree_avis.stop()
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
	adapter_format(Vector2(get_window().size))


func adapter_format(fenetre: Vector2) -> void:
	if fenetre.x <= 0 or fenetre.y <= 0:
		return
	# Les seuils CSS utilisent la fenêtre réelle. Le projet travaille en unités 640 × 360.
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
	_placer(%Menu, _centre(Vector2(290, 155)))
	if not combat:
		_placer(%AccueilSalon, Rect2(5, 5, size.x - 10, 52))
		var avec_code: bool = %Invitation.visible
		var largeur: float = minf(580 if avec_code else 960, size.x * 0.94)
		var hauteur: float = minf(515, size.y - 74)
		var haut: float = 66 + (size.y - 74 - hauteur) / 2 if avec_code else 66
		%Cartes.columns = 4 if largeur >= 700 else 2
		_placer(%Salon, Rect2((size.x - largeur) / 2, haut, largeur, hauteur))
		return
	_zones = zones(size, duel)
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
	if large:
		_placer(%Gauche, _zones.gauche)
	else:
		%Plus.show()
		_placer(%Plus, _zones.plus)
		_placer(%Voile, Rect2(Vector2.ZERO, size))
		_placer(%Gauche, _centre(Vector2(360, size.y * 0.9)))
	ouvrir(panneau_ouvert)
	_placer_avis()


func _placer_avis() -> void:
	# Garder le refus lisible sans recouvrir les choix encore proposés.
	var en_bas: bool = %BonusBox.visible
	%Info.grow_vertical = Control.GROW_DIRECTION_BEGIN if en_bas else Control.GROW_DIRECTION_END
	%Info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if en_bas else Control.PRESET_TOP_WIDE)


func _centre(dimensions: Vector2) -> Rect2:
	var limite: Vector2 = dimensions.min(size * 0.94)
	return Rect2((size - limite) / 2, limite)
