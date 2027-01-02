extends SceneTree
## Le relief naturel reste un décor : les cases gardent la hauteur du serveur et aucune cime
## ne cache un emplacement, une voie ou l'arrivée des ennemis.

const CARTES: Array[String] = ["desert", "spring", "autumn", "fourche"]

var erreurs: int = 0


func _initialize() -> void:
	for nom: String in CARTES:
		var decor: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PlateauHd.DECOR % nom))
		var disposition: MapLayoutDto = MapLayoutDto.from_variant(decor["disposition"])
		OrnementsHd.completer(disposition, decor["motifs"])
		var relief: ReliefHd = ReliefHd.new()
		root.add_child(relief)
		relief.construire(nom, disposition, decor["motifs"])
		_verifier_les_cases(nom, disposition, relief.terrain)
		_verifier_les_talus(nom, disposition, relief.terrain)
		_verifier_la_chute(nom, disposition, relief.terrain)
		_verifier_les_cimes(nom, disposition, relief)
		relief.free()
	quit(1 if erreurs else 0)


## Le maillage, et pas seulement la fonction de hauteur, respecte le centre de chaque case.
func _verifier_les_cases(nom: String, disposition: MapLayoutDto, terrain: TerrainHd) -> void:
	for z: int in disposition.height:
		for x: int in disposition.width:
			var case := Vector2i(x, z)
			var attendue: float = CadreHd.hauteur_de(case, disposition)
			var numero: int = _numero(terrain, Vector2(case) + Vector2(0.5, 0.5))
			var obtenue: float = terrain._hauteur_du_point(numero)
			if disposition.is_water(case):
				_exiger(obtenue < 0.0, "%s : l'eau de %s est creusée" % [nom, case])
			else:
				_exiger(is_equal_approx(obtenue, attendue), "%s : case %s à %.2f au lieu de %.2f" % [nom, case, obtenue, attendue])


## Le talus arrondit les angles de la voie, sans jamais mordre sur le milieu où passent les ennemis.
func _verifier_les_talus(nom: String, disposition: MapLayoutDto, terrain: TerrainHd) -> void:
	for z: int in disposition.height:
		for x: int in disposition.width:
			if not disposition.is_corridor(Vector2i(x, z)):
				continue
			for dz: int in range(3, TerrainHd.FINESSE - 2):
				for dx: int in range(3, TerrainHd.FINESSE - 2):
					var lieu := Vector2(x, z) + Vector2(dx, dz) / TerrainHd.FINESSE
					_exiger(terrain._hauteur_du_point(_numero(terrain, lieu)) <= 0.0, "%s : un rocher pousse sur la voie en %s" % [nom, lieu])


func _verifier_la_chute(nom: String, disposition: MapLayoutDto, terrain: TerrainHd) -> void:
	_exiger(terrain.chute.is_finite(), "%s : le duché a sa chute d'eau" % nom)
	_exiger(terrain.chute.y + TerrainHd.LARGEUR_BASSIN <= 0.5, "%s : le bassin reste derrière la première rangée" % nom)
	for x: int in range(floori(terrain.chute.x) - 1, floori(terrain.chute.x) + 2):
		for z: int in range(floori(terrain.chute.y), 0):
			_exiger(not disposition.contains(Vector2i(x, z)), "%s : la chute tombe hors de la grille" % nom)


## Une cime droite couvre à l'écran le sol situé derrière elle. Le centre d'un emplacement,
## d'une voie ou d'une entrée n'en fait jamais partie.
func _verifier_les_cimes(nom: String, disposition: MapLayoutDto, relief: ReliefHd) -> void:
	var arbres: int = 0
	var rochers: Dictionary = {}
	for image: Texture2D in relief._lots:
		var fichier: String = image.resource_path.get_file()
		for place: Transform3D in relief._lots[image]["places"]:
			if fichier.begins_with("rocher-") and (place.origin.x < 0 or place.origin.x > disposition.width):
				rochers[place.origin.x < 0] = true
				_exiger(not relief.terrain.alcove(floori(place.origin.x), floori(place.origin.z)), "%s : un rocher ferme le bord du chemin en %s" % [nom, place.origin])
			if not fichier.begins_with("essence-"):
				continue
			arbres += 1
			var portee: float = image.get_height() / BoisHd.PIXELS_PAR_CASE / sin(deg_to_rad(CadreHd.INCLINAISON))
			# Un arbre de la rive pousse en contrebas : la falaise absorbe une part de sa hauteur.
			portee -= (CadreHd.HAUTEUR_TERRASSE - minf(place.origin.y, CadreHd.HAUTEUR_TERRASSE)) / tan(deg_to_rad(CadreHd.INCLINAISON))
			var demi: float = image.get_width() / BoisHd.PIXELS_PAR_CASE * 0.3
			for z: int in range(floori(place.origin.z - portee), ceili(place.origin.z)):
				for x: int in range(floori(place.origin.x - demi), ceili(place.origin.x + demi)):
					var case := Vector2i(x, z)
					var centre := Vector2(x + 0.5, z + 0.5)
					if absf(centre.x - place.origin.x) > demi or centre.y > place.origin.z or centre.y < place.origin.z - portee:
						continue
					_exiger(not disposition.is_buildable(case) and not disposition.is_corridor(case),
						"%s : %s en %s cache la case %s" % [nom, fichier, place.origin, case])
	_exiger(arbres >= (12 if nom == "desert" else 40), "%s : %d arbres seulement" % [nom, arbres])
	_exiger(rochers.size() == 2, "%s : les deux flancs portent des rochers" % nom)


func _numero(terrain: TerrainHd, lieu: Vector2) -> int:
	var point: Vector2i = Vector2i(((lieu - Vector2(terrain.origine)) * TerrainHd.FINESSE).round())
	return point.y * terrain.cotes.x + point.x


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1
