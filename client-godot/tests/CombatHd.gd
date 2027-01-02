extends SceneTree
## Attaques et marche en 2D HD : chaque ennemi joue le coup du plateau 2D, à ses couleurs,
## et ses pas suivent la distance parcourue.

const IMAGE: float = 1.0 / 30
const TYPES: Array[String] = ["GOBLIN", "ORC", "SAPEUR", "TROLL", "CHARIOT", "DARK_KNIGHT", "BOSS_WARLORD"]
const CARTES: Array[String] = ["spring", "desert", "autumn", "fourche"]

var erreurs: int = 0
var catalogue: VisualCatalog = load("res://visuals/visual_catalog.tres")
var combat: CombatHd
var lecteur: TickPlayer


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	for carte: String in CARTES:
		for type: String in TYPES if carte == "desert" else ["BOSS_WARLORD"] as Array[String]:
			_verifier_coup(carte, type)
	var bord: Rect2 = JaugesHd.cadre_jauge(Vector2(100, 3), 50)
	_verifier(bord == Rect2(75, 2, 50, 4), "En plan proche, la jauge du gardien est coupée en haut")
	var milieu: Rect2 = JaugesHd.cadre_jauge(Vector2(100, 40), 50)
	_verifier(milieu == Rect2(75, 36, 50, 4), "La jauge doit suivre la tête au centre du plateau")
	_verifier_premier_tick()
	_verifier_contours()
	_verifier_dissolution()
	_verifier_passages()
	_verifier_marche()
	_verifier_dragon()
	_verifier_assaut()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _installer(carte: String, ticks: Array[TickDto]) -> void:
	var texte: String = FileAccess.get_file_as_string("res://visuals/hd2d/%s/decor.json" % carte)
	var camera: CadreHd = CadreHd.new()
	root.add_child(camera)
	camera.make_current()
	camera.cadrer(Rect2(0, 0, 20, 16))
	lecteur = TickPlayer.new()
	combat = CombatHd.new()
	combat.add_child(lecteur)
	combat.add_child(camera.duplicate())
	camera.free()
	root.add_child(combat)
	combat.set_process(false)
	lecteur.set_process(false)
	combat.catalogue = catalogue
	combat.preparer(MapLayoutDto.from_variant(DtoParse.dict(JSON.parse_string(texte))["disposition"]), PlaceholderTexture2D.new())
	combat.suivre(lecteur)
	lecteur.play(ticks)


func _avancer() -> void:
	lecteur._process(IMAGE)
	combat._process(IMAGE)


func _tick(numero: int, type: String, lieu: Vector2, visee: bool, sorti: bool = false) -> TickDto:
	var ennemi: Dictionary = {"id": "a", "type": type, "x": lieu.x, "y": lieu.y, "hp": 10, "maxHp": 10, "alive": true}
	var genre: String = "RAY" if type in ["TROLL", "CHARIOT", "BOSS_WARLORD"] else "CONTACT"
	var trace: Dictionary = {"enemyId": "a", "type": type, "kind": genre, "x": lieu.x, "y": lieu.y, "tx": 8, "ty": 1}
	return TickDto.from_variant({"tick": numero, "castleHp": 100, "enemies": [] if sorti else [ennemi],
		"towerDamageEvents": [{"enemyId": "a", "towerId": "t", "damage": 1, "trace": trace}] if visee else [],
		"reachedCastle": ["a"] if sorti else []})


func _verifier_coup(carte: String, type: String) -> void:
	var ticks: Array[TickDto] = []
	for i: int in 12:
		ticks.append(_tick(i, type, Vector2(6, 3), true))
	_installer(carte, ticks)
	var arme: int = catalogue.combattant(type, "a", carte).variante % 4
	var teinte: Color
	if type == "BOSS_WARLORD":
		teinte = FrappesGardiens.TEINTES[CARTES.find(carte)]
	elif type == "DARK_KNIGHT":
		teinte = FrappesTroupes.GLACE if arme == 1 else FrappesTroupes.VIOLET
	else:
		teinte = FrappesTroupes.TEINTES[type][arme]
	var vue: bool = false
	var rayon: bool = false
	for i: int in 24:
		_avancer()
		vue = vue or _contient(teinte)
		rayon = rayon or not combat._eclats._rayons.is_empty()
	_verifier(vue, "%s sur %s : le coup n’a pas la couleur de l’arme" % [type, carte])
	_verifier(not rayon, "%s sur %s : un trait remplace le coup" % [type, carte])
	combat.free()


