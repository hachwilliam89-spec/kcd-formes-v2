extends SceneTree
## En 2D HD, le pointeur doit désigner la case affichée, malgré la caméra inclinée et
## la route en contrebas. La vague témoin doit aussi se rejouer jusqu'au bout.

const DECOR: String = "res://visuals/hd2d/desert/decor.json"
const SEQUENCE: String = "res://game/bench/temoin_hd.json"
const FORMATS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1280, 1024)]


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var decor: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(DECOR)))
	var disposition: MapLayoutDto = MapLayoutDto.from_variant(decor["disposition"])
	var camera: CadreHd = CadreHd.new()
	root.add_child(camera)
	for format: Vector2i in FORMATS:
		root.size = format
		camera.cadrer(Rect2(Vector2.ZERO, Vector2(disposition.size())))
		if not _pointer_partout(camera, disposition, format):
			return
	camera.queue_free()
	if not _verifier_sequence(disposition):
		return
	print("OK CadreHd")
	quit()


func _pointer_partout(camera: CadreHd, disposition: MapLayoutDto, format: Vector2i) -> bool:
	var ecran: Rect2 = Rect2(Vector2.ZERO, camera.get_viewport().get_visible_rect().size).grow(1)
	for y: int in disposition.height:
		for x: int in disposition.width:
			var case: Vector2i = Vector2i(x, y)
			var lieu: Vector3 = CadreHd.vers_monde(Vector2(case), CadreHd.hauteur_de(case, disposition))
			var point: Vector2 = camera.unproject_position(lieu)
			if not ecran.has_point(point):
				return _echec("La case %s sort du cadre en %s" % [case, format])
			var trouvee: Vector2i = camera.case_sous(point, disposition)
			if trouvee != case:
				return _echec("En %s, le centre de %s désigne %s" % [format, case, trouvee])
	return true


func _verifier_sequence(disposition: MapLayoutDto) -> bool:
	var donnees: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(SEQUENCE)))
	if (donnees["ticks"] as Array).size() != (donnees["heros"] as Array).size():
		return _echec("Le journal du héros ne suit pas les ticks")
	for fiche: Dictionary in donnees["tours"]:
		var tour: TowerDto = TowerDto.from_variant(fiche)
		if not disposition.is_buildable(tour.cell):
			return _echec("La tour %s est posée hors des cases constructibles" % tour.id)
	return true


func _echec(message: String) -> bool:
	push_error(message)
	quit(1)
	return false
