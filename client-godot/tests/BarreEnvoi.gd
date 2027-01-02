extends SceneTree
## Portraits lus avant l’ouverture d’un plateau : barre d’envoi du versus et aperçu de vague.

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	_verifier_barre_envoi()
	_verifier_gardien_du_duche()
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


## Le « Seigneur » envoyé est le gardien du duché joué. L’hôte peut changer de duché au salon,
## et le catalogue des envois peut arriver après la carte.
func _verifier_gardien_du_duche() -> void:
	var catalogue: VisualCatalog = _catalogue_neuf()
	var seigneur: SendSpecDto = SendSpecDto.new()
	seigneur.type = "BOSS_WARLORD"
	var envois: Array[SendSpecDto] = [seigneur]
	var barre: Variant = load("res://game/multi/SendBar.gd").new()
	barre.terrain("autumn")
	barre.setup(envois, catalogue)
	_verifier_gardien(barre, catalogue, "autumn")
	for carte: String in catalogue.duches:
		barre.terrain(carte)
		_verifier_gardien(barre, catalogue, carte)
	barre.free()


func _verifier_gardien(barre: Node, catalogue: VisualCatalog, carte: String) -> void:
	var portraits: Array[Node] = barre.find_children("*", "Control", true, false).filter(
		func(noeud: Node) -> bool: return "visual" in noeud)
	_verifier(portraits.size() == 1 and portraits[0].get("visual") == catalogue.combattant("BOSS_WARLORD", "", carte),
		"Barre d’envoi : gardien de %s" % carte)
