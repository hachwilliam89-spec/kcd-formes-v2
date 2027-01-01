extends SceneTree
## Attaques des ennemis : tracé des frappes comparé au web, orientation, appui et transitions.

const TOLERANCE_PIXELS: int = 6

var erreurs: int = 0


class Releve:
	static func ajouter(pixels: Dictionary, centre: Vector2, taille: float) -> void:
		var coin: Vector2 = Vector2(PinceauSiege.arrondi(centre.x - taille * 0.5), PinceauSiege.arrondi(centre.y - taille * 0.5))
		for x: int in range(int(coin.x), int(PinceauSiege.arrondi(coin.x + taille))):
			for y: int in range(int(coin.y), int(PinceauSiege.arrondi(coin.y + taille))):
				pixels[Vector2i(x, y)] = true


class ReleveTroupes extends FrappesTroupes:
	var pixels: Dictionary = {}

	func carre(centre: Vector2, taille: float, _couleur: Color) -> void:
		Releve.ajouter(pixels, centre, taille)

	func bande(debut: float, fin: float, y: float, _couleur: Color) -> void:
		for x: int in range(int(debut), int(fin) + 1):
			pixels[Vector2i(x, int(y))] = true


class ReleveGardiens extends FrappesGardiens:
	var pixels: Dictionary = {}

	func carre(centre: Vector2, taille: float, _couleur: Color) -> void:
		Releve.ajouter(pixels, centre, taille)


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	_verifier_traces()
	_verifier_orientation()
	_verifier_appui()
	_verifier_foulee()
	_verifier_transitions()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _verifier_traces() -> void:
	var texte: String = FileAccess.get_file_as_string("res://tests/frappes-web.json")
	var cas: Array = DtoParse.array(JSON.parse_string(texte))
	_verifier(cas.size() > 100, "La référence du web est lue")
	for fiche: Dictionary in cas:
		var pixels: Dictionary = _tracer(fiche)
		var nom: String = "%s, arme %d, pose %s" % [fiche["type"], int(fiche["arme"]), fiche["pose"]]
		var attendu: Array = fiche["trace"]
		# Godot calcule en simple précision : quelques arrondis au pixel diffèrent.
		_verifier(absi(pixels.size() - int(attendu[0])) <= maxi(TOLERANCE_PIXELS, int(attendu[0]) / 100),
			"%s : %d pixels au lieu de %d" % [nom, pixels.size(), int(attendu[0])])
		if not pixels.is_empty():
			var bornes: Rect2i = _bornes(pixels)
			var ecart: int = maxi(absi(bornes.position.x - int(attendu[1])), absi(bornes.position.y - int(attendu[2])))
			ecart = maxi(ecart, maxi(absi(bornes.end.x - int(attendu[3])), absi(bornes.end.y - int(attendu[4]))))
			_verifier(ecart <= 1, "%s : le tracé est décalé de %d pixels" % [nom, ecart])


func _tracer(fiche: Dictionary) -> Dictionary:
	var depart: Vector2 = Vector2(float(fiche["depart"][0]), float(fiche["depart"][1]))
	var cible: Vector2 = Vector2(float(fiche["cible"][0]), float(fiche["cible"][1]))
	if fiche["type"] == "BOSS_WARLORD":
		var gardiens: ReleveGardiens = ReleveGardiens.new()
		gardiens.frapper(int(fiche["arme"]), float(fiche["pose"]), depart, cible, Vector2.from_angle(float(fiche["angle"])))
		return gardiens.pixels
	var troupes: ReleveTroupes = ReleveTroupes.new()
	troupes.frapper(str(fiche["type"]), int(fiche["arme"]), float(fiche["pose"]), depart, cible,
		float(fiche["echelle"]), bool(fiche["gauche"]))
	return troupes.pixels


func _bornes(pixels: Dictionary) -> Rect2i:
	var bornes: Rect2i = Rect2i(pixels.keys()[0], Vector2i.ZERO)
	for point: Vector2i in pixels:
		bornes = bornes.expand(point)
	return bornes


