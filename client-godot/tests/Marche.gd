extends SceneTree
## Marche des ennemis : les pas suivent la distance parcourue, et le pied posé recule.

const COTE: int = 96
const IMAGES: int = 24
## Dernières lignes de la planche où seul un pied posé touche le sol.
const SEMELLE: Vector2i = Vector2i(83, 85)

var erreurs: int = 0
var catalogue: VisualCatalog


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	catalogue = load("res://visuals/visual_catalog.tres")
	catalogue.charger_planches()
	_verifier_cadence()
	_verifier_sens_des_pieds()
	_verifier_gardiens()
	_verifier_arret()
	_verifier_appui()
	_verifier_souffle()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _verifier_cadence() -> void:
	var gobelin: EnemyVisual = catalogue.enemy("GOBLIN")
	_verifier(gobelin.foulee > 0, "Le gobelin a une foulée")
	var demi: int = gobelin.image_marche(gobelin.foulee * 0.5, 0, false)
	_verifier(demi == gobelin.image_marche(gobelin.foulee * 0.5, 99, false), "Le temps seul ne fait pas marcher")
	_verifier(demi == 12 and gobelin.image_marche(gobelin.foulee * 1.5, 0, false) == 12, "Un cycle par foulée")
	var veilleuse: EnemyVisual = catalogue.combattant("BOSS_WARLORD", "a", "fourche")
	_verifier(veilleuse.image_marche(0, 0.2, false) != veilleuse.image_marche(0, 0.4, false), "La Veilleuse bat des ailes même arrêtée")
	_verifier(veilleuse.foulee == 0 and catalogue.combattant("BOSS_WARLORD", "a", "desert").foulee > 0,
		"Chaque gardien a sa propre foulée")


## Mesure le pied posé sur la planche : il doit reculer d’une image à l’autre.
func _verifier_sens_des_pieds() -> void:
	for type: String in ["GOBLIN", "ORC", "SAPEUR", "TROLL", "CHARIOT"]:
		var visuel: EnemyVisual = catalogue.enemy(type)
		var planche: Image = visuel.texture().get_image()
		if planche.is_compressed():
			planche.decompress()
		var recul: int = 0
		for i: int in IMAGES:
			var avant: int = _talon(planche, visuel, i)
			var apres: int = _talon(planche, visuel, i + 1)
			# Un grand saut correspond au changement de pied, pas au glissement.
			if absi(apres - avant) <= 4:
				recul += avant - apres
		_verifier(recul > 0, "%s : le pied posé avance de %d pixels par cycle" % [type, -recul])


func _talon(planche: Image, visuel: EnemyVisual, pas: int) -> int:
	var image: int = visuel.image_marche((pas + 0.5) * visuel.foulee / IMAGES, 0, false)
	var coin: Vector2i = Vector2i(visuel.frame_rect(image).position)
	for x: int in range(28 if visuel.type == "SAPEUR" else 0, COTE):
		for y: int in range(SEMELLE.x, SEMELLE.y):
			if planche.get_pixel(coin.x + x, coin.y + y).a > 0.5:
				return x
	return 0


## Une image répétée fige le gardien, puis le fait sauter à la suivante.
func _verifier_gardiens() -> void:
	for carte: String in ["spring", "desert", "autumn", "fourche"]:
		var visuel: EnemyVisual = catalogue.combattant("BOSS_WARLORD", "a", carte)
		var planche: Image = visuel.texture().get_image()
		if planche.is_compressed():
			planche.decompress()
		for plage: Vector2i in [visuel.walk_frames, visuel.die_frames, visuel.attack_frames]:
			var vues: Dictionary = {}
			for i: int in range(plage.x, plage.y + 1):
				vues[hash(planche.get_region(Rect2i(visuel.frame_rect(i))).get_data())] = true
			var attendues: int = plage.y - plage.x + 1
			_verifier(vues.size() == attendues, "%s : %d images différentes sur %d à partir de la %de" % [
				carte, vues.size(), attendues, plage.x])


func _verifier_arret() -> void:
	var orc: EnemyVisual = catalogue.enemy("ORC")
	for distance: int in 30:
		_verifier(orc.image_marche(distance, 0, true) in [6, 18], "Un ennemi arrêté repose ses deux pieds")
	var allure: AllureEnnemi = AllureEnnemi.new(Vector2(220, 220), false)
	allure.avancer(Vector2(224, 220), 1, null, -1, "ORC", false)
	_verifier(not allure.arrete, "Il marche tant qu’il avance")
	allure.avancer(Vector2(224, 220), 1.2, null, -1, "ORC", false)
	_verifier(allure.arrete, "Il s’arrête quand il n’avance plus")


func _verifier_appui() -> void:
	var allure: AllureEnnemi = AllureEnnemi.new(Vector2(220, 220), false)
	var trace: TraceSiege = TraceSiege.lire({"enemyId": "a", "type": "TROLL", "kind": "RAY", "x": 5, "y": 5, "tx": 8, "ty": 5, "radius": 0})
	var depart: float = allure.distance
	allure.avancer(Vector2(224, 220), 1, trace, 4, "TROLL", false)
	_verifier(allure.centre.x == 220 and allure.distance == depart, "Le troll frappe les pieds plantés")
	allure.avancer(Vector2(225, 220), 1.1, trace, 10, "TROLL", false)
	_verifier(allure.centre.x > 220 and allure.distance > depart, "Il rattrape sa place en marchant")
	allure = AllureEnnemi.new(Vector2(220, 220), false)
	allure.avancer(Vector2(224, 220), 1, trace, 4, "BOSS_WARLORD", true)
	_verifier(allure.centre.x == 224, "Le dragon souffle sans cesser d’avancer")


func _verifier_souffle() -> void:
	var dragon: EnemyVisual = EnemyVisual.new()
	dragon.attack_frames = Vector2i(24, 35)
	var immobile: AllureEnnemi = AllureEnnemi.new(Vector2.ZERO, false)
	for pose_jet: int in range(5, 9):
		_verifier(GesteEnnemi.image_dragon(dragon, immobile, pose_jet) == 24 + pose_jet,
			"Le dragon immobile anime son aile et sa queue pendant le jet, pose %d" % pose_jet)
	var precedente: float = -1
	for i: int in 110:
		var pose: float = DragonSolaire.pose_du_souffle(i * 0.01, 17)
		_verifier(pose > precedente, "La pose du souffle avance toujours")
		precedente = pose
	var debut: float = 5.0 / 17
	_verifier(is_equal_approx(DragonSolaire.pose_du_souffle(debut + 4.0 / 17 + 0.4, 17), 9), "Le jet dure 0,4 seconde de plus")
