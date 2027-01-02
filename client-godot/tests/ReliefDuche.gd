extends SceneTree
## Relief de l’écran de choix : la route reste plane, les duchés voisins se rejoignent sous
## les rivières et tout ce qui se dresse a les pieds au sec.

## Au-delà, l’écran de choix ralentit les cartes graphiques modestes.
const TRIANGLES_MAX: int = 9000

var _erreurs: int = 0


func _initialize() -> void:
	for duche: int in TerrainDuches.SAISONS.size():
		_verifier_route(duche)
		_verifier_volumes(duche)
		_verifier_peuplement(duche)
		if duche > 0:
			_verifier_couture(duche)
	print("OK ReliefDuche" if _erreurs == 0 else "Échec ReliefDuche")
	quit(1 if _erreurs else 0)


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1


func _verifier_route(duche: int) -> void:
	for etape: int in TroupesDuches.ETAPES.size() - 1:
		for pas: int in 11:
			var point: Vector2 = TroupesDuches.ETAPES[etape].lerp(TroupesDuches.ETAPES[etape + 1], pas / 10.0)
			for ecart: float in [-0.3, 0.55]:
				_attendre(is_zero_approx(TerrainDuches.hauteur_sous(duche, point + Vector2(0, ecart))),
					"La troupe marche à plat au duché %d, en %s" % [duche, point])


func _verifier_volumes(duche: int) -> void:
	var relief: ReliefDuche = TerrainDuches.relief(duche)
	for colonne: int in relief.cotes.x:
		if relief.champs[0][(relief.cotes.y - 1) * relief.cotes.x + colonne] > 0.0:
			_attendre(false, "La falaise avant du duché %d a une fente, colonne %d" % [duche, colonne])
			break
	var volumes: Array[Mesh] = TerrainDuches.construire(duche)
	_attendre(volumes.size() == 2, "Un duché a des replats et des parois")
	var triangles: int = (volumes[0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_attendre(triangles < TRIANGLES_MAX, "Les replats du duché %d restent légers : %d triangles" % [duche, triangles])
	var boite: AABB = volumes[0].get_aabb()
	_attendre(boite.end.y > 3.0, "Le fond du duché %d s’élève" % duche)
	_attendre(boite.end.x <= TerrainDuches.LARGEUR and boite.end.z <= TerrainDuches.LONGUEUR, "Le duché %d reste chez lui" % duche)


func _verifier_couture(duche: int) -> void:
	var gauche: ReliefDuche = TerrainDuches.relief(duche - 1)
	var droite: ReliefDuche = TerrainDuches.relief(duche)
	for etage: int in gauche.etages.size():
		for rangee: int in gauche.cotes.y:
			var fin: float = gauche.champs[etage][rangee * gauche.cotes.x + gauche.cotes.x - 1]
			var debut: float = droite.champs[etage][rangee * droite.cotes.x]
			if absf(fin - debut) > 0.02:
				_attendre(false, "Duchés %d et %d décalés à l’étage %d, rangée %d : %.2f et %.2f" % [duche - 1, duche, etage, rangee, fin, debut])
				return


func _verifier_peuplement(duche: int) -> void:
	var saison: String = TerrainDuches.SAISONS[duche]
	var places: Array = PeuplementDuches.DECOR[saison].duplicate()
	for tour: Vector3i in PeuplementDuches.TOURS:
		places.append(["tour", tour.x / 10.0, tour.y / 10.0])
	for motif: Array in places:
		var point: Vector2 = Vector2(float(motif[1]), float(motif[2]))
		_attendre(TerrainDuches.hauteur_sous(duche, point) >= 0.0, "%s de %s est dans l’eau" % [motif[0], saison])
	var peuplement: PeuplementDuches = PeuplementDuches.new(duche)
	_attendre(peuplement.arbres.size() >= 20, "%s est boisé" % saison)
	for arbre: Vector2 in peuplement.arbres:
		_attendre(TerrainDuches.hauteur_sous(duche, arbre) > 0.0, "Un arbre de %s pousse sur la route ou dans l’eau" % saison)
