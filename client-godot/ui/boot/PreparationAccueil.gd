class_name PreparationAccueil
extends SubViewport
## Dessine une première fois le décor de l’accueil, hors de l’écran et un plan à la fois.
## La carte graphique compile chaque nuanceur à son premier dessin. Réunies dans la
## première image de l’accueil, ces compilations figeaient le jeu près d’une seconde.

## Part de la préparation déjà faite, de 0 à 1.
signal avancee(part: float)

const DECOR: String = "res://ui/home/DecorAccueil.tscn"
## Lecture des fichiers, premier dessin du panorama, puis du plateau des duchés.
const PART_LECTURE: float = 0.4
const PART_PANORAMA: float = 0.65
const PART_RELIEF: float = 0.8

## Garde la scène suivante en mémoire jusqu’au changement d’écran.
var _scenes: Array[PackedScene] = []


func _init() -> void:
	size = Vector2i(64, 36)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func preparer(ecran: String) -> void:
	await _lire([DECOR, ecran, DecorAccueil.PLATEAU])
	await _dessiner()
	avancee.emit(1.0)


func _lire(chemins: Array[String]) -> void:
	for index: int in chemins.size():
		var chemin: String = chemins[index]
		if ResourceLoader.load_threaded_request(chemin, "PackedScene") != OK:
			continue
		var suivi: Array = []
		while ResourceLoader.load_threaded_get_status(chemin, suivi) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			avancee.emit((index + float(suivi[0])) / chemins.size() * PART_LECTURE)
			await get_tree().process_frame
		_scenes.append(ResourceLoader.load_threaded_get(chemin) as PackedScene)
		avancee.emit((index + 1.0) / chemins.size() * PART_LECTURE)
		await get_tree().process_frame


func _dessiner() -> void:
	if _scenes.is_empty() or _scenes[0] == null:
		return
	var decor: DecorAccueil = _scenes[0].instantiate() as DecorAccueil
	add_child(decor)
	decor.set_process(false)
	await _montrer_par_nuanceur(decor.get_node("%Relief"), PART_LECTURE, PART_PANORAMA)
	for duche: int in TerrainDuches.SAISONS.size():
		PlateauDuches.lever_relief(duche)
		avancee.emit(lerpf(PART_PANORAMA, PART_RELIEF, (duche + 1.0) / TerrainDuches.SAISONS.size()))
		await get_tree().process_frame
	decor.afficher_duche(TerrainDuches.SAISONS[0], false)
	await _montrer_par_nuanceur(decor.plateau(), PART_RELIEF, 1.0)


## Un seul nuanceur nouveau par image : chacun se compile à son premier dessin.
func _montrer_par_nuanceur(racine: Node, debut: float, fin: float) -> void:
	var groupes: Array = ReliefAccueil.regrouper_plans(racine).values()
	for groupe: Array in groupes:
		for plan: GeometryInstance3D in groupe:
			plan.hide()
	await get_tree().process_frame
	for index: int in groupes.size():
		for plan: GeometryInstance3D in groupes[index]:
			plan.show()
		avancee.emit(lerpf(debut, fin, (index + 1.0) / groupes.size()))
		await get_tree().process_frame
	# Le dernier plan montré est dessiné à la fin de cette image.
	await get_tree().process_frame
