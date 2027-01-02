extends SceneTree
## HUD de la coop et du versus avec un état complet : rien ne déborde ni ne se chevauche du
## téléphone au très grand écran, et le score, les envois et la discussion disent vrai.

const FENETRES: Array[Vector2] = [Vector2(1024, 640), Vector2(1100, 665), Vector2(1280, 720), Vector2(1440, 810), Vector2(1920, 1080),
	Vector2(2560, 1440), Vector2(3440, 1440), Vector2(854, 480), Vector2(844, 390), Vector2(390, 844)]
const PANNEAUX: Array[String] = ["%Entete", "%MapArea", "%Defenses", "%Pied", "%Gauche", "%SendBox", "%Plus"]
const NOM_LONG: String = "SeigneurDesMontagnes"
const CORPS_LISIBLE: int = 9
## Bordure dorée d’une case d’envoi, que le revenu ne doit pas toucher.
const BORD_ENVOI: float = 6

var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.get_node("Sound").muted = true
	for mode: String in ["Coop", "Versus"]:
		var partie: Control = load("res://game/multi/%s.tscn" % mode).instantiate()
		partie.set_script(load("res://tests/doublures/PartieBonus.gd"))
		root.add_child(partie)
		_remplir(partie, mode)
		for gardien: bool in [false, true]:
			partie.get_node("%Gardien").actualiser(_ennemis(gardien))
			for fenetre: Vector2 in FENETRES:
				partie.get_node("Layout").adapter_format(fenetre)
				for image: int in 3:
					await process_frame
				_verifier_disposition(partie, "%s en %s%s" % [mode, fenetre, " avec gardien" if gardien else ""])
		_verifier_gardien(partie, mode)
		if mode == "Versus":
			_verifier_envois(partie)
		_verifier_discussion(partie)
		partie.queue_free()
		await process_frame
	_verifier_compte_de_l_or()
	quit(1 if _echecs else 0)


func _remplir(partie: Control, mode: String) -> void:
	var catalogue: VisualCatalog = partie._battle.catalog
	partie._preparer_defenses(TowerSpecDto.list_from(["ARCHER", "MAGE", "CATAPULT", "BALLISTA", "WALL"].map(
		func(type: String) -> Dictionary: return {"type": type, "cost": 150, "levels": [{"level": 1, "maxHp": 450}]})))
	partie._tower_bar.illustrer(Fortifications.new(), catalogue)
	partie.get_node("%Entete").show_state(12345, 20, 100, 42)
	partie.get_node("%Pied").presenter(catalogue, "desert", null)
	partie._actualiser_bonus(3, BonusOptionDto.list_from([{"type": "GOLD_INJECTION"}, {"type": "CASTLE_REPAIR"}, {"type": "TOWER_REPAIR"}]))
	if mode == "Coop":
		partie._match = MatchStateDto.from_variant({"id": "essai", "status": "RUNNING", "mode": "COOP", "players": [
			{"playerId": "a", "username": NOM_LONG, "connected": true}, {"playerId": "b", "username": NOM_LONG, "connected": false}]})
		partie.get_node("%Pied").equiper(partie._match.players, "a")
		return
	var vue: VersusViewDto = VersusViewDto.from_variant({"status": "RUNNING", "score": 1206, "income": 340,
		"board": {"tick": 1, "castleHp": 20, "castleMaxHp": 100},
		"opponent": {"username": NOM_LONG, "wave": 42, "castleHp": 75, "castleMaxHp": 100, "score": 1186,
			"towers": [{"type": "MAGE", "x": 2, "y": 2}, {"type": "ARCHER", "x": 3, "y": 2}, {"type": "MAGE", "x": 4, "y": 2}]}})
	partie.get_node("%Entete").revenu(vue.income)
	partie.get_node("%Pied").marquer(NOM_LONG, vue)
	partie.get_node("%Adversaire").presenter(catalogue, Fortifications.new(), MapLayoutDto.from_variant({"id": "essai", "width": 20, "height": 16}), null)
	partie.get_node("%Adversaire").montrer(vue.opponent)
	_exiger(partie.get_node("%PvAdverse").text == "75 / 100", "Les PV adverses sont ceux du serveur")
	_exiger(partie.get_node("%Legende").get_child(1).text.contains("×1") and partie.get_node("%Legende").get_child(3).text.contains("×2"),
		"La légende compte les tours, toujours dans le même ordre")
	partie.get_node("%SendBar").setup(SendSpecDto.list_from(["GOBLIN", "ORC", "TROLL", "SAPEUR", "DARK_KNIGHT", "CHARIOT", "BOSS_WARLORD"].map(
		func(type: String) -> Dictionary: return {"type": type, "cost": 850, "income": 20})), catalogue)


