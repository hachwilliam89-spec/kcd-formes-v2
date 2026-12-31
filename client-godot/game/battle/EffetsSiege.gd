class_name EffetsSiege
extends RefCounted
## Transposition de SiegeFx.ts, boss.ts et strikes.ts. Toutes les durées
## utilisent l'horloge de BattleView, qui s'arrête pendant le tutoriel.

const TEINTES: Array[Color] = [Color("c2ec5a"), Color("ffac20"), Color("ff3839"), Color("68eaff")]
const OMBRES: Array[Color] = [Color("396328"), Color("c13415"), Color("861431"), Color("3945ae")]
const CLAIR: Color = Color("fffee2")

class Onde:
	var trace: TraceSiege
	var debut: float
	var impact: bool

	func _init(source: TraceSiege, temps: float, local: bool) -> void:
		trace = source
		debut = temps
		impact = local

var _ondes: Array[Onde] = []
var saison: int
var _vue: CanvasItem


func _init(vue: CanvasItem) -> void:
	_vue = vue


func recevoir(tick: TickDto, temps: float, reprise: bool) -> void:
	if reprise:
		_ondes.clear()
	for trace: TraceSiege in tick.ondes:
		_ondes.append(Onde.new(trace, temps, false))
	for trace: TraceSiege in tick.impacts:
		_ondes.append(Onde.new(trace, temps, true))


func dessiner_ondes(temps: float) -> void:
	for i: int in range(_ondes.size() - 1, -1, -1):
		var onde: Onde = _ondes[i]
		var t: float = (temps - onde.debut) / (0.39 if onde.impact else 0.82)
		if t >= 1:
			_ondes.remove_at(i)
		elif onde.impact:
			_impact(Grid.grid_to_local(onde.trace.cible), t)
		else:
			_anneau(onde.trace, t)


func _impact(centre: Vector2, t: float) -> void:
	for i: int in 8:
		var axe: Vector2 = Vector2.from_angle(i * TAU / 8)
		var pied: Vector2 = centre + axe * Vector2(1, 0.55) * (6 + t * 14)
		var pointe: Vector2 = pied + Vector2(axe.x * 4, -(8 + i % 3 * 6) * sin(t * PI))
		_vue.draw_line(pied, pointe, Color(OMBRES[saison], 1 - t), 4)
		_vue.draw_line(pied, pointe, Color(TEINTES[saison], 1 - t), 2)
		_pixel(pointe, Color(CLAIR, 1 - t), 2)


func _anneau(trace: TraceSiege, t: float) -> void:
	var soin: bool = trace.genre == "AURA"
	var centre: Vector2 = Grid.grid_to_local(trace.origine)
	var rayon: float = trace.rayon * Grid.CELL_SIZE
	var front: float = rayon * (1 - pow(1 - minf(1, t * 1.75), 3))
	var alpha: float = minf(1, 3 * (1 - t))
	var teinte: Color = Color(Color("58ffbc") if soin else TEINTES[saison], alpha)
	if not soin:
		_vue.draw_arc(centre, front, 0, TAU, 144, Color(OMBRES[saison], alpha * 0.68), 5)
		_vue.draw_arc(centre, front, 0, TAU, 144, teinte, 2)
	for i: int in 144:
		var angle: float = i * TAU / 144
		var axe: Vector2 = Vector2.from_angle(angle)
		var point: Vector2 = centre + axe * front
		if i % 3 != 0:
			_pixel(centre + axe * rayon, Color(teinte, alpha * 0.75), 2)
		if soin:
			point.y -= 18 * t * (1 + sin(angle * 6 + t * 9))
			_pixel(point, teinte, 3)
			if i % 9 == 0:
				_etoile(point, teinte, 4)
		elif i % 12 == 0:
			var sommet: Vector2 = point - Vector2(axe.y * 7, sin(t * PI) * (15 + 8 * cos(angle * 3)))
			_vue.draw_line(point, sommet, Color(OMBRES[saison], alpha), 6)
			_vue.draw_line(point, sommet, teinte, 3)
			_pixel(sommet, Color(CLAIR, alpha), 3)


func _pixel(point: Vector2, couleur: Color, taille: float) -> void:
	var cote: Vector2 = Vector2.ONE * maxf(1, taille)
	_vue.draw_rect(Rect2((point - cote * 0.5).round(), cote), couleur)


