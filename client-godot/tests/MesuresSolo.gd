extends SceneTree
## Compare les tailles du HUD solo à celles que Chrome calcule à partir de
## battle.css. La référence est produite par scripts/visual-export/verifier-hud.mjs.

## Les bords des panneaux sont posés au pixel entier pour garder des cadres nets :
## les arrondis s'ajoutent. Le reste suit exactement les `clamp()` du web.
const ECART_ZONE: float = 1.5
const ECART_MESURE: float = 0.05


func _initialize() -> void:
	var formats: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/mesures-solo.json"))
	assert(not formats.is_empty())
	var ecarts: PackedStringArray = []
	for format: Dictionary in formats:
		var fenetre: Vector2 = Vector2(format.taille[0], format.taille[1])
		ecarts.append_array(_comparer(fenetre, format.mesures))
	if not ecarts.is_empty():
		push_error("HUD solo différent du web :\n" + "\n".join(ecarts))
	_verifier_reduction()
	quit(1 if not ecarts.is_empty() else 0)


func _comparer(fenetre: Vector2, web: Dictionary) -> PackedStringArray:
	var ecarts: PackedStringArray = []
	var mesures: MesuresSolo = MesuresSolo.calculer(fenetre)
	for nom: String in web.zones:
		var attendue: Array = web.zones[nom]
		var zone: Rect2 = mesures.zones[nom]
		var reference: Rect2 = Rect2(attendue[0], attendue[1], attendue[2], attendue[3])
		if not _bords_proches(zone.position, reference.position) or not _bords_proches(zone.end, reference.end):
			ecarts.append("%s zone %s : %s au lieu de %s" % [fenetre, nom, zone, reference])
	for champ: String in web:
		# Une mesure absente correspond à un élément masqué à cette taille.
		if champ == "zones" or web[champ] == null:
			continue
		var obtenu: Variant = mesures.get(champ)
		assert(obtenu != null, champ)
		if absf(float(obtenu) - float(web[champ])) > ECART_MESURE:
			ecarts.append("%s %s : %s au lieu de %s" % [fenetre, champ, obtenu, web[champ]])
	return ecarts


func _bords_proches(obtenu: Vector2, attendu: Vector2) -> bool:
	var ecart: Vector2 = (obtenu - attendu).abs()
	return ecart.x <= ECART_ZONE and ecart.y <= ECART_ZONE


## En attendant le portrait et le paysage compact, une petite fenêtre montre la
## disposition de bureau réduite, aux mêmes proportions que la fenêtre.
func _verifier_reduction() -> void:
	assert(MesuresSolo.surface(Vector2(1440, 720)) == Vector2(1440, 720))
	for fenetre: Vector2 in [Vector2(854, 480), Vector2(390, 844), Vector2(844, 390)]:
		var surface: Vector2 = MesuresSolo.surface(fenetre)
		assert(surface.x >= MesuresSolo.MINIMUM.x - 0.01 and surface.y >= MesuresSolo.MINIMUM.y - 0.01)
		assert(is_equal_approx(surface.aspect(), fenetre.aspect()))
