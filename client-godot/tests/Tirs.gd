extends SceneTree
## Les durées de GameScene.launch et BattleFx.impact sont exprimées en secondes ici.

func _initialize() -> void:
	var durees: Dictionary = {"castle": 0.09, "ARCHER": 0.09, "BALLISTA": 0.11, "CATAPULT": 0.21}
	for type: String in durees:
		if not is_equal_approx(EffetsTir.duree_vol(type), durees[type]):
			push_error("Durée de vol incorrecte pour " + type)
			quit(1)
			return
	for type: String in ["heavy", "frost", "firearrow", "fireball", "explosion", "destroy", "bigboom"]:
		var duree: float = 0.44 if type in ["explosion", "destroy", "bigboom"] else 0.235
		if not is_equal_approx(EffetsTir.duree_impact(type), duree):
			push_error("Durée d’impact incorrecte pour " + type)
			quit(1)
			return
	quit(0)
