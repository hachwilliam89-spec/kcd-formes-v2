extends SceneTree
## Portraits lus avant l’ouverture d’un plateau : barre d’envoi du versus et aperçu de vague.

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	_verifier_barre_envoi()
	var catalogue: VisualCatalog = _catalogue_neuf()
	for type: String in _types(catalogue):
		_verifier(catalogue.combattant(type, "", "spring").texture() != null, "Aperçu de vague : portrait de %s" % type)
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


## Sans cache : un plateau ouvert par un autre test aurait déjà chargé les planches.
func _catalogue_neuf() -> VisualCatalog:
	return ResourceLoader.load("res://visuals/visual_catalog.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as VisualCatalog


func _types(catalogue: VisualCatalog) -> Array[String]:
	var types: Array[String] = []
	for visuel: EnemyVisual in catalogue.enemies:
		types.append(visuel.type)
	return types


func _verifier_barre_envoi() -> void:
	var catalogue: VisualCatalog = _catalogue_neuf()
	var envois: Array[SendSpecDto] = []
	for type: String in _types(catalogue):
		var envoi: SendSpecDto = SendSpecDto.new()
		envoi.type = type
		envois.append(envoi)
	# Chargée ici : ses scripts citent des singletons absents à la compilation d’un test.
	var barre: Variant = load("res://game/multi/SendBar.gd").new()
	barre.setup(envois, catalogue)
	var portraits: Array[Node] = barre.find_children("*", "Control", true, false).filter(
		func(noeud: Node) -> bool: return "visual" in noeud)
	_verifier(not envois.is_empty() and portraits.size() == envois.size(), "Un portrait par ennemi à envoyer")
	for i: int in portraits.size():
		_verifier((portraits[i].get("visual") as EnemyVisual).texture() != null, "Barre d’envoi : portrait de %s" % envois[i].type)
	barre.free()
