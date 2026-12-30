class_name CinematiqueAccueil
extends RefCounted
## Commandes de dessin et poses générées depuis awakening.ts et skyDragon.ts.
## Les salves et le dragon gardent leurs propres périodes et le repère du panorama.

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


func dessiner(toile: CanvasItem, temps: float) -> void:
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
	_dessiner_dragon(toile, image)


func _dessiner_dragon(toile: CanvasItem, image: int) -> void:
	if _planche == null or _poses.is_empty() or _colonnes <= 0:
		return
	var pose: Array = DtoParse.array(_poses[image % _poses.size()])
	if pose.is_empty():
		return
	var index: int = int(pose[0])
	var origine: Vector2 = Vector2(index % _colonnes, floori(float(index) / _colonnes))
	var cadre: Rect2 = Rect2(origine * Vector2(_dimensions_dragon), Vector2(_dimensions_dragon))
	toile.draw_set_transform(Vector2(pose[1], pose[2]), float(pose[3]))
	toile.draw_texture_rect_region(_planche, Rect2(pose[4], pose[5], pose[6], pose[7]), cadre)
	toile.draw_set_transform(Vector2.ZERO)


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
