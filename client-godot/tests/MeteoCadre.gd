extends SceneTree
## La météo se dessine au-dessus des unités et la brume au sol, toutes deux sous le cadre doré, et s’arrêtent au bord du plateau.
## Le web obtient ce découpage de son canvas.

const CARTES: Dictionary = {"fourche": "", "desert": "", "spring": "SPRING", "autumn": "AUTUMN"}
const SCENES: Array[String] = ["res://game/Game.tscn", "res://game/multi/Match.tscn"]
const PLATEAU: Vector2i = Vector2i(20, 16)

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	for chemin: String in SCENES:
		var ecran: Node = (load(chemin) as PackedScene).instantiate()
		for carte: String in CARTES:
			_verifier_carte(ecran, chemin.get_file(), carte)
		_verifier_remplacement(ecran)
		# L’écran n’a pas démarré : il n’a pas encore adopté sa barre de gardien.
		if ecran.get("_gardien") != null:
			(ecran.get("_gardien") as Node).free()
		ecran.free()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _verifier_carte(ecran: Node, scene: String, carte: String) -> void:
	_afficher_intemperies(ecran, carte)
	var calques: Array[CanvasItem] = _calques_meteo(ecran)
	_verifier(calques.size() == (1 if CARTES[carte] == "" else 3), "%s, %s : %d calques trouvés" % [scene, carte, calques.size()])
	var ordre: Array[Node] = ecran.find_children("*", "CanvasItem", true, false)
	for calque: CanvasItem in calques:
		var nom: String = "%s, %s, %s" % [scene, carte, calque.name]
		_verifier(_profondeur(calque) == _profondeur(ecran.get_node("%CadreCarte")), "%s : même profondeur que le cadre" % nom)
		var devant: bool = ordre.find(calque) > ordre.find(ecran.get_node("%BattleView"))
		_verifier(devant == (calque.name != &"Fog"), "%s : du bon côté des unités" % nom)
		_verifier(ordre.find(calque) < ordre.find(ecran.get_node("%CadreCarte")), "%s : sous le cadre" % nom)
		_verifier(_decoupe(calque) == Rect2(Vector2.ZERO, Vector2(PLATEAU) * Grid.CELL_SIZE), "%s : découpé au plateau" % nom)


func _afficher_intemperies(ecran: Node, carte: String) -> void:
	var disposition: MapLayoutDto = MapLayoutDto.from_variant({"id": carte, "width": PLATEAU.x, "height": PLATEAU.y,
		"terrain": CARTES[carte], "castle": {"x": 19, "y": 15}})
	ecran.get_node("%BattleView").call("setup", disposition, null)
	ecran.get_node("%SeasonView").call("setup", disposition, ecran.get_node("%BattleView"))


## Les grains d’ambiance, puis la brume et la pluie des deux cartes à terrain changeant.
func _calques_meteo(ecran: Node) -> Array[CanvasItem]:
	var calques: Array[CanvasItem] = []
	for nom: String in ["Grains", "Fog", "Sky"]:
		for noeud: Node in ecran.get_node("%MapView").find_children(nom, "CanvasItem", true, false):
			if not noeud.is_queued_for_deletion():
				calques.append(noeud as CanvasItem)
	return calques


func _profondeur(element: CanvasItem) -> int:
	var total: int = 0
	var noeud: Node = element
	while noeud is CanvasItem:
		total += (noeud as CanvasItem).z_index
		noeud = noeud.get_parent()
	return total


func _decoupe(element: CanvasItem) -> Rect2:
	var noeud: Node = element
	while noeud != null and not noeud is MapView:
		if noeud is Control and (noeud as Control).clip_contents:
			return (noeud as Control).get_rect()
		noeud = noeud.get_parent()
	return Rect2()


func _verifier_remplacement(ecran: Node) -> void:
	for carte: String in ["spring", "spring", "autumn", "fourche"]:
		_afficher_intemperies(ecran, carte)
	_verifier(_calques_meteo(ecran).size() == 1, "Quitter une carte retire sa pluie et sa brume")
