extends SceneTree
## Chronologie des effets visibles, indépendante du calcul des dégâts.

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	for niveau: int in [1, 2, 3]:
		var attendu: Color = [Color("8feaff"), Color("52afff"), Color("e7a6ff")][niveau - 1]
		_verifier(EffetsTir.teinte_magique(niveau) == attendu, "Teinte du mage au niveau %d" % niveau)
	_verifier_salve()
	_verifier_artillerie()
	_verifier_promotion()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _verifier_salve() -> void:
	var vue: Variant = load("res://game/battle/BattleView.gd").new()
	vue.catalog = load("res://visuals/visual_catalog.tres")
	vue.play_sounds = false
	var tours: Array[TowerDto] = []
	var tirs: Array = []
	for type: String in ["ARCHER", "BALLISTA", "CATAPULT", "MAGE"]:
		var degats: String = "DIRECT"
		if type == "CATAPULT":
			degats = "SPLASH"
		if type == "MAGE":
			degats = "CONTINUOUS"
		tours.append(TowerDto.from_variant({"id": type, "type": type, "damageType": degats, "level": 3}))
		tirs.append({"towerId": type, "enemyId": "cible"})
	vue.show_towers(tours)
	tirs.append(tirs[2])
	var tick := TickDto.from_variant({"tick": 1, "damageEvents": tirs, "enemies": [{"id": "cible", "x": 4, "y": 2}]})
	vue._play_effects(tick, {"cible": tick.enemies[0]})
	_verifier(vue._projectiles.size() == 3, "Une seule pierre malgré deux dégâts de zone")
	_verifier(vue._impacts.size() == 1 and vue._impacts[0].get("niveau") == 3, "Seul le mage touche immédiatement, à son niveau")
	vue._animate(0.091)
	_verifier(vue._projectiles.size() == 2, "La flèche arrive à 90 ms")
	vue._animate(0.02)
	_verifier(vue._projectiles.size() == 1, "Le carreau arrive à 110 ms")
	vue._animate(0.098)
	_verifier(vue._projectiles.size() == 1 and vue._rayons.is_empty(), "La pierre vole encore après le rayon")
	vue._animate(0.002)
	_verifier(vue._projectiles.is_empty() and vue._impacts.size() == 4, "La pierre explose à 210 ms")
	vue._animate(0.4395)
	_verifier(vue._impacts.is_empty(), "La fin de l’impact suit l’heure d’arrivée même entre deux images")

	vue.free()


func _verifier_promotion() -> void:
	var vue: Variant = load("res://game/battle/BattleView.gd").new()
	var tour := TowerDto.from_variant({"id": "mage", "type": "MAGE", "level": 2})
	var tours: Array[TowerDto] = [tour]
	vue.show_towers(tours)
	_verifier(not vue._tower_fx.mage.has("promotion"), "Aucun effet à la reprise")
	tour.level = 3
	vue.show_towers(tours)
	var lecteur := TickPlayer.new()
	vue.bind(lecteur)
	lecteur.play([TickDto.new()])
	lecteur.pause()
	vue._process(1.0)
	lecteur.reprendre()
	vue._process(0.5)
	vue.show_towers(tours)
	_verifier(vue._tower_fx.mage.has("promotion"), "La montée de niveau déclenche l’échafaudage")
	lecteur.free()
	vue._animate(0.36)
	_verifier(not vue._tower_fx.mage.has("promotion"), "Un état identique ne prolonge pas les 850 ms")
	vue.free()


func _verifier_artillerie() -> void:
	var combat := CombatHd.new()
	root.add_child(combat)
	for cible: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var angle: float = combat._angle_ecran(Vector3.ZERO, cible)
		var pointe: Vector3 = Vector3.UP.rotated(Vector3.BACK, angle)
		var direction := Vector3(cible.x, -cible.z, 0)
		_verifier(pointe.dot(direction) > 0.99, "Le trait pointe vers sa cible %s" % cible)
	var eclats: EclatsHd = combat._eclats
	eclats.tirer("CATAPULT", 2, Vector3.ZERO, Vector3.RIGHT * 4, 1.5)
	eclats.avancer(0.03)
	_verifier(eclats._lot.visible_instance_count == 0, "La pierre reste dans la cuillère pendant le début du geste")
	eclats.effacer()
	eclats.avancer(0.1)
	_verifier(eclats._lot.visible_instance_count > 0, "Le projectile est visible pendant le vol")
	eclats.avancer(0.081)
	_verifier(eclats._tirs.is_empty() and not eclats._cubes.is_empty(), "Impact sans décaler la fin des 210 ms")
	combat.free()
