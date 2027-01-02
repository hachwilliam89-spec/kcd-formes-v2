extends SceneTree
## Donne au peintre (peindre-terrain.mjs) la forme exacte du terrain de chaque duché, sur sa
## carte de jeu puis sur le plateau de l’écran de choix.
## Usage : godot --headless --path client-godot --script <ce fichier> -- <dossier de sortie>


func _initialize() -> void:
	var sortie: String = OS.get_cmdline_user_args()[0]
	for nom: String in ["autumn", "spring", "desert", "fourche"]:
		var decor: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PlateauHd.DECOR % nom))
		var disposition: MapLayoutDto = MapLayoutDto.from_variant(decor["disposition"])
		OrnementsHd.completer(disposition, decor["motifs"])
		var terrain: TerrainHd = ReliefHd.terrain_de(disposition, decor["motifs"])
		var alcoves: Array = []
		for z: int in disposition.height:
			for x: int in range(-8, disposition.width + 8):
				if not disposition.contains(Vector2i(x, z)) and terrain.alcove(x, z):
					alcoves.append([x, z])
		var entete: Dictionary = {
			"origine": [terrain.origine.x, terrain.origine.y], "cotes": [terrain.cotes.x, terrain.cotes.y],
			"finesse": TerrainHd.FINESSE, "etages": terrain.champs.size(),
			"chute": [terrain.chute.x, terrain.chute.y] if terrain.chute.is_finite() else null,
			"alcoves": alcoves, "motifs": decor["motifs"],
		}
		_ecrire(sortie, nom, entete, terrain)
	for duche: int in TerrainDuches.SAISONS.size():
		_decrire_plateau(sortie, duche)
	quit()


func _decrire_plateau(sortie: String, duche: int) -> void:
	var saison: String = TerrainDuches.SAISONS[duche]
	var relief: ReliefDuche = TerrainDuches.relief(duche)
	var motifs: Array = []
	for motif: Array in PeuplementDuches.DECOR[saison]:
		motifs.append({"kind": motif[0], "x": motif[1], "y": motif[2]})
	for arbre: Vector2 in PeuplementDuches.new(duche).arbres:
		motifs.append({"kind": "tree", "x": arbre.x, "y": arbre.y})
	var axe: Array = []
	for etape: int in TroupesDuches.ETAPES.size() - 1:
		var depart: Vector2 = TroupesDuches.ETAPES[etape]
		var arrivee: Vector2 = TroupesDuches.ETAPES[etape + 1]
		for pas: int in ceili(depart.distance_to(arrivee)) + 1:
			var point: Vector2 = depart.move_toward(arrivee, pas)
			axe.append({"x": point.x - 0.5, "y": point.y - 0.5})
	_ecrire(sortie, "plateau-" + saison, {
		"origine": [0, 0], "cotes": [relief.cotes.x, relief.cotes.y], "finesse": ReliefDuche.FINESSE,
		"etages": relief.champs.size(), "chute": null, "motifs": motifs,
		"disposition": {"buildableCells": [], "corridorCells": [], "waterCells": [], "lanePaths": [axe]},
		"medaillons": [{"x": 3, "y": 9, "part": 0.8}, {"x": 11, "y": 9, "part": 0.8}, {"x": 11, "y": 13, "part": 0.8}],
	}, relief)


func _ecrire(sortie: String, nom: String, entete: Dictionary, terrain: CouchesTerrain) -> void:
	FileAccess.open("%s/%s.json" % [sortie, nom], FileAccess.WRITE).store_string(JSON.stringify(entete))
	var fichier: FileAccess = FileAccess.open("%s/%s.bin" % [sortie, nom], FileAccess.WRITE)
	for champ: PackedFloat32Array in terrain.champs:
		fichier.store_buffer(champ.to_byte_array())
	fichier.close()
