extends SceneTree
## Même visée et mêmes ondes pour le replay et le flux multijoueur.


func _initialize() -> void:
	# Les dépendances de la scène utilisent les autoloads, absents à la compilation de --script.
	_verifier.call_deferred()


func _verifier() -> void:
	var rayon: Dictionary = {"enemyId": "dragon", "type": "BOSS_WARLORD", "kind": "RAY",
		"x": 4.5, "y": 2, "tx": 1, "ty": 3, "radius": 0}
	var contact: Dictionary = rayon.merged({"kind": "CONTACT", "tx": 5}, true)
	var aura: Dictionary = rayon.merged({"kind": "AURA", "radius": 2.5}, true)
	var onde: Dictionary = rayon.merged({"kind": "BURST", "radius": 3}, true)
	var solo: TickDto = TickDto.from_variant({"tick": 7, "stunnedTowers": ["mur"],
		"towerDamageEvents": [{"trace": rayon}, {"trace": contact}, {"trace": onde},
			{"trace": onde.merged({"tx": 3}, true)}, {"trace": null}],
		"bossAbilityEvents": [{"aura": aura}]})
	var etat: MatchSnapshotDto = MatchSnapshotDto.from_variant({"tick": 7,
		"sieges": [contact, rayon, onde, onde.merged({"tx": 3}, true), aura, null]})
	var direct: TickDto = SnapshotFeed.new().to_tick(etat, [])
	if solo.tours_etourdies != ["mur"]:
		_echec("La tour étourdie n’est pas signalée")
		return
	for tick: TickDto in [solo, direct]:
		var visee: TraceSiege = tick.visees.get("dragon")
		if visee == null or visee.genre != "RAY" or visee.origine != Vector2(4.5, 2) or visee.cible != Vector2(1, 3):
			_echec("Le rayon doit garder la priorité sur le contact, même après destruction de la cible")
			return
		if tick.ondes.size() != 2 or tick.impacts.size() != 2 or tick.ondes[1].rayon != 2.5:
			_echec("Une onde par source et par genre, un impact par tour")
			return
		if tick.ondes[1].genre != "AURA" or tick.ondes[0].genre != "BURST":
			_echec("Les deux ondes ont des effets différents")
			return
	var dragon: DragonSolaire = DragonSolaire.new()
	var miroir: DragonSolaire = DragonSolaire.new()
	dragon.viser(Vector2(90, 12), false, 6, 0.875)
	miroir.viser(Vector2(-90, 12), true, 6, 0.875)
	if dragon.gueule != miroir.gueule or dragon.direction.x != -miroir.direction.x:
		_echec("La gueule et le départ du jet doivent suivre le même miroir")
		return
	var angle: float = dragon.angle
	dragon.viser(Vector2(-90, 12), false, 7, 0.875)
	if absf(angle_difference(angle, dragon.angle)) > 4 * DragonSolaire.PAS + 0.0001:
		_echec("Le cou ne doit pas sauter directement à la cible opposée")
		return
	var groupe: TickDto = TickDto.from_variant({"tick": 8, "enemies": [
		{"id": "a", "type": "BOSS_WARLORD", "hp": 10, "maxHp": 100},
		{"id": "b", "type": "BOSS_WARLORD", "hp": 90, "maxHp": 150},
		{"id": "c", "type": "ORC", "hp": 80, "maxHp": 80}]})
	var barre: Control = load("res://game/hud/BarreGardien.gd").new()
	barre.actualiser(groupe.enemies)
	var cumul: bool = barre.visible and is_equal_approx(barre.jauge.ratio, 0.4)
	var aucun_ennemi: Array[EnemyStateDto] = []
	barre.actualiser(aucun_ennemi)
	var masquee: bool = not barre.visible
	barre.free()
	if not cumul or not masquee:
		_echec("La jauge ne cumule que les gardiens présents et disparaît après leur départ")
		return
	quit(0)


func _echec(message: String) -> void:
	push_error(message)
	quit(1)