func _trace(genre: String, colonne: float, type: String = "ORC") -> TraceSiege:
	return TraceSiege.lire({"enemyId": "a", "type": type, "kind": genre, "x": 5, "y": 5, "tx": colonne, "ty": 5, "radius": 0})


func _verifier_orientation() -> void:
	var allure: AllureEnnemi = AllureEnnemi.new(Vector2(220, 220), false)
	allure.avancer(Vector2(222, 220), 1, _trace("RAY", 2), 4, "ORC", false)
	_verifier(allure.a_gauche, "Un tir vers l’arrière retourne l’ennemi")
	_verifier(allure.largeur < 0.75, "Le demi-tour resserre l’image")
	allure.avancer(Vector2(224, 220), 1.2, _trace("RAY", 2), 9, "ORC", false)
	_verifier(not allure.a_gauche, "Il reprend son sens de marche dès la récupération")
	allure.avancer(Vector2(226, 220), 1.4, _trace("RAY", 2), 4, "BOSS_WARLORD", true)
	_verifier(not allure.a_gauche, "Le dragon tourne le cou sans se retourner")


func _verifier_appui() -> void:
	var allure: AllureEnnemi = AllureEnnemi.new(Vector2(220, 220), false)
	for i: int in 20:
		allure.avancer(Vector2(221 + i, 220), 1, _trace("RAY", 2), 4, "ORC", false)
	_verifier(is_equal_approx(allure.centre.x, 240 - 13), "L’appui ne retarde pas l’image de plus de 13 pixels")
	var avant: float = allure.centre.x
	allure.avancer(Vector2(241, 220), 1.1, null, -1, "ORC", false)
	_verifier(allure.centre.x > avant and allure.centre.x < 241, "Le rattrapage est progressif")
	for i: int in 20:
		allure.avancer(Vector2(242 + i, 220), 1.2, null, -1, "ORC", false)
	_verifier(allure.centre.x == 261, "L’image rejoint la position du serveur")


func _verifier_foulee() -> void:
	var allure: AllureEnnemi = AllureEnnemi.new(Vector2(220, 220), false)
	allure.avancer(Vector2(224, 220), 1, _trace("RAY", 8), 9, "ORC", false)
	_verifier(allure.foulee == 4 and allure.en_mouvement, "La foulée suit la distance parcourue pendant le tir")
	allure.avancer(Vector2(224, 220), 1, _trace("RAY", 8), 9, "ORC", false)
	_verifier(allure.foulee == 4 and not allure.en_mouvement, "Un ennemi arrêté ne piétine pas")


func _verifier_transitions() -> void:
	var vue: Variant = load("res://game/battle/BattleView.gd").new()
	vue.catalog = load("res://visuals/visual_catalog.tres")
	vue.play_sounds = false
	vue.setup(MapLayoutDto.from_variant({"id": "spring", "width": 20, "height": 16, "castle": {"x": 19, "y": 15}}), null)
	var lecteur: TickPlayer = TickPlayer.new()
	vue.bind(lecteur)
	var visuel: EnemyVisual = vue.catalog.combattant("ORC", "a", "spring")
	var allure: AllureEnnemi = AllureEnnemi.new(Vector2(220, 220), false)
	_verifier(vue._image_attaque(visuel, _trace("CONTACT", 6), allure, 12.5, 9) == visuel.attack_frames.y,
		"Un coup terminé garde sa dernière pose jusqu’au tick suivant")
	allure.avancer(Vector2(224, 220), 1, _trace("RAY", 8), 9, "ORC", false)
	_verifier(vue._image_attaque(visuel, _trace("RAY", 8), allure, 9.5, 9) <= visuel.walk_frames.y,
		"Un tireur en marche reprend ses pas pendant la récupération")
	_verifier(vue._image_attaque(visuel, _trace("CONTACT", 6), allure, 9.5, 9) > visuel.walk_frames.y,
		"Un ennemi au contact termine son geste")
	lecteur.free()
	vue.free()