func _contient(teinte: Color) -> bool:
	var toile: FrappesHd = combat._frappes
	for i: int in toile.nombre():
		var debut: int = i * ToileHd.FLOTTANTS + 12
		var couleur: Color = Color(toile._donnees[debut], toile._donnees[debut + 1], toile._donnees[debut + 2])
		if couleur.is_equal_approx(Color(teinte, 1)):
			return true
	return false


## Deux vitesses, même distance : les pieds doivent être dans la même pose.
func _verifier_marche() -> void:
	var visuel: EnemyVisual = catalogue.combattant("GOBLIN", "a", "desert")
	for vitesse: float in [0.1, 0.25]:
		var ticks: Array[TickDto] = []
		for i: int in 20:
			ticks.append(_tick(i, "GOBLIN", Vector2(3 + i * vitesse, 3), false))
		_installer("desert", ticks)
		for i: int in 40:
			_avancer()
			var allure: AllureEnnemi = combat._ennemis["a"]["allure"]
			var attendu: Rect2 = visuel.frame_rect(visuel.image_marche(allure.distance, 0, allure.arrete))
			_verifier((combat._ennemis["a"]["planche"] as PlancheHd).region_rect == attendu, "Le pas ne suit pas la distance")
		combat.free()


func _verifier_dragon() -> void:
	var ticks: Array[TickDto] = []
	for i: int in 12:
		ticks.append(_tick(i, "BOSS_WARLORD", Vector2(5 + i * 0.08, 3), true))
	_installer("desert", ticks)
	var dresse: bool = false
	var precedent: float = -INF
	for i: int in 30:
		_avancer()
		var planche: PlancheHd = combat._ennemis["a"]["planche"]
		_verifier(planche.visible != combat._dragon.planche.visible, "Un seul dragon est visible à la fois")
		_verifier(planche.position.x >= precedent, "Le dragon souffle sans cesser d’avancer")
		precedent = planche.position.x
		dresse = dresse or combat._dragon.planche.visible
	_verifier(dresse, "Le dragon dresse le cou vers sa cible")
	combat.free()


func _verifier_assaut() -> void:
	_installer("desert", [_tick(0, "ORC", Vector2(6, 3), false), _tick(1, "ORC", Vector2(6, 3), false, true),
		_tick(2, "ORC", Vector2(6, 3), false, true)] as Array[TickDto])
	for i: int in 7:
		_avancer()
	_verifier(combat._ennemis.is_empty() and combat._partants.size() == 1, "Un ennemi arrivé au château frappe avant de disparaître")
	for i: int in 20:
		_avancer()
	_verifier(combat._partants.is_empty(), "Il disparaît ensuite")
	combat.free()


func _verifier_premier_tick() -> void:
	var ticks: Array[TickDto] = [_tick(0, "GOBLIN", Vector2(6, 3), false)]
	_installer("desert", ticks)
	combat.poster_heros("zahir", Vector2(3, 5))
	lecteur._process(IMAGE)
	_verifier(combat._heros.has("zahir"), "Le premier tick conserve les héros postés au palais")
	var cible: Vector3 = combat._cible("a")
	_verifier(is_equal_approx(cible.x, 6.5), "Le premier tir vise le gobelin avant même le premier rendu")
	combat.free()