func _etoile(point: Vector2, couleur: Color, taille: float) -> void:
	for axe: Vector2 in [Vector2.RIGHT, Vector2.UP * 1.5]:
		_vue.draw_line(point - axe * taille, point + axe * taille, couleur, 2)
	_pixel(point, Color(CLAIR, couleur.a), 3)


func gardien(depart: Vector2, cible: Vector2, pose: float, direction: Vector2) -> void:
	var t: float = clampf((pose - 5) / 4, 0, 1)
	var alpha: float = clampf((12 - pose) / 3, 0, 1)
	if saison == 1:
		alpha = clampf(9 - pose, 0, 1)
	var couleur: Color = Color(TEINTES[saison], alpha)
	var ombre: Color = Color(OMBRES[saison], alpha)
	if saison == 3:
		for i: int in 6:
			var axe: Vector2 = Vector2.from_angle(i * PI / 3 + pose * 0.14)
			_vue.draw_line(cible, cible + axe * 10, couleur, 2)
	if pose < 5:
		if pose > 1 or saison == 3:
			_etoile(depart, couleur, pose + 1)
		return
	match saison:
		0:
			_racines(depart, cible, t, couleur, ombre)
		1:
			_souffle(depart, cible, t, pose, direction, alpha)
		2:
			var axe: Vector2 = depart.direction_to(cible)
			var centre: Vector2 = depart.lerp(cible, minf(1, 0.12 + t * 2))
			for i: int in range(-22, 23):
				var angle: float = i / 18.0
				var point: Vector2 = centre + (axe.rotated(angle) - axe) * 31
				var taille: float = 1 + 9 * cos(angle)
				_pixel(point, ombre, taille * 1.6)
				_pixel(point, couleur, taille)
				_pixel(point + axe * 3, Color(CLAIR, alpha), taille * 0.45)
		3:
			_lance(cible, t, couleur, ombre)
	if t >= 0.32:
		_etoile(cible, couleur, 10 * (1 - t) + 2)
		_eclats(cible, t, couleur)


func _eclats(cible: Vector2, t: float, couleur: Color) -> void:
	for i: int in 16:
		var point: Vector2 = cible + Vector2.from_angle(i * 2.4) * t * (18 + i % 4 * 6)
		_pixel(point + Vector2.UP * sin(t * PI) * 9, couleur if i % 2 else Color(CLAIR, couleur.a), 2 + i % 3)


func _racines(depart: Vector2, cible: Vector2, t: float, couleur: Color, ombre: Color) -> void:
	for i: int in range(1 + floori(40 * minf(1, t * 3 + 0.1))):
		var point: Vector2 = depart.lerp(cible + Vector2.DOWN * 12, i / 40.0)
		point.y += sin(i * 0.46) * 3
		_pixel(point, Color("402337", couleur.a), 8)
		_pixel(point + Vector2.UP * 2, ombre, 6)
		_pixel(point + Vector2.UP * 4, couleur, 2)
		if i % 6 == 2:
			_vue.draw_line(point, point + Vector2(6, -10), couleur, 2)
	for i: int in ceili(45 * t):
		var point: Vector2 = cible + Vector2(sin(i * 0.35) * 16, 12 - i)
		_pixel(point, ombre, 6)
		_pixel(point + Vector2.UP * 2, couleur, 3)
		if i % 4 == 0:
			_pixel(point + Vector2(4, -2), Color("ff96c2", couleur.a), 5)


func _souffle(depart: Vector2, cible: Vector2, t: float, pose: float, direction: Vector2, alpha: float) -> void:
	var axe: Vector2 = depart.direction_to(cible)
	var distance: float = depart.distance_to(cible)
	var couleurs: Array[Color] = [OMBRES[1], Color("f46015"), TEINTES[1], CLAIR]
	for couche: int in 4:
		for i: int in range(1 + floori(48 * minf(1, t * 3 + 0.12))):
			var k: float = i / 48.0
			var vague: float = sin(k * 14 - pose * 4)
			var point: Vector2 = depart.lerp(cible, k) + (direction - axe) * k * (1 - k) * minf(56, distance)
			point += axe.rotated(PI / 2) * k * (2.5 * vague + sin(25 * k - pose * 6))
			var rayon: float = (4 + k * minf(17, distance * 0.32)) * (1 - couche * 0.25)
			_pixel(point, Color(couleurs[couche], alpha * 0.94), rayon * (1 + 0.23 * vague))
			if couche == 1 and i % 4 == 0:
				var decalage: float = (1 if i % 8 else -1) * rayon * (0.8 + 0.35 * vague)
				_pixel(point + axe.orthogonal() * decalage, Color("ff9421", alpha * 0.9), 2 + 2 * k)


