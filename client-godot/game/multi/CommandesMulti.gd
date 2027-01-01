extends CommandesBataille
## Commandes de la coop et du versus : salon, panneau latéral, envois et bilan.

@onready var _grille: GrilleMulti = get_parent()


func _ready() -> void:
	super()
	%EndPanel.visibility_changed.connect(_fin)
	_plateau.visibility_changed.connect(_changer_ecran)
	%Voile.visibility_changed.connect(_liberer)


func _changer_ecran() -> void:
	_relacher()
	_audio.close()
	_liberer()


func _fin() -> void:
	if %EndPanel.visible:
		_aide.hide()
		_changer_ecran()


func _fenetre() -> Control:
	if _audio.is_open():
		return _audio
	if %EndPanel.visible:
		return %EndPanel
	var panneau: Control = super()
	if panneau == null and %Voile.visible:
		return %Gauche
	return panneau


func _en_partie() -> bool:
	return _grille.combat


func _fermer_fenetre() -> bool:
	if _fenetre() == %Gauche:
		_grille.ouvrir(false)
		return true
	return super()


func _retour() -> void:
	if _fenetre() == null and not _grille.combat:
		%Back.pressed.emit()
		return
	super()


## X parcourt les envois sans rien envoyer.
func _lancer(manette: bool) -> void:
	if manette and _grille.duel:
		_parcourir(false, %SendBar)


func _clic_hors_fenetre(position: Vector2) -> bool:
	if _fenetre() == %EndPanel:
		return not %EndPanel.get_global_rect().has_point(position)
	return super(position)


func _est_un_choix(bouton: Button) -> bool:
	return super(bouton) or %Cartes.is_ancestor_of(bouton)
