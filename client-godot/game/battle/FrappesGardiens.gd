class_name FrappesGardiens
extends PinceauSiege
## Coups des quatre gardiens, transposition de bossStrike (boss.ts).

const TEINTES: Array[Color] = [Color("c2ec5a"), Color("ffac20"), Color("ff3839"), Color("68eaff")]
const OMBRES: Array[Color] = [Color("396328"), Color("c13415"), Color("861431"), Color("3945ae")]
enum { TITAN, DRAGON, SEIGNEUR, VEILLEUSE }

var _teinte: Color
var _ombre: Color
var _opacite: float


## `direction` est celle de la gueule du dragon, sans effet pour les autres.
func frapper(gardien: int, pose: float, depart: Vector2, cible: Vector2, direction: Vector2) -> void:
	_teinte = TEINTES[gardien]
	_ombre = OMBRES[gardien]
	_opacite = clampf(9 - pose, 0, 1) if gardien == DRAGON else clampf((12 - pose) / 3, 0, 1)
	var t: float = clampf((pose - 5) / 4, 0, 1)
	if gardien == VEILLEUSE:
		_marque(cible + Vector2.UP * 13, pose)
	if pose < 5:
		if gardien == VEILLEUSE:
			_etoile(depart, pose + 2)
		elif pose > 1:
			_etoile(depart, pose + 1)
		return
	match gardien:
		TITAN:
			_racines(depart, cible, t)
		DRAGON:
			_souffle(depart, cible, t, pose, direction)
		SEIGNEUR:
			_croissant(depart, cible, t)
		VEILLEUSE:
			_lance(cible, t)
	if t >= 0.32:
		_impact(cible, t)


func _point(centre: Vector2, couleur: Color, taille: float, opacite: float = 1) -> void:
	carre(centre, taille, Color(couleur, opacite * _opacite))


func _trait(depart: Vector2, arrivee: Vector2, couleur: Color, taille: float) -> void:
	var pas: int = maxi(1, ceili(depart.distance_to(arrivee) / 2))
	for i: int in pas + 1:
		_point(depart.lerp(arrivee, float(i) / pas), couleur, taille)


func _etoile(centre: Vector2, rayon: float) -> void:
	_trait(centre - Vector2(rayon, 0), centre + Vector2(rayon, 0), _teinte, 2)
	_trait(centre - Vector2(0, rayon * 1.5), centre + Vector2(0, rayon * 1.5), _teinte, 2)
	_point(centre, CLAIR, 3)


func _impact(cible: Vector2, t: float) -> void:
	_etoile(cible, 10 * (1 - t) + 2)
	for i: int in 16:
		var centre: Vector2 = cible + Vector2.from_angle(i * 2.4) * t * (18 + i % 4 * 6)
		_point(centre + Vector2.UP * sin(t * PI) * 9, _teinte if i % 2 else CLAIR, 2 + i % 3)


## Flocon de visée au-dessus de la tour.
func _marque(centre: Vector2, pose: float) -> void:
	for i: int in 6:
		_trait(centre, centre + Vector2.from_angle(i * PI / 3 + pose * 0.14) * 10, _teinte, 2)


## Le web peint l’ombre, la teinte et le reflet segment par segment : l’ombre du suivant
## recouvre alors presque tout. Ici chaque couleur est posée d’un bout à l’autre, sur la même forme.
func _lance(cible: Vector2, t: float) -> void:
	var pointe: Vector2 = cible + Vector2(0, 5 - 96 * maxf(0, 1 - t * 3))
	for couche: int in 3:
		for i: int in range(0, 50, 2):
			var rayon: float = minf(i * 0.36, (50 - i) * 0.51) + 1
			var centre: Vector2 = pointe + Vector2.UP * i
			match couche:
				0:
					_point(centre, _ombre, rayon * 2 + 2)
				1:
					_point(centre + Vector2.LEFT, _teinte, rayon * 1.65)
				_:
					_point(centre + Vector2.LEFT * rayon * 0.5, CLAIR, rayon * 0.7)
	if t < 0.3:
		return
	for i: int in range(-3, 4):
		var sommet: Vector2 = cible + Vector2(i * 9, -(33 - 5 * absi(i)) * t)
		_trait(cible + Vector2(0, 7), sommet, _ombre, 7)
		_trait(cible + Vector2(0, 6), sommet, _teinte, 4)
		_trait(cible + Vector2(-1, 4), sommet + Vector2.LEFT, CLAIR, 1)


