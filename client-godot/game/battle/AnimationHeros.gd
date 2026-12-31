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


func suivre(etat: TickHerosDto, precedent: TickHerosDto, poses: SpriteFrames, temps: float,
		eclipse: bool = false) -> void:
	_poses = poses
	if poses == null:
		return
	if precedent == null:
		droite = false
		_debut_esquive = -INF
		_jouer(&"repos", temps)
	if etat.riposte_esquivee:
		_debut_esquive = temps
	var mouvement: Vector2 = etat.position - precedent.position if precedent != null else Vector2.ZERO
	if not is_zero_approx(mouvement.x):
		droite = mouvement.x > 0
	if etat.pv == 0:
		if sequence != &"mort":
			_jouer(&"mort", temps)
	elif etat.debut_attaque or eclipse:
		_jouer(&"attaque", temps)
	elif etat.blessure:
		_jouer(&"blessure", temps)
	elif sequence == &"attaque" and _indice(temps) >= 0:
		# La position continue d’évoluer pendant le geste, même après le croisement.
		return
	elif not mouvement.is_zero_approx():
		if sequence != &"deplacement":
			_jouer(&"deplacement", temps)
	elif sequence == &"deplacement" or _indice(temps) == -1:
		_jouer(&"repos", temps)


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
