extends SceneTree
## Le décor animé de la 2D HD reste un décor : rien ne pousse sur un emplacement de tour,
## la météo suit les cases du serveur et le mouvement réduit fige tout.

const CARTES: Array[String] = ["desert", "spring", "autumn", "fourche"]

var erreurs: int = 0
var _carte: MapView
var _bataille: Node
var _saison: Node


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var scene: Node = load("res://game/Game.tscn").instantiate()
	_carte = scene.get_node("%MapView")
	_bataille = scene.get_node("%BattleView")
	_saison = scene.get_node("%SeasonView")
	var lecteur: TickPlayer = scene.get_node("%TickPlayer")
	_carte.get_parent().remove_child(_carte)
	scene.remove_child(lecteur)
	scene.free()
	root.add_child(lecteur)
	root.add_child(_carte)
	_bataille.call("bind", lecteur)
	for nom: String in CARTES:
		_verifier_la_vegetation(_ouvrir(nom), nom)
	await _verifier_la_crue()
	await _verifier_la_boue()
	_verifier_le_mouvement_reduit()
	_carte.free()
	lecteur.free()
	quit(1 if erreurs else 0)


func _ouvrir(nom: String) -> MapLayoutDto:
	var fichier: String = "res://visuals/hd2d/%s/decor.json" % nom
	var disposition: MapLayoutDto = MapLayoutDto.from_variant(JSON.parse_string(FileAccess.get_file_as_string(fichier))["disposition"])
	_carte.show_layout(disposition)
	_bataille.setup(disposition, null)
	_saison.setup(disposition, _bataille)
	return disposition


