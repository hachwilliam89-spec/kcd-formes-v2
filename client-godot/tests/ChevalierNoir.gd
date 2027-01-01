extends SceneTree
## Lévitation du Chevalier noir, selon levitation (siege.ts) et hoverKnight (GameScene.ts).

const PERIODE: float = 1.76

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	MouvementReduit.actif = false
	_verifier_mouvement()
	_verifier_decalage()
	_verifier_particules()
	_verifier_mouvement_reduit()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _verifier_mouvement() -> void:
	_verifier(is_equal_approx(LevitationChevalier.hauteur(0), 12), "La hauteur moyenne est de 12 pixels")
	_verifier(is_equal_approx(LevitationChevalier.hauteur(PERIODE / 4), 16), "Le chevalier monte à 16 pixels")
	_verifier(is_equal_approx(LevitationChevalier.hauteur(PERIODE * 3 / 4), 8), "Il redescend à 8 pixels")
	_verifier(is_equal_approx(LevitationChevalier.echelle_ombre(PERIODE / 4), 0.81), "L’ombre rétrécit quand il monte")
	_verifier(is_equal_approx(LevitationChevalier.echelle_ombre(PERIODE * 3 / 4), 1.19), "L’ombre grandit quand il descend")


func _verifier_decalage() -> void:
	var instants: Dictionary = {}
	for i: int in 20:
		var instant: float = LevitationChevalier.instant(5, "ennemi-%d" % i)
		_verifier(instant >= 5 and instant < 5 + PERIODE, "Le décalage tient dans une période")
		instants[snappedf(instant, 0.05)] = true
	_verifier(instants.size() > 10, "Les chevaliers d’une même vague ne montent pas ensemble")
	_verifier(LevitationChevalier.instant(5, "a") == LevitationChevalier.instant(5, "a"), "Un chevalier garde son décalage")


func _verifier_particules() -> void:
	var depart: Array[Vector2] = LevitationChevalier.orbites(0)
	_verifier(depart.size() == 6, "Six particules tournent autour du chevalier")
	_verifier(depart[0].is_equal_approx(Vector2(14, 0)), "Leur orbite s’étend à 14 pixels")
	_verifier(not LevitationChevalier.orbites(0.5)[0].is_equal_approx(depart[0]), "Les particules tournent")


func _verifier_mouvement_reduit() -> void:
	MouvementReduit.actif = true
	_verifier(LevitationChevalier.instant(7, "a") == 0.0, "Le mouvement réduit fige chevalier, ombre et particules")
	MouvementReduit.actif = false
