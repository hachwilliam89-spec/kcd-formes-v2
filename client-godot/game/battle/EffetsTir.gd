class_name EffetsTir
extends RefCounted
## Même tracé que BattleFx.ts. Les coordonnées sont en pixels du plateau de référence.

const DUREE_PROMOTION: float = 0.85
const MAGIE: Array[Color] = [Color("8feaff"), Color("52afff"), Color("e7a6ff")]
const OR: Color = Color("ffc054")
const BLANC: Color = Color("fff8d4")
const PIGMENTS: Dictionary = {
	"ARCHER": OR, "BALLISTA": Color("62f5be"), "CATAPULT": Color("ff7644"),
	"castle": Color("ff6834"), "heavy": Color("62f5be"), "firearrow": OR,
	"frost": Color("8feaff"), "explosion": Color("ff9642")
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
	var hauteur: float = 0.0
	if pierre and not MouvementReduit.actif:
		hauteur = minf(58, minf(depart.distance_to(arrivee) * 0.5, depart.y * 0.85))
	var position: Vector2 = depart.lerp(arrivee, t)
	var direction: Vector2 = (arrivee - depart - Vector2.DOWN * 4 * hauteur * (1 - 2 * t)).normalized()
	var normale: Vector2 = direction.orthogonal()
	var trainee: int = 0 if MouvementReduit.actif else 5 + niveau
	for i: int in range(1, trainee + 1):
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


## Le sceau du web apparaît dès le niveau 2. Le dernier palier est aussi
## reconnaissable au nombre de points et à l’épaisseur du faisceau.
static func rayon_magique(vue: CanvasItem, origine: Vector2, cible: Vector2, niveau: int, t: float) -> void:
	var couleur: Color = teinte_magique(niveau)
	var alpha: float = 1.0 - t * t
	vue.draw_line(origine, cible, Color(Color("271c47"), 0.72 * alpha), niveau + 5)
	vue.draw_line(origine, cible, Color(couleur, alpha), niveau + 2)
	vue.draw_line(origine, cible, Color(BLANC, alpha), 1)
	if MouvementReduit.actif:
		return
	var normale: Vector2 = origine.direction_to(cible).orthogonal()
	for i: int in 13:
		var progression: float = (i + t) / 13.0
		var point: Vector2 = origine.lerp(cible, progression)
		var ecart: float = sin(progression * 14 - t * 6) * (2 + niveau)
		_point(vue, point + normale * ecart, couleur, 2, alpha)
		if i % 4 == 0:
			_point(vue, point, BLANC, 2, alpha)
	if niveau > 1:
		var nombre: int = 6 + 2 * niveau
		for i: int in nombre:
			var axe: Vector2 = Vector2.from_angle(i * TAU / nombre + t * 0.6)
			var rayon: float = 4 + niveau * 2 + (i % 2) * 2
			_point(vue, origine + axe * rayon, BLANC if i % 2 else couleur, 2, alpha)
	_eclat(vue, cible, couleur, 3 + niveau)


static func teinte_magique(niveau: int) -> Color:
	return MAGIE[clampi(niveau - 1, 0, MAGIE.size() - 1)]


static func impact(vue: CanvasItem, effet: Dictionary, t: float) -> void:
	var type: String = effet.type
	var centre: Vector2 = effet.at
	var rayon: float = effet["size"] * 0.5
	var couleur: Color = PIGMENTS.get(type, Color("ff5734"))
	if type == "fireball":
		couleur = teinte_magique(effet.niveau)
	var explosion: bool = type in EXPLOSIONS
	var alpha: float = 1 - t
	var distance: float = rayon * (1 - alpha * alpha)
	if t < 0.32:
		_eclat(vue, centre, couleur, minf(14, roundf(rayon * 0.55 * alpha)))
	if MouvementReduit.actif:
		return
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


## L’échafaudage de BattleFx.promotion monte depuis le socle avant de se dissoudre.
static func promotion(vue: CanvasItem, pied: Vector2, type: String, niveau: int, t: float) -> void:
	var couleur: Color = teinte_magique(niveau) if type == "MAGE" else PIGMENTS.get(type, OR)
	var hauteur: float = minf(1, t * 2.4) * 54
	var alpha: float = 1 - t
	for cote: int in [-1, 1]:
		var base: Vector2 = pied + Vector2.RIGHT * cote * 16
		vue.draw_line(base, base + Vector2.UP * hauteur, Color(Color("d18d4f"), alpha), 2)
		for h: int in range(0, ceili(hauteur), 11):
			var point: Vector2 = base + Vector2.UP * h
			vue.draw_line(point, point + Vector2(-cote * 7, -8), Color(Color("ffdb91"), alpha), 2)
			_point(vue, point, BLANC, 2, alpha)
	var sommet: Vector2 = pied + Vector2.UP * hauteur
	vue.draw_line(sommet + Vector2.LEFT * 16, sommet + Vector2.RIGHT * 16, Color(couleur, alpha * 0.6), 4)
	vue.draw_line(sommet + Vector2.LEFT * 15, sommet + Vector2.RIGHT * 15, Color(BLANC, alpha))
	for i: int in 14:
		var cote: int = 1 if i % 2 else -1
		var poussiere := Vector2(cote * (4 + i + 12 * t), -3 - sin(t * PI) * (5 + i % 5 * 3))
		_point(vue, pied + poussiere, Color("eab779"), ceilf(5 * alpha), alpha)
		var phase: float = fmod(t + i * 0.13, 1)
		_point(vue, pied + Vector2(sin(i * 2 + phase * 5) * 17, -54 * phase), couleur, 2, sin(phase * PI) * alpha)
	if t > 0.28:
		for i: int in niveau:
			var etoile := Vector2((i - (niveau - 1) * 0.5) * 10, -49 - 9 * t)
			_eclat(vue, pied + etoile, couleur, sin((t - 0.28) * 4.36) * 4)