func _verifier_la_vegetation(disposition: MapLayoutDto, nom: String) -> void:
	var ornements: Node = _carte.plateau.relief.get_node_or_null("Ornements")
	_exiger(ornements != null and ornements.get_child_count() >= 3, "%s : décor saisonnier en relief" % nom)
	if ornements != null:
		for motif: Node3D in ornements.get_children():
			var case := Vector2i(floori(motif.position.x), floori(motif.position.z))
			_exiger(not disposition.is_corridor(case) and not disposition.is_buildable(case)
				and not disposition.is_water(case) and not disposition.is_bank(case), "Décor hors jeu en %s" % case)
	_carte.plateau.relief._process(0.0)
	var promeneurs: Node = _carte.plateau.relief.get_node_or_null("Promeneurs")
	var animal: String = {"spring": "Oie", "desert": "Dromadaire", "autumn": "Renard", "fourche": "Renne"}[nom]
	_exiger(promeneurs != null and promeneurs.has_node(animal) and promeneurs.has_node("Habitant"),
		"%s : animal local et habitant sur le bord" % nom)
	if promeneurs != null:
		_exiger(promeneurs.get_child_count() >= 12, "%s : un duché peuplé, pas seulement gardé" % nom)
		for promeneur: Node3D in promeneurs.get_children():
			var depart := Vector2(promeneur.position.x, promeneur.position.z)
			var arrivee: Vector2 = promeneur.get_meta("arrivee", depart)
			for pas: int in 11:
				var case := Vector2i(depart.lerp(arrivee, pas / 10.0).floor())
				_exiger(not disposition.is_buildable(case) and not disposition.is_corridor(case)
					and not disposition.is_water(case) and not disposition.is_bank(case),
					"%s : %s marche sur la case de jeu %s" % [nom, promeneur.name, case])
	var vestiges: int = 0
	for motif: Node in _carte.plateau.relief.get_children():
		if motif.name.begins_with("Vestige"):
			vestiges += 1
			var case := Vector2i(floori(motif.position.x), floori(motif.position.z))
			_exiger(not disposition.contains(case), "Les vestiges restent hors de la grille")
	_exiger(vestiges >= 2, "%s : traces de l’ancienne route royale" % nom)
	var portails: int = 0
	var echoppes: int = 0
	var maisons: int = 0
	var pagodes: int = 0
	for batiment: Node in _carte.plateau.relief.get_children():
		if not batiment is PlancheHd:
			continue
		if batiment.position.x < 0:
			_exiger(batiment.region_rect.position.x >= 0 and batiment.region_rect.position.y >= 0,
				"%s : les animations du flanc gauche sont visibles dès la première image" % nom)
		if batiment.texture.resource_path.ends_with("/portail.png"):
			portails += 1
			var recul: float = maxf(-batiment.position.x, batiment.position.x - disposition.width)
			_exiger(recul >= 1.4 and recul < ReliefHd.PROLONGEMENT - 1.0, "L’arche occupe le renfoncement extérieur")
			var origine := Vector2i(floori(batiment.position.x), floori(batiment.position.z))
			_exiger(_carte.plateau.relief.hauteur(origine.x, origine.y + 2) <= CadreHd.HAUTEUR_TERRASSE,
				"Le premier talus devant l’arche reste bas")
			for z: int in range(origine.y - 1, origine.y + 2):
				_exiger(is_zero_approx(_carte.plateau.relief.hauteur(origine.x, z)), "Les talus laissent le socle du portail dégagé")
			var sens: float = 1.0 if batiment.position.x < 0 else -1.0
			_exiger(batiment.basis.z.x * sens > 0.4 and batiment.basis.z.z > 0.6,
				"%s : portail tourné de trois quarts vers le chemin" % nom)
			_exiger(batiment.position.x < 0 or batiment.position.x > disposition.width,
				"%s : le portail laisse la première case libre" % nom)
		if batiment.position.x > disposition.width and batiment.position.z >= disposition.castle.y - 1:
			if batiment.name.begins_with("Echoppe"):
				echoppes += 1
			if batiment.name.begins_with("Maison"):
				maisons += 1
			if batiment.name == "Pagode":
				pagodes += 1
	_exiger(portails == disposition.spawns.size(), "Un portail par entrée")
	if nom == "desert":
		_exiger(echoppes >= 2, "Les marchands de Solkar bordent la place derrière le palais")
		_exiger(PalaisHd.milieu(disposition) >= disposition.castle.x + 0.5, "Palais de Solkar en retrait")
	if nom == "autumn":
		_exiger(maisons >= 2, "Les maisons d’Akagane occupent le replat juste derrière le palais")
		_exiger(pagodes == 1, "La pagode domine le village")
	if nom == "spring":
		var hameaux: Dictionary = {}
		var porteurs: int = 0
		for motif: Node in _carte.plateau.relief.get_children():
			if motif.name.begins_with("Manoir"):
				hameaux[motif.position.x < 0] = true
			if motif.name.begins_with("Porteur"):
				porteurs += 1
				_exiger(motif.position.x < 0 or motif.position.x > disposition.width, "Les porteurs restent hors du combat")
		_exiger(hameaux.size() == 2 and porteurs >= 4, "Deux hameaux habités sur les terrasses de Valfleur")
	var flancs: Dictionary = {}
	# Le moteur sans affichage ne restitue pas les matrices des MultiMesh.
	for bloc: Dictionary in _carte.plateau.relief._poutres:
		var pied: Vector3 = bloc.place.origin
		if pied.x < 0 or pied.x > disposition.width:
			flancs[pied.x < 0] = true
			var bord: int = 0 if pied.x < 0 else disposition.width - 1
			_exiger(not disposition.is_corridor(Vector2i(bord, floori(pied.z))), "Le chemin reste ouvert au bord du plateau")
	_exiger(flancs.size() == 2, "%s : les deux flancs portent des rochers" % nom)
	var plantes: int = 0
	for groupe: Node in _noeud("VegetationHd").get_children():
		var lot: MultiMesh = (groupe as MultiMeshInstance3D).multimesh
		plantes += lot.instance_count
		for i: int in lot.instance_count:
			var pied: Vector3 = lot.get_instance_transform(i).origin
			var case: Vector2i = Vector2i(floori(pied.x), floori(pied.z))
			_exiger(not disposition.is_buildable(case) and not disposition.is_water(case),
				"%s : aucune plante sur l’emplacement %s" % [nom, case])
			if disposition.is_corridor(case):
				_exiger(not disposition.is_corridor(case + Vector2i.UP) and pied.z - case.y < 0.2,
					"%s : sur la voie, l’herbe reste au pied de la paroi" % nom)
	_exiger(plantes > 40, "%s : le décor est végétalisé" % nom)


