class_name CinematiqueAccueil
extends RefCounted
## Commandes de dessin et poses générées depuis awakening.ts et skyDragon.ts.
## Les salves et le dragon gardent leurs propres périodes et le repère du panorama.

## Devant le château volant.
const RECUL_DRAGON: float = 30.0

var _cadence: int
var _palette: Array[Color] = []
var _halo: GradientTexture2D
var _salves: Array
var _poses: Array
var _planche: Texture2D
var _dimensions_dragon: Vector2i
var _colonnes: int


static func charger(dossier: String) -> CinematiqueAccueil:
	var chemin: String = dossier.path_join("cinematique.json")
	if not FileAccess.file_exists(chemin):
		return null
	var manifeste: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(chemin)))
	var salves: Array = DtoParse.array(manifeste.get("salves"))
	var cadence: int = int(manifeste.get("cadence", 0))
	if cadence <= 0 or salves.is_empty():
		return null

	var cinema: CinematiqueAccueil = CinematiqueAccueil.new()
	cinema._cadence = cadence
	cinema._salves = salves
	for couleur: Variant in DtoParse.array(manifeste.get("palette")):
		cinema._palette.append(Color(str(couleur)))
	cinema._halo = _fabriquer_halo(DtoParse.array(manifeste.get("halo")))
	var dragon: Dictionary = DtoParse.dict(manifeste.get("dragon"))
	cinema._poses = DtoParse.array(dragon.get("positions"))
	cinema._dimensions_dragon = Vector2i(int(dragon.get("largeur", 0)), int(dragon.get("hauteur", 0)))
	cinema._colonnes = int(dragon.get("colonnes", 0))
	cinema._planche = TextureCache.get_texture(dossier.path_join("cinematique-dragon.png"))
	return cinema


func dessiner_salves(toile: CanvasItem, temps: float) -> void:
	var image: int = floori(temps * _cadence)
	for commande: Array in _salves[image % _salves.size()]:
		var zone: Rect2 = Rect2(commande[0], commande[1], commande[2], commande[3])
		var teinte: int = int(commande[4])
		var alpha: float = float(commande[5]) / 255.0
		if teinte == -1:
			if _halo != null:
				toile.draw_texture_rect(_halo, zone, false, Color(1, 1, 1, alpha))
		else:
			toile.draw_rect(zone, Color(_palette[teinte], alpha))


## Place le dragon à l’instant demandé. Renvoie faux quand il est hors du royaume.
func poser_dragon(dragon: Sprite3D, temps: float) -> bool:
	if _planche == null or _poses.is_empty() or _colonnes <= 0:
		return false
	var pose: Array = DtoParse.array(_poses[floori(temps * _cadence) % _poses.size()])
	if pose.is_empty():
		return false
	var index: int = int(pose[0])
	var case: Vector2 = Vector2(index % _colonnes, floori(float(index) / _colonnes))
	var dimensions: Vector2 = Vector2(_dimensions_dragon)
	var echelle: float = float(pose[6]) / dimensions.x
	dragon.texture = _planche
	dragon.region_rect = Rect2(case * dimensions, dimensions)
	# Le dessin compte vers le bas et l’espace vers le haut.
	dragon.offset = Vector2(float(pose[4]), -float(pose[5]) - float(pose[7])) / echelle
	dragon.pixel_size = echelle * RECUL_DRAGON / ReliefAccueil.FOCALE
	dragon.position = ReliefAccueil.poser(Vector2(pose[1], pose[2]), RECUL_DRAGON)
	dragon.rotation.z = -float(pose[3])
	return true


static func _fabriquer_halo(arrets: Array) -> GradientTexture2D:
	if arrets.size() < 2:
		return null
	var positions: PackedFloat32Array = PackedFloat32Array()
	var couleurs: PackedColorArray = PackedColorArray()
	for arret: Array in arrets:
		positions.append(float(arret[0]))
		couleurs.append(Color(str(arret[1])))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.offsets = positions
	texture.gradient.colors = couleurs
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 96
	texture.height = 96
	return texture
