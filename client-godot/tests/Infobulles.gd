extends SceneTree
## Les infobulles restent petites, à côté de l’élément survolé et hors du plateau.

const ECRAN: Rect2 = Rect2(0, 0, 1440, 810)
const PLATEAU: Rect2 = Rect2(330, 90, 790, 640)

var _erreurs: int = 0


func _initialize() -> void:
	_lancer.call_deferred()


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1


func _lancer() -> void:
	root.get_node("Sound").muted = true
	_verifier_nombres()
	_verifier_places()
	_verifier_tours()
	_verifier_envois()
	await _verifier_survol()
	_verifier_voile()
	quit(1 if _erreurs else 0)


func _verifier_nombres() -> void:
	_verifier(Nombres.francais(4.0) == "4", "Pas de zéro inutile")
	_verifier(Nombres.francais(2.5) == "2,5", "Virgule française")


## Un texte de 130 pixels passe sur deux lignes dans une place étroite.
func _mesurer(largeur: float) -> Vector2:
	return Vector2(130, 26) if largeur >= 130 else Vector2(80, 42)


func _verifier_places() -> void:
	var infobulles: GDScript = load("res://ui/Infobulles.gd")
	var cas: Dictionary[String, Rect2] = {
		"défense": Rect2(1230, 250, 190, 70),
		"ennemi du bestiaire": Rect2(20, 300, 200, 40),
		"bouton du bandeau": Rect2(1380, 20, 44, 44),
		"portrait du pied": Rect2(400, 755, 40, 40),
		"défense collée au plateau": Rect2(1130, 250, 190, 70),
	}
	for nom: String in cas:
		var bulle: Rect2 = infobulles.placer(cas[nom], ECRAN, PLATEAU, _mesurer, 1.0)
		_verifier(ECRAN.encloses(bulle), "%s : l’infobulle tient dans la fenêtre" % nom)
		_verifier(not bulle.intersects(PLATEAU), "%s : l’infobulle laisse le plateau visible" % nom)
		_verifier(not bulle.intersects(cas[nom]), "%s : l’infobulle laisse l’élément visible" % nom)
		_verifier(bulle.grow(12).intersects(cas[nom]), "%s : l’infobulle touche presque l’élément" % nom)


func _verifier_tours() -> void:
	var barre: TowerBar = TowerBar.new()
	root.add_child(barre)
	barre.gold = 50
	barre.best_wave = 3
	var specs: Array[TowerSpecDto] = []
	for fiche: Dictionary in [{"type": "ARCHER", "cost": 50}, {"type": "MAGE", "cost": 50, "range": 2.5},
			{"type": "CATAPULT", "cost": 150}, {"type": "BALLISTA", "cost": 200, "unlockWave": 10}]:
		specs.append(TowerSpecDto.from_variant({"type": fiche.type, "cost": fiche.cost,
			"unlockWave": fiche.get("unlockWave", 0),
			"levels": [{"level": 1, "maxHp": 450, "damage": 40, "range": fiche.get("range", 4.0)}]}))
	barre.setup(specs)
	var textes: Array = barre.get_children().map(func(case_tour: Control) -> String: return case_tour.tooltip_text)
	_verifier(textes[0].is_empty(), "La fiche de la tour choisie est déjà dans le panneau")
	_verifier(textes[1] == "Dégâts 40 · portée 2,5 · 450\u00a0PV", "Chiffres de la tour : %s" % textes[1])
	_verifier(textes[2] == "Il te manque 100 or", "Seul l’or manquant est donné : %s" % textes[2])
	_verifier(textes[3] == "Se débloque à la vague 10", "Vague de déblocage : %s" % textes[3])
	barre.select_slot(1)
	_verifier(barre.get_child(1).tooltip_text.is_empty() and not barre.get_child(0).tooltip_text.is_empty(),
		"L’infobulle suit le choix de la tour")
	barre.free()


func _verifier_envois() -> void:
	# Type générique : la barre dépend d’autoloads, absents à la compilation.
	var envois: Control = load("res://game/multi/SendBar.gd").new()
	root.add_child(envois)
	envois.busy = false
	envois.gold = 20
	var specs: Array[SendSpecDto] = SendSpecDto.list_from([
		{"type": "GOBLIN", "cost": 20, "income": 2}, {"type": "ORC", "cost": 50, "income": 5}])
	envois.setup(specs, load("res://visuals/visual_catalog.tres"))
	_verifier(envois.get_child(0).tooltip_text == "Revenu +2 par vague", "Effet de l’envoi")
	_verifier(envois.get_child(1).tooltip_text == "Il te manque 30 or", "Or manquant pour l’envoi")
	envois.free()


func _verifier_survol() -> void:
	_verifier(float(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec")) > 1000,
		"L’infobulle du moteur ne double pas celle du jeu")
	var infobulles: CanvasLayer = root.get_node("Infobulles")
	var bouton: Button = Button.new()
	bouton.position = Vector2(100, 100)
	bouton.size = Vector2(60, 30)
	bouton.tooltip_text = "Couper le son"
	root.add_child(bouton)
	await process_frame
	infobulles.montrer(bouton)
	_verifier(infobulles.visible and infobulles.texte() == "Couper le son", "Le texte de l’élément est affiché")
	_verifier(infobulles.cadre().size.y < 34, "Une ligne reste petite : %s" % infobulles.cadre().size)
	_verifier(infobulles.cadre().mouse_filter == Control.MOUSE_FILTER_IGNORE, "Les clics traversent l’infobulle")
	bouton.queue_free()


## Un écran peut s’ouvrir sans que la souris bouge, à la fin d’une vague par exemple.
func _verifier_voile() -> void:
	var infobulles: CanvasLayer = root.get_node("Infobulles")
	var bouton: Button = Button.new()
	root.add_child(bouton)
	var voile: ColorRect = ColorRect.new()
	voile.add_to_group(&"voile")
	root.add_child(voile)
	_verifier(infobulles._est_recouvert(bouton), "Une fenêtre ouverte retire l’infobulle du plateau")
	var commande: Button = Button.new()
	voile.add_child(commande)
	_verifier(not infobulles._est_recouvert(commande), "Ses propres boutons gardent la leur")
	voile.hide()
	_verifier(not infobulles._est_recouvert(bouton), "L’infobulle revient une fois la fenêtre fermée")
	voile.queue_free()
	bouton.queue_free()

