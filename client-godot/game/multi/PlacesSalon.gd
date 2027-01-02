class_name PlacesSalon
extends VBoxContainer
## Places du salon : l'hôte, l'autre joueur ou la place encore libre.

var catalogue: VisualCatalog


func presenter(partie: MatchStateDto, moi: String) -> void:
	for ancienne: Node in get_children():
		remove_child(ancienne)
		ancienne.queue_free()
	for joueur: MatchStateDto.Player in partie.players:
		_ajouter_joueur(joueur, partie.is_host(joueur.id), joueur.id == moi)
	if partie.players.size() < partie.max_players:
		_ajouter(&"SalonPlaceLibre", 11, "Place libre", "En attente d’un second joueur…", &"SalonAttente")


func _ajouter_joueur(joueur: MatchStateDto.Player, hote: bool, moi: bool) -> void:
	var etat: String = "Prêt" if joueur.ready else "En attente"
	var style: StringName = &"SalonPret" if joueur.ready else &"SalonAttente"
	if not joueur.connected:
		etat = "Déconnecté"
		style = &"SalonErreur"
	var roles: PackedStringArray = [etat]
	if hote:
		roles.append("hôte")
	_ajouter(&"SalonPlace", 3 if hote else 1, joueur.username + (" (toi)" if moi else ""), " · ".join(roles), style)


func _ajouter(cadre: StringName, symbole: int, nom: String, etat: String, style: StringName) -> void:
	var place: PanelContainer = PanelContainer.new()
	place.theme_type_variation = cadre
	add_child(place)
	var ligne: HBoxContainer = HBoxContainer.new()
	ligne.theme_type_variation = &"SalonRangee"
	place.add_child(ligne)
	var image: TextureRect = TextureRect.new()
	if catalogue != null:
		image.texture = Hud.extrait(TextureCache.get_texture(catalogue.habillage.path_join("../accueil/icons.png")), symbole, 12)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2(36, 36)
	image.size_flags_vertical = SIZE_SHRINK_CENTER
	ligne.add_child(image)
	var textes: VBoxContainer = VBoxContainer.new()
	textes.theme_type_variation = &"HudSerre"
	textes.size_flags_horizontal = SIZE_EXPAND_FILL
	ligne.add_child(textes)
	for texte: Array in [[nom, &"SalonJoueur"], [etat, style]]:
		var libelle: Label = Label.new()
		libelle.text = texte[0]
		libelle.theme_type_variation = texte[1]
		libelle.texture_filter = TEXTURE_FILTER_LINEAR
		libelle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		textes.add_child(libelle)