func _lance(cible: Vector2, t: float, couleur: Color, ombre: Color) -> void:
	var pointe: Vector2 = cible + Vector2.UP * 96 * maxf(0, 1 - t * 3)
	for i: int in 50:
		var rayon: float = minf(i * 0.36, (50 - i) * 0.51) + 1
		var point: Vector2 = pointe + Vector2.UP * i
		_pixel(point, ombre, 2 * rayon + 2)
		_pixel(point, couleur, 2 * rayon)
		_pixel(point + Vector2.LEFT * rayon * 0.5, Color(CLAIR, couleur.a), rayon * 0.7)
	if t >= 0.3:
		for i: int in range(-3, 4):
			var haut: Vector2 = cible + Vector2(i * 9, -(33 - 5 * absi(i)) * t)
			_vue.draw_line(cible + Vector2.DOWN * 7, haut, ombre, 7)
			_vue.draw_line(cible + Vector2.DOWN * 6, haut, couleur, 4)
			_vue.draw_line(cible + Vector2(-1, 4), haut + Vector2.LEFT, Color(CLAIR, couleur.a), 1)


func troupe(trace: TraceSiege, variante: int, depart: Vector2, cible: Vector2, pose: float, gauche: bool) -> void:
	var arme: int = variante % 4
	var sens: int = -1 if gauche else 1
	if trace.type == "CHARIOT":
		_givre(depart, cible + Vector2.UP * 10, pose, sens, arme)
		return
	if trace.type == "TROLL":
		_faille(depart, cible + Vector2.DOWN * 13, pose, arme)
		return
	if trace.type == "DARK_KNIGHT":
		_chevalier(depart, cible, (pose - 4) / 4, arme)
		return
	if pose < 4.5:
		return
	var orc: bool = trace.type == "ORC"
	var machine: bool = trace.type == "SAPEUR"
	var couleur: Color = [Color("ccff68"), Color("95ffe3"), Color("feff72"), Color("7aff92")][arme]
	var ombre: Color = Color("429270")
	if orc:
		couleur = [Color("ff6837"), Color("ffaf38"), Color("ff5532"), Color("ff4056")][arme]
		ombre = Color("b02a41")
	elif machine:
		couleur = [Color("ffaa29"), Color("ff6632"), Color("ffdb63"), Color("ff853c")][arme]
		ombre = Color("df4b22")
	var t: float = maxf(0, (pose - 6) / 6)
	if pose < 9:
		var bout: Vector2 = depart.lerp(cible, minf(1, (pose - 4.5) * 0.78))
		_vue.draw_line(depart, bout, ombre, 5)
		_vue.draw_line(depart, bout, couleur, 3)
		_vue.draw_line(depart, bout, CLAIR, 1)
	if machine:
		_pioche(cible, arme, sens, pose, t)
	elif orc and arme == 2:
		if pose >= 6:
			_vue.draw_arc(cible, 6 + t * 21, 0, TAU, 30, Color("ffcc53", 1 - t), 2)
	elif pose < 9:
		var phase: float = (pose - 4.5) / 4
		_arc(cible, phase, 25 if orc else 18, sens, -1 if arme == 1 else 1, couleur, ombre)
		if arme == 3:
			_arc(cible, phase, 21 if orc else 15, sens, -1, couleur, ombre)
		elif arme == 2:
			_arc(cible, phase, 12, sens, 1, couleur, ombre)
	if pose >= 5.6:
		_eclats(cible, t, Color(couleur, 1 - t * t))
		if t < 0.68:
			_etoile(cible, couleur, (14 if orc else 10) * (1 - t))


func _arc(cible: Vector2, phase: float, rayon: float, sens: int, cote: int, couleur: Color, ombre: Color) -> void:
	for i: int in 33:
		var k: float = i / 32.0
		var angle: float = -1.42 + 3.1 * phase - k * 1.96
		var point: Vector2 = cible + Vector2(sens * (cos(angle) - 0.7), cote * sin(angle)) * rayon
		var taille: float = maxf(1, (1 - k) * rayon * 0.32)
		_pixel(point, Color(ombre, 0.45), taille + 2)
		_pixel(point, couleur, taille)
		_pixel(point + Vector2(sens, 0), CLAIR, taille * 0.5)


