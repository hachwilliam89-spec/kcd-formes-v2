class_name EffetsTir
extends RefCounted
## Même tracé que BattleFx.ts. Les coordonnées sont en pixels du plateau de référence.

const OR: Color = Color("ffc054")
const BLANC: Color = Color("fff8d4")
const PIGMENTS: Dictionary = {
	"ARCHER": OR, "BALLISTA": Color("62f5be"), "CATAPULT": Color("ff7644"),
	"castle": Color("ff6834"), "heavy": Color("62f5be"), "firearrow": OR,
	"fireball": Color("ab91ff"), "frost": Color("8feaff"), "explosion": Color("ff9642")
}
const EXPLOSIONS: Array[String] = ["explosion", "destroy", "bigboom"]


static func duree_vol(type: String) -> float:
	match type:
		"CATAPULT": return 0.21
		"BALLISTA": return 0.11
		_: return 0.09


static func duree_impact(type: String) -> float:
	return 0.44 if type in EXPLOSIONS else 0.235


static func _point(vue: CanvasItem, position: Vector2, couleur: Color, taille: float, alpha: float = 1.0) -> void:
	vue.draw_rect(Rect2((position - Vector2.ONE * taille * 0.5).round(), Vector2.ONE * taille), Color(couleur, alpha))


static func _eclat(vue: CanvasItem, position: Vector2, couleur: Color, rayon: float) -> void:
	var axe: Vector2 = Vector2.RIGHT * rayon
	vue.draw_line(position - axe, position + axe, couleur)
	axe = Vector2.DOWN * rayon * 1.5
	vue.draw_line(position - axe, position + axe, couleur)
	_point(vue, position, BLANC, 2)


static func projectile(vue: CanvasItem, tir: Dictionary, t: float) -> void:
	var depart: Vector2 = tir.from
	var arrivee: Vector2 = tir.to
	var type: String = tir.type
	var niveau: int = tir.niveau
	var teinte: Color = PIGMENTS.get(type, OR)
	var pierre: bool = type == "CATAPULT"
	var hauteur: float = minf(58, minf(depart.distance_to(arrivee) * 0.5, depart.y * 0.85)) if pierre else 0.0
	var position: Vector2 = depart.lerp(arrivee, t)
	var direction: Vector2 = (arrivee - depart - Vector2.DOWN * 4 * hauteur * (1 - 2 * t)).normalized()
	var normale: Vector2 = direction.orthogonal()
	for i: int in range(1, 6 + niveau):
		var phase: float = maxf(0, t - i * 0.046)
		var point: Vector2 = depart.lerp(arrivee, phase) + normale * sin(i * 8 + t * 4) * i * 0.48
		point.y -= 4 * hauteur * phase * (1 - phase)
		_point(vue, point, Color("c49972") if pierre and niveau < 3 else teinte, 3 if i < 4 else 2, 1 - i * 0.1)
	if pierre:
		vue.draw_rect(Rect2(position - Vector2(6, 2), Vector2(13, 5)), Color("281e355c"))
		position.y -= 4 * hauteur * t * (1 - t)
		vue.draw_circle(position, 6, Color("231e32"))
		vue.draw_circle(position, 5, Color("ff6131") if niveau == 3 else Color("786877"))
		_point(vue, position - Vector2(2, 2), OR if niveau == 3 else Color("c2b39e"), 4)
		_point(vue, position + Vector2.from_angle(t * 10) * 3, BLANC, 2)
		return
	var lance: bool = type == "BALLISTA"
	var queue: Vector2 = position - direction * (17 if lance else 10)
	vue.draw_line(queue, position, Color("221c34"), 5 if lance else 3)
	vue.draw_line(queue, position, teinte, 3 if lance else 1)
	for cote: int in [-1, 1]:
		vue.draw_line(position - direction * 5 + normale * cote * 3, position, teinte, 2)
		vue.draw_line(queue + direction * 4, queue + normale * cote * 3, teinte, 2)
	_point(vue, position, BLANC, 2)
	if niveau == 3:
		_eclat(vue, position, teinte, 4)


static func impact(vue: CanvasItem, effet: Dictionary, t: float) -> void:
	var type: String = effet.type
	var centre: Vector2 = effet.at
	var rayon: float = effet["size"] * 0.5
	var couleur: Color = PIGMENTS.get(type, Color("ff5734"))
	var explosion: bool = type in EXPLOSIONS
	var alpha: float = 1 - t
	var distance: float = rayon * (1 - alpha * alpha)
	if t < 0.32:
		_eclat(vue, centre, couleur, minf(14, roundf(rayon * 0.55 * alpha)))
	if explosion:
		_detonation(vue, centre, type, rayon, distance, t)
	var nombre: int = 13 if explosion else 7
	for i: int in nombre:
		var angle: float = i * TAU / nombre
		if not explosion and type not in ["fireball", "frost"]:
			angle = effet.angle + sin(i * 7) * 1.4
		var direction: Vector2 = Vector2.from_angle(angle)
		var point: Vector2 = centre + direction * distance * (0.5 + (i % 4) * 0.16)
		if explosion:
			point.y += 13 * t * t
		if type in ["frost", "heavy"]:
			vue.draw_line(point, point - direction * rayon * 0.35, Color(couleur, alpha), 2)
		_point(vue, point, BLANC if i % 3 == 0 else couleur, 3 if explosion else 2, alpha)
		if type == "fireball" and i % 3 == 0:
			_eclat(vue, point, couleur, 3 * alpha)


static func _detonation(vue: CanvasItem, centre: Vector2, type: String, rayon: float, distance: float, t: float) -> void:
	var debris: bool = type != "explosion"
	var alpha: float = 1 - t
	if not debris:
		for i: int in 56:
			var bord: Vector2 = centre + Vector2.from_angle(i * TAU / 56) * minf(rayon, 1.6 * distance)
			_point(vue, bord + Vector2.DOWN, Color("762e37"), 3, alpha * 0.68)
			_point(vue, bord, BLANC if i % 4 == 0 else OR, 2, alpha)
	var hauteur: float = 23 if debris else 12
	if type == "bigboom":
		hauteur = 39
	var nombre: int = 12 if type == "bigboom" else 8
	for i: int in nombre:
		var ecart: Vector2 = Vector2.from_angle(i * TAU / nombre + 0.35) * distance
		var point: Vector2 = centre + ecart * Vector2(0.61, 0.45)
		point.y -= hauteur * t * (1 + i % 3 * 0.38)
		var taille: float = minf(14, rayon * 0.21) * (1 + i % 3 * 0.17) * sin(PI * (0.18 + t * 0.82))
		vue.draw_circle(point, taille, Color(Color("381e36"), alpha * 0.7))
		vue.draw_circle(point - Vector2(1, 2), taille * 0.82, Color(Color("846873") if debris else Color("b74427"), alpha * 0.87))
		if t < 0.54:
			vue.draw_circle(point + Vector2.ONE, taille * 0.68, Color(Color("dfad7d") if debris else Color("ff841f"), 1 - t * 1.7))
			_point(vue, point, Color("ffef99"), 3, 1 - t * 1.7)
		var fragment: Vector2 = centre + ecart * Vector2(0.9, 0.83) - Vector2.DOWN * sin(t * PI) * (13 + i % 4 * 4)
		_point(vue, fragment, Color("372337") if debris else Color("972737"), 5 if debris else 3, alpha)
		_point(vue, fragment + Vector2.UP, Color("ce9b79") if debris else Color("ffef8e"), 2, alpha)