func _verifier_disposition(partie: Control, contexte: String) -> void:
	var grille: Control = partie.get_node("Layout")
	var ecran: Rect2 = Rect2(Vector2.ZERO, grille.size)
	var places: Dictionary[String, Rect2] = {}
	for nom: String in PANNEAUX:
		var panneau: Control = partie.get_node_or_null(nom)
		if panneau == null or not panneau.visible:
			continue
		var place: Rect2 = panneau.get_rect()
		_exiger(ecran.encloses(place), "%s : %s sort de la fenêtre (%s)" % [contexte, nom, place])
		_exiger(panneau.get_combined_minimum_size().x <= panneau.get_meta("dimensions").x + 0.5
			and panneau.get_combined_minimum_size().y <= panneau.get_meta("dimensions").y + 0.5,
			"%s : le contenu de %s demande %s pour %s" % [contexte, nom, panneau.get_combined_minimum_size(), panneau.get_meta("dimensions")])
		for autre: String in places:
			_exiger(not places[autre].intersects(place), "%s : %s chevauche %s" % [contexte, nom, autre])
		places[nom] = place
	for case_tour: Control in partie._tower_bar.get_children():
		var titre: Label = case_tour.get("_titre")
		_exiger(titre.get_theme_font_size(&"font_size") >= CORPS_LISIBLE, "%s : %s illisible" % [contexte, titre.text])
	if partie.has_node("%SendBar"):
		for case_envoi: Control in partie.get_node("%SendBar").get_children():
			var revenu: Control = case_envoi.find_child("Revenu", true, false)
			_exiger(revenu.get_global_rect().end.x <= case_envoi.get_global_rect().end.x - BORD_ENVOI * case_envoi.get_global_transform().get_scale().x,
				"%s : le revenu de %s est coupé (fin %s, case %s)" % [contexte, case_envoi.accessibility_name, revenu.get_global_rect().end.x, case_envoi.get_global_rect().end.x])
	_exiger(partie.get_node("%Entete")._tresor.get_global_rect().end.x <= partie.get_node("%Entete")._commandes.get_global_rect().position.x + 1
		or partie.get_node("%Entete")._ligne.vertical, "%s : l'or touche les commandes" % contexte)


func _verifier_gardien(partie: Control, mode: String) -> void:
	var pied: Control = partie.get_node("%Pied")
	_exiger(not pied._score.visible and not pied._equipe.visible, "%s : le gardien prend la place du score" % mode)
	partie.get_node("%Gardien").actualiser(_ennemis(false))
	_exiger(pied._score.visible == (mode == "Versus") and pied._equipe.visible == (mode == "Coop"), "%s : le score revient après le gardien" % mode)


func _verifier_envois(partie: Control) -> void:
	var envois: Control = partie.get_node("%SendBar")
	envois.busy = false
	envois.gold = 849
	envois.refresh()
	var case_envoi: Button = envois.get_child(0)
	_exiger(case_envoi.disabled and case_envoi.find_child("Montant", true, false).modulate != Color.WHITE, "Un envoi trop cher se voit au prix")
	envois.gold = 850
	envois.refresh()
	_exiger(not case_envoi.disabled and case_envoi.find_child("Montant", true, false).modulate == Color.WHITE, "Un envoi payable s'allume")
	_exiger(case_envoi.find_child("Revenu", true, false).text == "+20", "Le revenu gagné est écrit sur la case")


func _verifier_discussion(partie: Control) -> void:
	var discussion: Control = partie.get_node("%Chat")
	discussion.preference = "user://essai_hud_%d" % Time.get_ticks_usec()
	discussion.add_message(ChatMessageDto.from_variant({"senderId": "ami", "username": "Ada", "text": "[b]Au nord"}), false)
	discussion.commencer("COOP")
	discussion.suivant.pressed.emit()
	var lignes: PackedStringArray = discussion.transcription().split("\n")
	_exiger(lignes.has("Ada") and lignes.has("[b]Au nord"), "Le message s'affiche tel quel")
	_exiger(discussion.transcription().count("Héraut") == 1, "Un seul conseil à la fois")
	discussion.clear_messages()
	_exiger(discussion._vide.visible, "Une discussion vide invite à écrire")


## L'or affiché rejoint toujours l'or reçu, même quand les animations sont réduites.
func _verifier_compte_de_l_or() -> void:
	var bandeau: Control = load("res://game/multi/BandeauMulti.gd").new()
	root.add_child(bandeau)
	bandeau.construire(load("res://visuals/visual_catalog.tres"), "Coop", "Essai")
	bandeau.show_state(500, 100, 100, 1)
	_exiger(bandeau._gold.text == "500", "Le premier état s'affiche sans compter")
	bandeau.show_state(350, 100, 100, 1)
	bandeau._compte.custom_step(1)
	_exiger(bandeau._gold.text == "350", "Le compte s'arrête sur l'or du serveur")
	bandeau.queue_free()


func _ennemis(gardien: bool) -> Array[EnemyStateDto]:
	var ennemis: Array[EnemyStateDto] = []
	if gardien:
		var chef: EnemyStateDto = EnemyStateDto.new()
		chef.type = "BOSS_WARLORD"
		chef.hp = 1840
		chef.max_hp = 2600
		ennemis.append(chef)
	return ennemis


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
