class_name VegetationHd
extends Node3D
## Herbes, fleurs et buissons semés hors des emplacements de tour. Ils bougent au vent.

const PIXELS_PAR_CASE: float = 22.0
const DENSITE: float = 0.5
## Au pied des parois, l'herbe reste rare et basse pour ne pas gêner la lecture de la voie.
const DENSITE_ROUTE: float = 0.16
const ECHELLE_ROUTE: float = 0.62
const DEGAGEMENT: float = 0.75
const VENT: float = 0.16

## Lieux des dessins voyants, où volent les papillons.
var fleurs: Array[Vector3] = []


func semer(relief: ReliefHd, disposition: MapLayoutDto, motifs: Array, reglage: Dictionary) -> void:
	var dessins: Array = reglage["dessins"]
	var places: Array[Array] = []
	for dessin: Array[String] in dessins:
		places.append([] as Array[Transform3D])
	var hasard: RandomNumberGenerator = RandomNumberGenerator.new()
	hasard.seed = 5
	for z: int in range(-3, disposition.height + 2):
		for x: int in range(-3, disposition.width + 3):
			var case: Vector2i = Vector2i(x, z)
			var densite: float = _densite(case, disposition)
			for essai: int in 2:
				var point: Vector2 = Vector2(case) + Vector2(hasard.randf_range(0.15, 0.85), hasard.randf_range(0.2, 0.9))
				var tirage: float = hasard.randf()
				var choix: int = _choisir(hasard.randf(), dessins.size())
				if tirage > densite or _encombre(point, motifs) or _dans_l_eau(relief, point, disposition):
					continue
				var echelle: float = hasard.randf_range(0.8, 1.15)
				if disposition.is_corridor(case):
					point.y = z + 0.14
					echelle = ECHELLE_ROUTE
					choix = 0
				var pied := Vector3(point.x, relief.terrain.hauteur_en(point), point.y)
				if choix == 1:
					fleurs.append(pied)
				places[choix].append(_place(pied, echelle, hasard.randf() < 0.5))
	for i: int in dessins.size():
		_planter(dessins[i], reglage["palette"], places[i])


## Surtout de l'herbe, puis les dessins plus voyants.
func _choisir(tirage: float, nombre: int) -> int:
	return 0 if tirage < 0.56 else 1 + int((tirage - 0.56) / 0.44 * (nombre - 1))


func _densite(case: Vector2i, disposition: MapLayoutDto) -> float:
	if disposition.is_corridor(case):
		var au_pied: bool = not disposition.is_corridor(case + Vector2i.UP) and disposition.contains(case + Vector2i.UP)
		return DENSITE_ROUTE if au_pied and not disposition.is_water(case + Vector2i.UP) else 0.0
	if disposition.is_buildable(case) or disposition.is_water(case):
		return 0.0
	return DENSITE


## Le bassin de la chute et le lit de la rivière restent libres.
func _dans_l_eau(relief: ReliefHd, point: Vector2, disposition: MapLayoutDto) -> bool:
	if disposition.contains(Vector2i(point.floor())):
		return false
	var chute: Vector2 = relief.terrain.chute
	return relief.terrain.hauteur_en(point) <= TerrainHd.LIT or (chute.is_finite() and point.distance_to(chute) < TerrainHd.LARGEUR_BASSIN + 0.35)


func _encombre(point: Vector2, motifs: Array) -> bool:
	for motif: Dictionary in motifs:
		if point.distance_to(Vector2(float(motif["x"]), float(motif["y"]))) < DEGAGEMENT:
			return true
	return false


func _place(pied: Vector3, echelle: float, miroir: bool) -> Transform3D:
	var base: Basis = Basis.from_scale(Vector3(-echelle if miroir else echelle, echelle * CadreHd.REDRESSEMENT, 1))
	return Transform3D(base, pied)


func _planter(dessin: Array[String], palette: Dictionary, places: Array[Transform3D]) -> void:
	if places.is_empty():
		return
	var image: Texture2D = MotifsVie.peindre(dessin, palette)
	var panneau: QuadMesh = QuadMesh.new()
	panneau.size = Vector2(image.get_size()) / PIXELS_PAR_CASE
	panneau.center_offset = Vector3(0, panneau.size.y * 0.5, 0)
	panneau.material = PlancheHd.matiere(image, 0.0, VENT)
	var lot: MultiMesh = MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = panneau
	lot.instance_count = places.size()
	for i: int in places.size():
		lot.set_instance_transform(i, places[i])
	var groupe: MultiMeshInstance3D = MultiMeshInstance3D.new()
	groupe.multimesh = lot
	groupe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(groupe)