func _verifier_passages() -> void:
	for x: float in [0.2, 18.8]:
		var ticks: Array[TickDto] = []
		for i: int in 12:
			ticks.append(_tick(i, "GOBLIN", Vector2(x, 8), false))
		_installer("spring", ticks)
		_avancer()
		var pied: Vector3 = combat.jauges()[0].pied
		var naissance: float = _taille_a()
		_verifier(is_equal_approx(pied.x, x + 0.5), "Le passage ne déplace ni la cible ni sa jauge")
		_verifier(_vortex_ouvert(), "Le portail de Valfleur ouvre un vortex à l’arrivée du gobelin")
		for entree: Vector2i in combat._vortex:
			_verifier(is_equal_approx(combat._vortex[entree].position.x, entree.x + 0.5), "Le vortex reste centré sur l’entrée")
		_verifier(naissance < 0.5, "Le gobelin sort du vortex au lieu de surgir d’un coup")
		lecteur.pause()
		combat._process(2.0)
		_verifier(_vortex_ouvert() and is_equal_approx(_taille_a(), naissance), "Le passage reste figé en pause")
		lecteur.reprendre()
		for i: int in 16:
			_avancer()
		_verifier(is_equal_approx(_taille_a(), 1.0), "Le gobelin a sa taille normale une fois sorti")
		for i: int in 20:
			_avancer()
		_verifier(not _vortex_ouvert(), "Un ennemi déjà présent ne relance pas le vortex")
		combat.free()
	for position: Vector2 in [Vector2(7, 3), Vector2(0, 3)]:
		var vide := TickDto.from_variant({"tick": 81, "castleHp": 100, "enemies": []})
		_installer("autumn", [vide, _tick(82, "GOBLIN", position, false)])
		for i: int in 4:
			_avancer()
		_verifier(_vortex_ouvert() == (position.x == 0), "En cours de vague, seule une arrivée près de l’arche la réveille")
		combat.free()
		_installer("autumn", [_tick(82, "GOBLIN", position, false)])
		_avancer()
		_verifier(not _vortex_ouvert() and is_equal_approx(_taille_a(), 1.0), "Une reprise ne rejoue pas le passage")
		combat.free()
	MouvementReduit.actif = true
	_installer("desert", [_tick(0, "GOBLIN", Vector2(0, 3), false)])
	_avancer()
	_verifier(not _vortex_ouvert() and is_equal_approx(_taille_a(), 1.0), "Pas de vortex en mouvement réduit")
	combat.free()
	MouvementReduit.actif = false


func _vortex_ouvert() -> bool:
	return combat._vortex.values().any(func(vortex: VortexHd) -> bool: return vortex.visible)


func _taille_a() -> float:
	return (combat._ennemis["a"]["planche"] as Node3D).scale.y / CadreHd.REDRESSEMENT


## Le trait garde la même épaisseur à l'écran pour un petit ennemi dessiné finement et pour une
## tour. Le décor, lui, n'en reçoit pas.
func _verifier_contours() -> void:
	var image: PlaceholderTexture2D = PlaceholderTexture2D.new()
	image.size = Vector2(480, 1536)
	for cas: Array in [[Vector2(40, 64), 1.0, 1.0], [Vector2(96, 96), 1.1, 2.0]]:
		var planche: PlancheHd = PlancheHd.creer(image, cas[0], cas[1])
		var decor: ShaderMaterial = planche.material_override
		planche.cerner()
		var cernee: ShaderMaterial = planche.material_override
		_verifier(cernee.get_shader_parameter("contour") == cas[2], "Épaisseur du contour pour %s" % cas[0])
		_verifier(cernee.get_shader_parameter("cadre") == cas[0], "Le contour reste dans son image")
		_verifier(decor.get_shader_parameter("contour") == null, "Le décor de la même planche reste sans contour")
		planche.free()


## Un ennemi vivant est cerné ; son corps qui part en miettes ne l’est plus.
func _verifier_dissolution() -> void:
	var mort: TickDto = _tick(2, "ORC", Vector2(6, 3), false, true)
	mort.reached_castle.clear()
	mort.deaths.append("a")
	_installer("autumn", [_tick(0, "ORC", Vector2(6, 3), false), _tick(1, "ORC", Vector2(6, 3), false), mort])
	_avancer()
	_verifier(_contour(combat._ennemis["a"]) > 0.0, "Un ennemi vivant est cerné")
	for i: int in 30:
		if combat._partants.is_empty():
			_avancer()
	_verifier(combat._partants.size() == 1, "Un ennemi tué se dissout avant de disparaître")
	if not combat._partants.is_empty():
		_verifier(_contour(combat._partants[0]) == 0.0, "Un corps qui se dissout n’est plus cerné")
	combat.free()


func _contour(fiche: Dictionary) -> float:
	var epaisseur: Variant = ((fiche["planche"] as PlancheHd).material_override as ShaderMaterial).get_shader_parameter("contour")
	return 0.0 if epaisseur == null else epaisseur