func _pioche(cible: Vector2, arme: int, sens: int, pose: float, t: float) -> void:
	if pose < 5:
		return
	var or_vif: Color = Color("ffcc53", 1 - t)
	if arme == 0:
		for i: int in 3:
			var hauteur: float = sin(pose * 2 + i * 2.09)
			_vue.draw_line(cible + Vector2(-sens * 9, 5 * hauteur), cible + Vector2(sens * 5, -3 * hauteur), or_vif, 2)
	elif arme == 3:
		for signe: int in [-1, 1]:
			_vue.draw_line(cible + Vector2(-10, signe * 9), cible + Vector2(9, -signe * 9), Color(CLAIR, 1 - t), 2)
	else:
		for i: int in 32:
			var rayon: float = 7 + t * 16 if arme == 1 else 10 + 2 * (i % 2)
			var point: Vector2 = Vector2.from_angle(i * PI / 16 + pose * 0.5) * rayon
			if arme == 1:
				point.x *= 0.4
			_pixel(cible + point, or_vif if i % 2 else Color(CLAIR, 1 - t), 2)


func _chevalier(depart: Vector2, cible: Vector2, t: float, arme: int) -> void:
	if t < 0 or t >= 1:
		return
	var couleur: Color = Color("9feaff") if arme == 1 else Color("dc93ff")
	couleur.a = 1 - t
	_vue.draw_line(depart, cible, couleur, 4)
	_etoile(cible, couleur, 9 * (1 - t))
	if arme == 3:
		_vue.draw_line(depart, cible, Color(CLAIR, 1 - t), 2)
	elif arme == 2:
		_eclats(cible, t, couleur)
	else:
		for i: int in 20:
			var angle: float = (cible - depart).angle() + 2.7 + t * 2.7 - i * 0.1
			var point: Vector2 = cible + Vector2.from_angle(angle) * ((19 if arme == 1 else 14) - 6 * t)
			_pixel(point, Color("752734", (1 - i / 20.0) * 0.65), 5)
			_pixel(point, couleur, 3 if i < 10 else 2)


func _givre(depart: Vector2, cible: Vector2, pose: float, sens: int, arme: int) -> void:
	var couleur: Color = [Color("67efff"), Color("b7aeff"), Color("6abaff"), Color("71fff3")][arme]
	if pose >= 2 and pose < 5.5:
		_etoile(depart, couleur, 1.4 * pose)
	for i: int in 3:
		var k: float = (pose - 3 - i * 0.88) / 5
		if k < 0 or k >= 1:
			continue
		var hauteur: float = minf(32, 12 + depart.distance_to(cible) * 0.22) + (1 - i) * 11
		var courbe: Vector2 = Vector2(sens * (i - 1) * 12, -hauteur)
		var point: Vector2 = depart.lerp(cible, k) + courbe * 4 * k * (1 - k)
		var axe: Vector2 = (cible - depart + courbe * 4 * (1 - 2 * k)).normalized()
		for j: int in range(-9, 10):
			_pixel(point + axe * j, couleur, 1 + (9 - absi(j)) * 0.7)
		_vue.draw_line(point, point + axe * 8, CLAIR, 2)
	if pose >= 8:
		_eclats(cible, (pose - 8) / 4, couleur)


func _faille(depart: Vector2, cible: Vector2, pose: float, arme: int) -> void:
	var couleur: Color = [Color("ff651f"), Color("ff9831"), Color("ff4626"), Color("ff9d36")][arme]
	var etapes: int = clampi(roundi(depart.distance_to(cible) / 23), 2, 5)
	for i: int in range(etapes + 1):
		var k: float = float(i) / etapes
		var age: float = (pose - 6 - 3 * k) / (3.0 if i == etapes else 2.1)
		if age < 0 or age >= 1:
			continue
		var centre: Vector2 = depart.lerp(cible, k)
		var hauteur: float = (29 if i == etapes else 19) * sin(PI * (0.14 + 0.86 * age))
		for j: int in range(-1, 2):
			var pied: Vector2 = centre + Vector2(j * 8, 0)
			var pointe: Vector2 = pied + Vector2(j * 6, -hauteur * (1 if j == 0 else 0.6))
			_vue.draw_line(pied, pointe, Color("603042"), 8)
			_vue.draw_line(pied, pointe, couleur, 3)
			_pixel(pointe, Color("ffcc53"), 3)
		if i == etapes:
			_eclats(cible, age, couleur)
