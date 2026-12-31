class_name AnimationHeros
extends RefCounted
## Chronologie visuelle du héros. Les ordres et les impacts viennent du serveur.

const DUREE_ESQUIVE: float = 0.30
const AMPLITUDE_ESQUIVE: float = 11.0

var droite: bool = false
var sequence: StringName = &"repos"
var _debut: float = 0.0
var _poses: SpriteFrames
var _debut_esquive: float = -INF
var _contact: float = -INF
var _preparation: float = 0.0
var _elan: Vector2 = Vector2.ZERO


func suivre(etat: TickHerosDto, precedent: TickHerosDto, poses: SpriteFrames, temps: float,
		eclipse: bool = false) -> void:
	_poses = poses
	if poses == null:
		return
	if precedent == null:
		droite = false
		_debut_esquive = -INF
		_elan = Vector2.ZERO
		_contact = -INF
		_preparation = 0.0
		_jouer(&"repos", temps)
	if etat.riposte_esquivee:
		_debut_esquive = temps
	var mouvement: Vector2 = etat.position - precedent.position if precedent != null else Vector2.ZERO
	if sequence not in [&"attaque", &"magie"] and not is_zero_approx(mouvement.x):
		droite = mouvement.x > 0
	if etat.pv == 0:
		if sequence != &"mort":
			_jouer(&"mort", temps)
	elif eclipse:
		_elan = Vector2.ZERO
		_preparation = 0.0
		_jouer(&"magie", temps)
	elif etat.debut_attaque:
		_elan = Vector2.ZERO
		_preparation = etat.preparation
		_jouer(&"magie" if etat.id == "idriss" else &"attaque", temps)
	elif not etat.cible.is_empty():
		# La quatrième pose est le contact. La seconde lame repart au contact
		# sans répéter la préparation, même si la riposte a lieu au même instant.
		_preparation = 0.0
		_contact = temps
		_jouer(&"magie" if etat.id == "idriss" else &"attaque", temps)
	elif etat.blessure:
		_jouer(&"blessure", temps)
	elif sequence in [&"attaque", &"magie"] and _indice(temps) >= 0:
		# La position continue d’évoluer pendant le geste, même après le croisement.
		return
	elif not mouvement.is_zero_approx():
		if sequence != &"deplacement":
			_jouer(&"deplacement", temps)
	elif sequence == &"deplacement" or _indice(temps) == -1:
		_jouer(&"repos", temps)


func orienter(delta_cible: Vector2, id: String) -> void:
	if absf(delta_cible.x) > 2.0:
		droite = delta_cible.x > 0
	_elan = delta_cible.limit_length(19.0 if id == "nayla" else 10.0)
	if id == "idriss":
		_elan = Vector2.UP * 5.0


func mouvement_attaque(temps: float) -> Vector2:
	if sequence not in [&"attaque", &"magie"]:
		return Vector2.ZERO
	if _preparation > 0:
		var t := clampf((temps - _debut) / _preparation, 0.0, 1.0)
		return _elan * (t * t * t - 0.32 * sin(t * PI))
	var age := temps - _contact
	# Maintien de la pose d’impact, puis retour des appuis.
	return _elan * (1.0 - smoothstep(0.065, 0.28, age))


## Le pas de côté se superpose à la frappe et laisse les coordonnées du replay intactes.
func decalage_esquive(temps: float) -> Vector2:
	var progression: float = (temps - _debut_esquive) / DUREE_ESQUIVE
	if progression >= 1.0:
		return Vector2.ZERO
	return Vector2.DOWN * sin(PI * progression) * AMPLITUDE_ESQUIVE


func _jouer(nom: StringName, temps: float) -> void:
	sequence = nom
	_debut = temps


func texture(temps: float) -> Texture2D:
	if _poses == null:
		return null
	var indice: int = _indice(temps)
	if indice == -1:
		indice = _poses.get_frame_count(sequence) - 1
	return _poses.get_frame_texture(sequence, indice)


## Les poses ont des durées différentes dans les planches validées.
func _indice(temps: float) -> int:
	if sequence in [&"attaque", &"magie"]:
		if _preparation > 0 and temps - _debut < _preparation:
			return mini(2, floori(3.0 * (temps - _debut) / _preparation))
		if _contact == _debut:
			var age := temps - _contact
			if age < 0.105:
				return 3
			if age < 0.21:
				return 4
			return 5 if age < 0.32 else -1
	var duree: float = 0.0
	var nombre: int = _poses.get_frame_count(sequence)
	for i: int in nombre:
		duree += _poses.get_frame_duration(sequence, i)
	var ecoule: float = (temps - _debut) * _poses.get_animation_speed(sequence)
	if _poses.get_animation_loop(sequence):
		ecoule = fposmod(ecoule, duree)
	for i: int in nombre:
		ecoule -= _poses.get_frame_duration(sequence, i)
		if ecoule < 0:
			return i
	return -1
