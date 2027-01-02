extends SceneTree
## Donne au peintre (peindre-terrain.mjs) la forme exacte du terrain de chaque duché.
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
		FileAccess.open("%s/%s.json" % [sortie, nom], FileAccess.WRITE).store_string(JSON.stringify(entete))
		var fichier: FileAccess = FileAccess.open("%s/%s.bin" % [sortie, nom], FileAccess.WRITE)
		for champ: PackedFloat32Array in terrain.champs:
			fichier.store_buffer(champ.to_byte_array())
		fichier.close()
	quit()
