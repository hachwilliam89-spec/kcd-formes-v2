class_name Fortifications
extends RefCounted
## Les rangées de socles sont suivies des mêmes rangées pour les armes.
var texture: Texture2D
var taille: Vector2i
var images: int
var decalage: int
var _types: Array
var _pivots: Dictionary


func charger(manifeste: String, saison: String) -> void:
	if not FileAccess.file_exists(manifeste):
		return
	var fiche: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(manifeste)))
	_types = fiche["types"]
	_pivots = fiche["mounts"]
	images = int(fiche["frames"])
	taille = Vector2i(int(fiche["width"]), int(fiche["height"]))
	decalage = _types.size() * _pivots[_types.front()].size()
	texture = TextureCache.get_texture(manifeste.get_base_dir().path_join(saison + ".png"))


func ligne(type: String, niveau: int) -> int:
	if texture == null or not _types.has(type):
		return -1
	var nombre: int = _pivots[type].size()
	return _types.find(type) * nombre + clampi(niveau - 1, 0, nombre - 1)


func pivot(type: String, niveau: int) -> float:
	var ancrages: Array = _pivots[type]
	return float(ancrages[clampi(niveau - 1, 0, ancrages.size() - 1)])


func cadre(rangee: int, image: int) -> Rect2:
	return Rect2(Vector2(image * taille.x, rangee * taille.y), Vector2(taille))