func _verifier_la_crue() -> void:
	var disposition: MapLayoutDto = _ouvrir("spring")
	var noyees: Array = disposition.bank_cells.filter(func(case: Vector2i) -> bool: return case.y == 5)
	_saison.render(TerrainSnapshotDto.from_variant({"flooded": true, "flood": _en_json(noyees)}))
	_exiger(_cases_du_masque("Crue", "masque") == _tri(noyees), "La crue couvre les berges du snapshot, pas le lac")
	await _attendre("Crue", "montee", 1.0)
	var lac: Node3D = _carte.plateau.relief.get_node_or_null("Lac")
	_exiger(lac != null and is_equal_approx(lac.position.y + CadreHd.HAUTEUR_EAU,
		CadreHd.HAUTEUR_TERRASSE + IntemperiesHd.LEVEE), "Le lac rejoint la surface des berges")
	_exiger(lac != null and lac.get_child_count() >= 4, "Les barques et les canards montent avec l’eau")
	_saison.render(null, null)
	await _attendre("Crue", "montee", 0.0)
	_exiger(lac != null and is_zero_approx(lac.position.y), "Le lac retrouve son lit après la crue")


func _verifier_la_boue() -> void:
	_ouvrir("autumn")
	# Deux flaques voisines dessinent un coude, le creux doit rester libre.
	var premiere: Array = [Vector2i(13, 4), Vector2i(14, 4), Vector2i(14, 5)]
	var suivante: Array = [Vector2i(8, 5), Vector2i(9, 5)]
	_saison.render(TerrainSnapshotDto.from_variant({"mud": _en_json(premiere)}))
	_exiger(_cases_du_masque("Boue", "masque") == _tri(premiere), "La boue laisse libre le creux du coude")
	_exiger(_valeur("Boue", "passage") == 1.0, "À l’arrivée dans la partie, la boue est déjà formée")
	_saison.render(TerrainSnapshotDto.from_variant({"mud": _en_json(suivante)}))
	_exiger(_cases_du_masque("Boue", "masque_precedent") == _tri(premiere), "L’ancienne boue s’efface sur ses propres cases")
	await _attendre("Boue", "passage", 1.0)


func _verifier_le_mouvement_reduit() -> void:
	_ouvrir("fourche")
	_exiger(_noeud("SoufflesHd").get_child_count() > 0, "Les cheminées fument")
	MouvementReduit.actif = true
	var souffles: SoufflesHd = SoufflesHd.new()
	souffles.installer(_carte.plateau.relief, [{"kind": "chalet", "x": 3.0, "y": 3.0}], Color.WHITE)
	_exiger(souffles.get_child_count() == 0, "Le mouvement réduit éteint la fumée")
	_exiger(NatureHd.matiere(IntemperiesHd.NUANCEUR_BOUE).get_shader_parameter("allure") == 0.0, "Le mouvement réduit fige l’eau et la boue")
	souffles.free()
	MouvementReduit.actif = false


func _noeud(classe: String) -> Node:
	for noeud: Node in _carte.plateau.get_children():
		if noeud.get_script() != null and (noeud.get_script() as Script).get_global_name() == classe:
			return noeud
	return null


func _valeur(couche: String, nom: String) -> Variant:
	var volume: MeshInstance3D = _carte.plateau.intemperies.get_node(couche)
	return (volume.material_override as ShaderMaterial).get_shader_parameter(nom)


func _cases_du_masque(couche: String, nom: String) -> Array:
	var masque: Image = (_valeur(couche, nom) as ImageTexture).get_image()
	var cases: Array = []
	for y: int in masque.get_height():
		for x: int in masque.get_width():
			if masque.get_pixel(x, y).r > 0.5:
				cases.append(Vector2i(x, y))
	return _tri(cases)


func _attendre(couche: String, nom: String, but: float) -> void:
	var fin: int = Time.get_ticks_msec() + 6000
	while not is_equal_approx(float(_valeur(couche, nom)), but) and Time.get_ticks_msec() < fin:
		await process_frame
	_exiger(is_equal_approx(float(_valeur(couche, nom)), but), "%s : %s atteint %.0f" % [couche, nom, but])


func _tri(cases: Array) -> Array:
	var triees: Array = cases.duplicate()
	triees.sort()
	return triees


func _en_json(cases: Array) -> Array:
	return cases.map(func(case: Vector2i) -> Dictionary: return {"x": case.x, "y": case.y})


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1
