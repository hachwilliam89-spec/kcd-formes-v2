class_name AnimationHeros
extends RefCounted
## Chronologie visuelle du héros. Les ordres et les impacts viennent du serveur.

var droite: bool = false
var sequence: StringName = &"repos"
var _debut: float = 0.0
var _poses: SpriteFrames


func suivre(etat: TickHerosDto, precedent: TickHerosDto, poses: SpriteFrames, temps: float) -> void:
	_poses = poses
	if poses == null:
		return
	if precedent == null:
		droite = false
		_jouer(&"repos", temps)
	var mouvement: Vector2 = etat.position - precedent.position if precedent != null else Vector2.ZERO
	if not is_zero_approx(mouvement.x):
		droite = mouvement.x > 0
	if etat.pv == 0:
		if sequence != &"mort":
			_jouer(&"mort", temps)
	elif etat.debut_attaque:
		_jouer(&"attaque", temps)
	elif etat.blessure:
		_jouer(&"blessure", temps)
	elif not mouvement.is_zero_approx():
		if sequence != &"deplacement":
			_jouer(&"deplacement", temps)
	elif sequence == &"deplacement" or _indice(temps) == -1:
		_jouer(&"repos", temps)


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