func _racines(depart: Vector2, cible: Vector2, t: float) -> void:
	for i: int in 1 + floori(40 * minf(1, t * 3 + 0.1)):
		var centre: Vector2 = depart.lerp(cible + Vector2(0, 12), i / 40.0) + Vector2(0, sin(i * 0.46) * 3)
		_point(centre, Color("402337"), 8)
		_point(centre + Vector2.UP * 2, _ombre, 6)
		_point(centre + Vector2.UP * 4, _teinte, 2)
		if i % 6 == 2:
			_trait(centre, centre + Vector2(6, -10), _teinte, 2)
	for i: int in ceili(45 * t):
		var centre: Vector2 = cible + Vector2(sin(i * 0.35) * 16, 12 - i)
		_point(centre, _ombre, 6)
		_point(centre + Vector2.UP * 2, _teinte, 3)
		if i % 4 == 0:
			_point(centre + Vector2(4, -2), Color("ff96c2"), 5)


func _souffle(depart: Vector2, cible: Vector2, t: float, pose: float, direction: Vector2) -> void:
	var axe: Vector2 = depart.direction_to(cible)
	var normale: Vector2 = Vector2(-axe.y, axe.x)
	var distance: float = maxf(1, depart.distance_to(cible))
	var couleurs: Array[Color] = [_ombre, Color("f46015"), _teinte, CLAIR]
	for couche: int in 4:
		for i: int in 1 + floori(48 * minf(1, t * 3 + 0.12)):
			var k: float = i / 48.0
			var vague: float = sin(k * 14 - pose * 4)
			var centre: Vector2 = depart.lerp(cible, k) + (direction - axe) * k * (1 - k) * minf(56, distance)
			centre += normale * k * (2.5 * vague + sin(25 * k - pose * 6))
			var rayon: float = (4 + k * minf(17, distance * 0.32)) * (1 - couche * 0.25)
			_point(centre, couleurs[couche], maxf(1, rayon * (1 + 0.23 * vague)), 0.94)
			if couche == 1 and i % 4 == 0:
				var ecart: float = (1 if i % 8 else -1) * rayon * (0.8 + 0.35 * vague)
				_point(centre + normale * ecart, Color("ff9421"), 2 + 2 * k, 0.9)


## Ajout propre à Godot : le feu lèche le pied de la tour tant que le jet la touche.
func brasier(cible: Vector2, pose: float) -> void:
	if pose < 6.2 or pose >= 9:
		return
	_opacite = minf(1, (9 - pose) * 1.5)
	for i: int in 14:
		var montee: float = fposmod(pose * 0.9 + i * 0.37, 1)
		var centre: Vector2 = cible + Vector2((i - 6.5) * 2.6 + sin(pose * 5 + i) * 2, 16 - montee * (14 + i % 4 * 5))
		_point(centre, TEINTES[DRAGON] if i % 3 else Color("f46015"), 7 * (1 - montee) + 1, 0.85)
		if i % 2 == 0:
			_point(centre, CLAIR, 3 * (1 - montee), 0.8)


func _croissant(depart: Vector2, cible: Vector2, t: float) -> void:
	var axe: Vector2 = depart.direction_to(cible)
	var centre: Vector2 = depart.lerp(cible, minf(1, 0.12 + t * 2))
	# Une couleur après l’autre, pour la même raison que la lance.
	for couche: int in 3:
		for i: int in range(-22, 23):
			var angle: float = i / 18.0
			var point: Vector2 = centre + (axe.rotated(angle) - axe) * 31
			var taille: float = 1 + 9 * cos(angle)
			match couche:
				0:
					_point(point, _ombre, taille * 1.6)
				1:
					_point(point, _teinte, taille)
				_:
					_point(point + axe * 3, CLAIR, taille * 0.45)
