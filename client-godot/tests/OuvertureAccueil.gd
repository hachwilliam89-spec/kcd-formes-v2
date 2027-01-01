extends SceneTree
## L’écran de démarrage prépare le panorama et le plateau image par image, avec une jauge qui avance,
## au lieu de figer le jeu pendant le chargement de l’accueil.

const BOOT: String = "res://ui/boot/Boot.tscn"
const IMAGES_MAXIMUM: int = 600
## Nuanceurs créés par le relief lui-même : sans préparation, ils se compilent tous à l’arrivée.
const NUANCEURS: Array[String] = ["panorama/brume", "panorama/plan", "panorama/poussieres",
	"plateau/matiere", "plateau/eau", "plateau/nuages", "plateau/halos"]

var _erreurs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.get_node("Session").set("token", "")
	change_scene_to_file(BOOT)
	await scene_changed
	var boot: Node = current_scene
	var jauge: ProgressBar = boot.get_node_or_null("%Jauge") as ProgressBar
	_attendre(jauge != null, "L’écran de démarrage montre une jauge")
	var paliers: Dictionary = {}
	var derniere: float = 0.0
	for _image: int in IMAGES_MAXIMUM:
		if current_scene != boot:
			break
		if jauge != null:
			_attendre(jauge.value >= derniere, "La jauge ne recule pas")
			derniere = jauge.value
			paliers[derniere] = true
		await process_frame
	await process_frame
	_attendre(paliers.size() >= 6, "La préparation s’étale sur plusieurs images (%d paliers)" % paliers.size())
	_attendre(is_equal_approx(derniere, 1.0), "La jauge se remplit avant l’ouverture")
	_attendre(current_scene != null and current_scene.scene_file_path == "res://ui/login/Login.tscn",
		"Sans session, le démarrage mène à la connexion")
	# L’accueil fermé, les nuanceurs restent prêts pour le retour d’une partie.
	change_scene_to_packed(_scene_vide())
	await scene_changed
	await process_frame
	for nuanceur: String in NUANCEURS:
		_attendre(ResourceLoader.has_cached("res://ui/home/" + nuanceur + ".gdshader"),
			"Le nuanceur %s reste prêt" % nuanceur)
	await _couper_la_musique()
	print("OK OuvertureAccueil" if _erreurs == 0 else "Échec OuvertureAccueil")
	quit(1 if _erreurs else 0)


func _scene_vide() -> PackedScene:
	var scene: PackedScene = PackedScene.new()
	var noeud: Node = Node.new()
	scene.pack(noeud)
	noeud.free()
	return scene


## Le lecteur audio rend sa piste avec un léger retard. Quitter pendant la musique du menu
## laisserait ce fichier ouvert, ce que la suite de tests compte comme une erreur.
func _couper_la_musique() -> void:
	root.get_node("Sound").queue_free()
	await create_timer(0.2).timeout


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1
