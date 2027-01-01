class_name DragonSolaire
extends RefCounted
## Même repère 144 × 144 et mêmes découpes que dragon.ts. Le cou et le jet
## partagent la pose quantifiée pour que la flamme ne glisse pas sur le museau.

const RACINE: Vector2 = Vector2(77, 84)
const PAS: float = TAU / 48.0

# Godot 4.7 construit ces contours au chargement du script, une fois pour tous les dragons.
static var _corps: PackedVector2Array = PackedVector2Array([
	Vector2(0,0), Vector2(144,0), Vector2(144,76), Vector2(120,73), Vector2(107,73),
	Vector2(101,75), Vector2(92,75), Vector2(84,71), Vector2(85,87), Vector2(83,94),
	Vector2(87,101), Vector2(96,101), Vector2(100,106), Vector2(144,106), Vector2(144,144), Vector2(0,144)])
static var _tete: PackedVector2Array = PackedVector2Array([
	Vector2(-40,-24), Vector2(-31,-17), Vector2(-12,-17), Vector2(0,-14), Vector2(8,-7),
	Vector2(6,-4), Vector2(0,-4), Vector2(-3,0), Vector2(-1,4), Vector2(-1,10),
	Vector2(-9,5), Vector2(-25,3), Vector2(-19,-2), Vector2(-38,-10)])
const ECAILLES: Array[Color] = [Color("130f29"), Color("29244b"), Color("1c3761"), Color("215689"), Color("2485a5"), Color("6ed2c3")]
const COLLIER: Array[Color] = [Color("301324"), Color("742919"), Color("ba491a"), Color("f99b19"), Color("ffdc5d"), Color("fff8c4")]

## Le jet dure plus longtemps que les autres coups, pour qu’on le voie sortir, toucher et mourir.
const DEBUT_JET: float = 5.0
const FIN_JET: float = 9.0
const PROLONGATION: float = 0.4

var angle: float = INF
var gueule: Vector2
var direction: Vector2


## Pose de l’attaque après `temps` secondes : seules les poses du jet sont ralenties.
static func pose_du_souffle(temps: float, cadence: float) -> float:
	var debut: float = DEBUT_JET / cadence
	var duree: float = (FIN_JET - DEBUT_JET) / cadence + PROLONGATION
	if temps <= debut:
		return temps * cadence
	if temps <= debut + duree:
		return DEBUT_JET + (FIN_JET - DEBUT_JET) * (temps - debut) / duree
	return (temps - PROLONGATION) * cadence


func viser(ecart: Vector2, gauche: bool, pose: float, unite: float) -> void:
	var miroir: Vector2 = Vector2(-1 if gauche else 1, 1)
	var cible: Vector2 = ecart * miroir / unite + Vector2(72, 72) - RACINE
	var rotation: float = lerp_angle(-PI / 3, cible.angle(), clampf((pose - 3) / 2, 0, 1))
	rotation = lerp_angle(rotation, 0.24, clampf((pose - 8.8) / 2.1, 0, 1))
	if is_finite(angle):
		rotation = rotate_toward(angle, rotation, 4 * PAS)
	angle = snappedf(rotation, PAS)
	var longueur: float = 45
	if cible.length() < 40:
		longueur = 22
	elif cible.length() < 56:
		longueur = 33
	direction = Vector2.from_angle(angle) * miroir
	gueule = RACINE + Vector2.from_angle(angle) * longueur


func dessiner(vue: CanvasItem, visuel: EnemyVisual, centre: Vector2, gauche: bool, corps: int) -> Vector2:
	var unite: float = visuel.display_cells * Grid.CELL_SIZE / visuel.frame_size.x
	var facteur: Vector2 = Vector2(-unite if gauche else unite, unite)
	var origine: Vector2 = centre - Vector2(72, 72) * facteur
	var texture: Texture2D = visuel.texture()
	var source: Vector2 = visuel.frame_rect(visuel.attack_frames.x + 5).position
	vue.draw_set_transform(origine, 0, facteur)
	_decoupe(vue, texture, _corps, visuel.frame_rect(corps).position)
	var base: Vector2 = gueule - Vector2.from_angle(angle) * 15
	var courbure: float = 5 + maxf(0, -cos(angle)) * 10
	for i: int in 11:
		var t: float = i / 10.0
		var point: Vector2 = (RACINE.lerp(base, t) + Vector2.UP * sin(t * PI) * courbure).round()
		var palette: Array[Color] = COLLIER if i == 2 or i == 7 else ECAILLES
		var rayon: int = roundi(11 - 3 * t)
		for y: int in range(-rayon, rayon + 1):
			var largeur: int = roundi(sqrt(rayon * rayon - y * y))
			var bord: Vector2 = point + Vector2(-largeur, y)
			vue.draw_rect(Rect2(bord, Vector2(2 * largeur + 1, 1)), palette[0])
			if largeur > 1:
				var ton: int = clampi(roundi(3 - y * 1.9 / rayon + sin(y * 2.7 + i) * 0.65), 1, 5)
				vue.draw_rect(Rect2(bord + Vector2.RIGHT, Vector2(2 * largeur - 1, 1)), palette[ton])
	var bout: Vector2 = museau(visuel, centre, gauche)
	var rotation: Transform2D = Transform2D(angle, Vector2.ZERO)
	if cos(angle) < -0.001:
		rotation.y *= -1
	vue.draw_set_transform_matrix(Transform2D(0, facteur, 0, bout) * rotation * Transform2D(-0.16, Vector2.ZERO))
	_decoupe(vue, texture, _tete, source + Vector2(124, 94))
	vue.draw_set_transform_matrix(Transform2D.IDENTITY)
	return bout


## Bout du museau, d’où sort la flamme, pour une planche centrée en `centre`.
func museau(visuel: EnemyVisual, centre: Vector2, gauche: bool) -> Vector2:
	var unite: float = visuel.display_cells * Grid.CELL_SIZE / visuel.frame_size.x
	return centre + (gueule - Vector2(72, 72)) * Vector2(-unite if gauche else unite, unite)


func _decoupe(vue: CanvasItem, texture: Texture2D, points: PackedVector2Array, origine: Vector2) -> void:
	var uv: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		uv.append((point + origine) / texture.get_size())
	vue.draw_colored_polygon(points, Color.WHITE, uv, texture)
