class_name CombatHd
extends Node3D
## Pendant 2D HD de BattleView : affiche les tours reçues et les ticks rejoués par
## TickPlayer. Les positions, les cibles et les dégâts viennent du serveur.

## Un ennemi sorti d’un portail grandit depuis le gouffre, sans quitter sa position réelle.
const DUREE_EMERGENCE: float = 0.38
## Teintes relevées sur la spirale de chaque portail.
const LUEURS_PORTAIL: Dictionary = {
	"spring": Color("ffdf52"), "autumn": Color("e57cff"),
	"desert": Color("ff7452"), "fourche": Color("c286ff"),
}
const PIED_UNITE: float = 0.2
## Assez pour passer devant le rebord d'une terrasse, trop peu pour passer devant la tour
## de la rangée suivante.
const AVANCE_UNITE: float = 0.62
const PIED_TOUR: float = 0.38
const PIED_HEROS: float = 0.25
const CADRE_HEROS: Vector2 = Vector2(80, 76)
const ANCRE_HEROS: float = 62.0 / 76.0
const LUEUR_MAGE: float = 0.7
## En cases par seconde.
const VITESSE_MONTEE: float = 3.0
## Un ennemi arrivé au château frappe un instant avant de disparaître, comme en 2D.
const DUREE_ASSAUT: float = 0.6
## Pose où le coup touche : la cible s’éclaire.
const POSE_CONTACT: float = 6.0
const POSES_CONTACT: Dictionary = {"CHARIOT": 8.0, "TROLL": 9.0}

var catalogue: VisualCatalog

var _lecteur: TickPlayer
var _disposition: MapLayoutDto
var _defenses: Fortifications = Fortifications.new()
var _eclats: EclatsHd = EclatsHd.new()
var _frappes: FrappesHd = FrappesHd.new()
var _dragon: DragonHd
var _saison: int = 0
var _sens: Dictionary = {}
var _palais: PalaisHd
var _tours: Dictionary = {}
var _ennemis: Dictionary = {}
var _partants: Array[Dictionary] = []
var _heros: Dictionary = {}
var _flux_actif: bool = false
var _vortex: Dictionary[Vector2i, VortexHd] = {}
var _temps: float = 0.0


func _ready() -> void:
	add_child(_eclats)
	add_child(_frappes)


func suivre(lecteur: TickPlayer) -> void:
	_lecteur = lecteur
	_lecteur.tick_played.connect(_rejouer)


func preparer(disposition: MapLayoutDto, palais: Texture2D) -> void:
	_disposition = disposition
	_saison = maxi(0, catalogue.duches.find(disposition.id))
	_frappes.preparer(_saison)
	for voie: Array in disposition.lane_paths:
		for i: int in voie.size() - 1:
			_sens[voie[i]] = (voie[i + 1] as Vector2i) - (voie[i] as Vector2i)
	catalogue.charger_planches()
	_defenses.charger(catalogue.fortifications, catalogue.saisons.get(disposition.id, "desert"))
	_palais = PalaisHd.new()
	_palais.installer(disposition, palais)
	add_child(_palais)


func montrer_tours(tours: Array[TowerDto]) -> void:
	# Un snapshot peut ne changer que les PV. Conserver la visée et le tir en cours.
	var restantes: Dictionary = _tours.duplicate()
	for tour: TowerDto in tours:
		if _tours.has(tour.id):
			var fiche: Dictionary = _tours[tour.id]
			var ancienne: TowerDto = fiche["tour"]
			restantes.erase(tour.id)
			if ancienne.level == tour.level and ancienne.type == tour.type and ancienne.cell == tour.cell:
				fiche["tour"] = tour
				continue
			_retirer_tour(tour.id)
		_batir(tour)
	for id: String in restantes:
		_retirer_tour(id)


func _retirer_tour(id: String) -> void:
	(_tours[id]["socle"] as Node).queue_free()
	_tours.erase(id)


func teinter_tour(id: String, couleur: Color) -> void:
	if not _tours.has(id):
		return
	var fiche: Dictionary = _tours[id]
	(fiche["socle"] as PlancheHd).modulate = couleur
	if fiche["arme"] != null:
		(fiche["arme"] as PlancheHd).modulate = couleur


func teinter_palais(couleur: Color) -> void:
	_palais.teinter(couleur)


func _batir(tour: TowerDto) -> void:
	var ligne: int = _defenses.ligne(tour.type, tour.level)
	if ligne < 0:
		return
	var taille: Vector2 = Vector2(_defenses.taille)
	var lueur: float = LUEUR_MAGE if tour.type == "MAGE" else 0.0
	var socle: PlancheHd = PlancheHd.creer(_defenses.texture, taille, 1.0, 0.97, lueur)
	socle.position = CadreHd.vers_monde(Vector2(tour.cell), CadreHd.hauteur_de(tour.cell, _disposition))
	socle.position.z += PIED_TOUR
	socle.cerner()
	add_child(socle)
	var arme: PlancheHd
	if tour.type != "MAGE":
		arme = PlancheHd.creer(_defenses.texture, taille, 1.0, 0.5, lueur)
		arme.scale.y = 1.0
		arme.cerner()
		arme.position = Vector3(0, _hauteur_arme(tour), 0.03)
		socle.add_child(arme)
	_tours[tour.id] = {"tour": tour, "socle": socle, "arme": arme, "ligne": ligne, "tir": -INF, "angle": 0.0}


## Hauteur de l'arme au-dessus du pied, dans le repère non étiré de la planche.
func _hauteur_arme(tour: TowerDto) -> float:
	return (_defenses.taille.y - _defenses.pivot(tour.type, tour.level)) / PlancheHd.PIXELS_PAR_CASE


func _bouche(fiche: Dictionary) -> Vector3:
	var hauteur: float = _hauteur_arme(fiche["tour"]) * CadreHd.REDRESSEMENT
	return (fiche["socle"] as Node3D).position + Vector3(0, hauteur, 0.06)


func poster_heros(id: String, case: Vector2) -> void:
	var etat: TickHerosDto = TickHerosDto.lire({"heros": id, "x": case.x, "y": case.y, "pv": 1, "pvMax": 1})
	_suivre_heros(etat, null)
	_heros[id]["jauge"] = false
	_heros[id]["poste"] = true


func _suivre_heros(etat: TickHerosDto, precedent: TickHerosDto) -> void:
	if not _heros.has(etat.id):
		var poses: SpriteFrames = catalogue.heros.get(etat.id)
		if poses == null:
			return
		var planche: PlancheHd = PlancheHd.creer(poses.get_frame_texture(&"repos", 0).atlas, CADRE_HEROS, 2.0, ANCRE_HEROS)
		planche.passer_devant_les_rebords(AVANCE_UNITE)
		planche.cerner()
		add_child(planche)
		_heros[etat.id] = {"planche": planche, "animation": AnimationHeros.new(), "jauge": true}
	var fiche: Dictionary = _heros[etat.id]
	fiche["etat"] = etat
	fiche["precedent"] = precedent if precedent != null else etat
	(fiche["animation"] as AnimationHeros).suivre(etat, precedent, catalogue.heros.get(etat.id), _temps)


# --- Rejeu d'un tick ---------------------------------------------------------

func _rejouer(tick: TickDto) -> void:
	if _lecteur.previous == null:
		_oublier_unites()
	_flux_actif = true
	if tick.heros != null:
		_suivre_heros(tick.heros, _lecteur.previous.heros if _lecteur.previous != null else null)
	var presents: Dictionary = {}
	for ennemi: EnemyStateDto in tick.enemies:
		presents[ennemi.id] = true
		_suivre_ennemi(ennemi, tick)
	for id: String in _ennemis.keys():
		if not presents.has(id):
			_retirer_ennemi(id, tick)
	_jouer_tirs(tick)
	_jouer_siege(tick)
	for id: String in tick.destroyed_towers:
		if _tours.has(id):
			_eclats.exploser((_tours[id]["socle"] as Node3D).position + Vector3.UP * 0.6, 1.6)
			_retirer_tour(id)


## Les identifiants peuvent être réutilisés après une coupure ou une nouvelle vague.
func _oublier_unites() -> void:
	for vortex: VortexHd in _vortex.values():
		vortex.refermer()
	for fiche: Dictionary in _ennemis.values():
		(fiche["planche"] as Node).queue_free()
	_ennemis.clear()
	for id: String in _heros.keys():
		if _heros[id].get("poste", false):
			continue
		(_heros[id]["planche"] as Node).queue_free()
		_heros.erase(id)
	for fiche: Dictionary in _partants:
		(fiche["planche"] as Node).queue_free()
	_partants.clear()
	if _dragon != null:
		_dragon.cacher()


func _suivre_ennemi(ennemi: EnemyStateDto, tick: TickDto) -> void:
	if not _ennemis.has(ennemi.id):
		var visuel: EnemyVisual = catalogue.combattant(ennemi.type, ennemi.id, _disposition.id)
		if visuel.texture() == null:
			return
		_accueillir(ennemi, visuel)
		_signaler_passage(ennemi, tick)
	var fiche: Dictionary = _ennemis[ennemi.id]
	fiche["etat"] = ennemi
	(fiche["geste"] as GesteEnnemi).suivre(tick.visees.get(ennemi.id), tick.attackers.has(ennemi.id), _temps,
		GesteEnnemi.duree(ennemi.type, _disposition.id, fiche["visuel"]))


func _signaler_passage(ennemi: EnemyStateDto, tick: TickDto) -> void:
	# La première image après une reprise peut déjà contenir une armée.
	if MouvementReduit.actif or (_lecteur.previous == null and tick.tick > 1):
		return
	for entree: Vector2i in _disposition.spawns:
		if Vector2(entree).distance_squared_to(ennemi.pos) > 1.0:
			continue
		if not _vortex.has(entree):
			var arche: Vector3 = ReliefHd.pied_portail(entree, _disposition.width) + Vector3(0, 1.4, 0.12)
			# Le gouffre couvre les rangées voisines : il reste sur l’entrée, d’où que sorte l’ennemi.
			var sortie: Vector3 = CadreHd.vers_monde(Vector2(entree)) + Vector3.BACK * PIED_UNITE
			_vortex[entree] = VortexHd.new(arche, sortie, LUEURS_PORTAIL.get(_disposition.id, EclatsHd.OR))
			add_child(_vortex[entree])
		_vortex[entree].eveiller(_eclats)
		_ennemis[ennemi.id]["emergence"] = _temps
		return


func _animer_vortex(delta: float) -> void:
	for vortex: VortexHd in _vortex.values():
		vortex.animer(delta, _eclats)


func _accueillir(ennemi: EnemyStateDto, visuel: EnemyVisual) -> void:
	var pied: float = (PIED_UNITE - visuel.offset_cells + visuel.display_cells * 0.5) / visuel.display_cells
	var planche: PlancheHd = PlancheHd.creer(visuel.texture(), Vector2(visuel.frame_size), visuel.display_cells, pied)
	planche.passer_devant_les_rebords(AVANCE_UNITE)
	planche.cerner()
	# Un tir peut arriver dans le même tick que la première apparition.
	var sol: float = CadreHd.hauteur_de(Vector2i(ennemi.pos.round()), _disposition)
	planche.position = CadreHd.vers_monde(ennemi.pos, sol) + Vector3.BACK * PIED_UNITE
	add_child(planche)
	if _dragon == null and GesteEnnemi.est_dragon(ennemi.type, _disposition.id):
		_dragon = DragonHd.new()
		add_child(_dragon)
		_dragon.installer(visuel, pied)
		add_child(_dragon.planche)
	var sens: Vector2i = _sens.get(Vector2i(ennemi.pos.round()), Vector2i.ZERO)
	_ennemis[ennemi.id] = {"visuel": visuel, "planche": planche, "pied": pied, "geste": GesteEnnemi.new(_temps),
		"allure": AllureEnnemi.new(Grid.grid_to_local(ennemi.pos), sens.x < 0), "contact": -INF}


func _retirer_ennemi(id: String, tick: TickDto) -> void:
	var fiche: Dictionary = _ennemis[id]
	_ennemis.erase(id)
	(fiche["planche"] as Node3D).visible = true
	if _dragon != null and GesteEnnemi.est_dragon((fiche["etat"] as EnemyStateDto).type, _disposition.id):
		_dragon.cacher()
	var visuel: EnemyVisual = fiche["visuel"]
	fiche["depuis"] = _temps
	if tick.deaths.has(id):
		(fiche["planche"] as PlancheHd).effacer_contour()
		fiche.merge({"images": visuel.die_frames, "cadence": visuel.die_fps, "duree": visuel.die_duration()})
	elif tick.reached_castle.has(id):
		fiche.merge({"images": visuel.attack_frames, "cadence": visuel.attack_fps, "duree": DUREE_ASSAUT})
	else:
		(fiche["planche"] as Node).queue_free()
		return
	_partants.append(fiche)


func _jouer_tirs(tick: TickDto) -> void:
	var vues: Dictionary = {}
	for coup: HitDto in tick.hits:
		if vues.has(coup.tower_id) or not _tours.has(coup.tower_id):
			continue
		var cible: Variant = _cible(coup.enemy_id)
		if cible == null:
			continue
		vues[coup.tower_id] = true
		var fiche: Dictionary = _tours[coup.tower_id]
		var tour: TowerDto = fiche["tour"]
		var depart: Vector3 = _bouche(fiche)
		fiche["tir"] = _temps
		fiche["angle"] = _angle_ecran(depart, cible)
		# La pointe se trouve devant le pivot. Le projectile naît au bout de
		# l’arme et ne traverse donc ni la sentinelle ni le treuil.
		if tour.type != "MAGE":
			var axe: Vector3 = Vector3.UP.rotated(Vector3.BACK, fiche["angle"])
			axe.y *= CadreHd.REDRESSEMENT
			depart += axe * (0.25 if tour.type == "CATAPULT" else 0.30)
		_eclats.tirer(tour.type, tour.level, depart, cible, maxf(1.2, tour.splash_radius * 2))
	for id: String in tick.tirs_chateau:
		var cible: Variant = _cible(id)
		if cible != null:
			_eclats.tirer("ARCHER", 1, _palais.toit(), cible, 1.0)


func _jouer_siege(tick: TickDto) -> void:
	var teinte: Color = FrappesGardiens.TEINTES[_saison]
	for trace: TraceSiege in tick.impacts:
		_eclats.eclater(_pied_vise(trace) + Vector3.UP * 0.5, teinte, 10, 1.8)
	for onde: TraceSiege in tick.ondes:
		var lieu: Vector3 = CadreHd.vers_monde(onde.origine, 0.05)
		if onde.genre == "AURA":
			_eclats.soigner(lieu, onde.rayon, EffetsSiege.SOIN)
		else:
			_eclats.onduler(lieu, onde.rayon, teinte, FrappesGardiens.OMBRES[_saison])
	if tick.heros != null and not tick.heros.cible.is_empty():
		var cible: Variant = _cible(tick.heros.cible)
		if cible != null:
			_eclats.eclater(cible, EclatsHd.OR, 10, 2.0)


## Pied de la tour visée, même si elle vient d’être détruite.
func _pied_vise(trace: TraceSiege) -> Vector3:
	var hauteur: float = CadreHd.hauteur_de(Vector2i(trace.cible.round()), _disposition)
	return CadreHd.vers_monde(trace.cible, hauteur) + Vector3(0, 0, PIED_TOUR)


## Centre du corps visé. La victime d'un coup fatal a déjà quitté le tick.
func _cible(id: String) -> Variant:
	if _ennemis.has(id):
		return (_ennemis[id]["planche"] as Node3D).position + Vector3(0, 0.55, 0.05)
	for fiche: Dictionary in _partants:
		if (fiche["etat"] as EnemyStateDto).id == id:
			return (fiche["planche"] as Node3D).position + Vector3(0, 0.4, 0.05)
	return null


## Orientation de l'arme vue par la caméra : le haut de la planche est à l'angle zéro.
func _angle_ecran(depart: Vector3, arrivee: Vector3) -> float:
	var inclinaison: float = deg_to_rad(CadreHd.INCLINAISON)
	var ecart: Vector3 = arrivee - depart
	return atan2(-ecart.x, ecart.y * cos(inclinaison) - ecart.z * sin(inclinaison))


# --- Animation ---------------------------------------------------------------

func _process(delta: float) -> void:
	if _lecteur == null or _lecteur.est_en_pause():
		return
	if _flux_actif and not _lecteur.playing:
		_flux_actif = false
		_oublier_unites()
	_temps += delta
	_eclats.effacer()
	_frappes.effacer()
	_animer_palais()
	_animer_tours()
	_animer_ennemis(delta)
	_animer_partants()
	_animer_heros()
	_animer_vortex(delta)
	_eclats.avancer(delta)
	_frappes.afficher()


func afficher_etat_palais(pv: int, maximum: int) -> void:
	_palais.user(pv, maximum)


func _animer_palais() -> void:
	_palais.animer(_temps)


func _animer_tours() -> void:
	for fiche: Dictionary in _tours.values():
		var tour: TowerDto = fiche["tour"]
		var duree: float = catalogue.tower(tour.type).duree_tir
		var ecoule: float = _temps - float(fiche["tir"])
		var image: int = (int(_temps * 8) + tour.cell.x * 7 + tour.cell.y * 3) % _defenses.images
		if MouvementReduit.actif:
			image = 0
		var ligne: int = fiche["ligne"]
		var arme: PlancheHd = fiche["arme"]
		if arme == null:
			ligne += _defenses.decalage if ecoule < duree else 0
		else:
			var tir: int = 0
			if ecoule < duree and not MouvementReduit.actif:
				tir = int(_defenses.images * ecoule / duree)
				if tour.type != "CATAPULT":
					tir = maxi(1, tir)
			arme.montrer(_defenses.cadre(int(fiche["ligne"]) + _defenses.decalage, tir))
			arme.rotation.z = fiche["angle"]
		(fiche["socle"] as PlancheHd).montrer(_defenses.cadre(ligne, image))


func _animer_ennemis(delta: float) -> void:
	var positions: Dictionary = _lecteur.enemy_positions()
	for id: String in _ennemis:
		var fiche: Dictionary = _ennemis[id]
		var lieu: Vector2 = positions.get(id, (fiche["etat"] as EnemyStateDto).pos)
		# Les sapeurs quittent la route pour monter vers une tour : la marche est adoucie.
		var sol: float = CadreHd.hauteur_de(Vector2i(lieu.round()), _disposition)
		fiche["sol"] = move_toward(float(fiche.get("sol", sol)), sol, delta * VITESSE_MONTEE)
		_placer_ennemi(fiche, lieu)
		_montrer_ennemi(fiche)


## L’image prend appui pendant un coup et ses pas suivent la distance parcourue, comme en 2D.
func _placer_ennemi(fiche: Dictionary, lieu: Vector2) -> void:
	var etat: EnemyStateDto = fiche["etat"]
	var carte: String = _disposition.id
	var geste: GesteEnnemi = fiche["geste"]
	var allure: AllureEnnemi = fiche["allure"]
	var sans_appui: bool = GesteEnnemi.est_dragon(etat.type, carte) or GesteEnnemi.vole(etat.type, carte)
	allure.avancer(Grid.grid_to_local(lieu), _temps, geste.visee, geste.pose(_temps, fiche["visuel"]), etat.type, sans_appui)
	var pied: Vector3 = Vector3(allure.centre.x / Grid.CELL_SIZE, fiche["sol"], allure.centre.y / Grid.CELL_SIZE + PIED_UNITE)
	if etat.type == "DARK_KNIGHT":
		_eclats.graviter(pied, LevitationChevalier.instant(_temps, etat.id))
	var vol: float = GesteEnnemi.hauteur_vol(etat.type, etat.id, carte, _temps) / Grid.CELL_SIZE
	var planche: PlancheHd = fiche["planche"]
	planche.position = pied + Vector3.UP * vol * CadreHd.REDRESSEMENT
	var taille: float = _emergence(fiche)
	planche.scale = Vector3(allure.largeur * taille, CadreHd.REDRESSEMENT * taille, 1)
	planche.flip_h = allure.a_gauche


## De 0,15 à 1, avec un léger dépassement qui donne du poids à la sortie.
func _emergence(fiche: Dictionary) -> float:
	var phase: float = (_temps - float(fiche.get("emergence", -INF))) / DUREE_EMERGENCE
	if phase >= 1.0 or MouvementReduit.actif:
		return 1.0
	return lerpf(0.15, 1.0, phase * (2.0 - phase)) + 0.12 * sin(PI * phase * phase)


func _montrer_ennemi(fiche: Dictionary) -> void:
	var type: String = (fiche["etat"] as EnemyStateDto).type
	var visuel: EnemyVisual = fiche["visuel"]
	var geste: GesteEnnemi = fiche["geste"]
	var allure: AllureEnnemi = fiche["allure"]
	var planche: PlancheHd = fiche["planche"]
	var frappe: bool = geste.visee != null and not visuel.origines.is_empty()
	if GesteEnnemi.est_dragon(type, _disposition.id):
		planche.visible = true
		_dragon.cacher()
		if frappe:
			_souffler(fiche)
			return
	planche.montrer(visuel.frame_rect(geste.image(_temps, visuel, allure)))
	if not frappe:
		return
	var pose: float = geste.pose(_temps, visuel)
	_eclairer_contact(fiche, pose)
	_frappes.viser(geste.visee, _pied_vise(geste.visee))
	var depart: Vector2 = _centre_image(fiche) + GesteEnnemi.main(type, visuel, allure, pose)
	_frappes.frapper(geste.visee, visuel, GesteEnnemi.pose_effet(type, pose), depart, allure.a_gauche, Vector2.ZERO)


## Centre de la planche dans le repère du coup en cours.
func _centre_image(fiche: Dictionary) -> Vector2:
	var visuel: EnemyVisual = fiche["visuel"]
	var oeil: Vector3 = get_viewport().get_camera_3d().global_position
	var pied: Vector2 = _frappes.projeter((fiche["planche"] as Node3D).position, oeil)
	return pied + Vector2.UP * (float(fiche["pied"]) - 0.5) * visuel.display_cells * Grid.CELL_SIZE


func _souffler(fiche: Dictionary) -> void:
	var visuel: EnemyVisual = fiche["visuel"]
	var geste: GesteEnnemi = fiche["geste"]
	var allure: AllureEnnemi = fiche["allure"]
	var planche: PlancheHd = fiche["planche"]
	var pose: float = DragonSolaire.pose_du_souffle(geste.ecoule(_temps), visuel.attack_fps)
	var image: int = GesteEnnemi.image_dragon(visuel, allure, pose)
	if not GesteEnnemi.cou_dresse(allure, pose):
		planche.montrer(visuel.frame_rect(image))
		return
	_eclairer_contact(fiche, pose)
	_frappes.viser(geste.visee, _pied_vise(geste.visee))
	var centre: Vector2 = _centre_image(fiche)
	var tete: DragonSolaire = geste.tete(allure.a_gauche)
	var visee: Vector2 = Grid.grid_to_local(geste.visee.cible) + EffetsSiege.VISEE_GARDIEN
	tete.viser(visee - centre, allure.a_gauche, 7.0 if MouvementReduit.actif else pose, GesteEnnemi.echelle(visuel))
	_dragon.montrer(tete, allure.a_gauche, image)
	_dragon.planche.position = planche.position
	planche.visible = false
	_frappes.frapper(geste.visee, visuel, pose, tete.museau(visuel, centre, allure.a_gauche), allure.a_gauche, tete.direction)


## Une lueur par coup, à la couleur de l’arme.
func _eclairer_contact(fiche: Dictionary, pose: float) -> void:
	var geste: GesteEnnemi = fiche["geste"]
	var type: String = (fiche["etat"] as EnemyStateDto).type
	if pose < float(POSES_CONTACT.get(type, POSE_CONTACT)) or is_equal_approx(fiche["contact"], geste.debut):
		return
	fiche["contact"] = geste.debut
	var teinte: Color = FrappesTroupes.VIOLET
	if type == "BOSS_WARLORD":
		teinte = FrappesGardiens.TEINTES[_saison]
	elif FrappesTroupes.TEINTES.has(type):
		teinte = FrappesTroupes.TEINTES[type][(fiche["visuel"] as EnemyVisual).variante % 4]
	_eclats.eclairer(_pied_vise(geste.visee) + Vector3.UP * 0.6, teinte, 0.7)


func _animer_partants() -> void:
	for fiche: Dictionary in _partants:
		var visuel: EnemyVisual = fiche["visuel"]
		var ecoule: float = _temps - float(fiche["depuis"])
		(fiche["planche"] as PlancheHd).montrer(visuel.frame_rect(
			EnemyVisual.anim_frame(fiche["images"], fiche["cadence"], ecoule, false)))
		if ecoule >= float(fiche["duree"]):
			(fiche["planche"] as Node).queue_free()
			fiche["fini"] = true
	_partants.assign(_partants.filter(func(fiche: Dictionary) -> bool: return not fiche.has("fini")))


func _animer_heros() -> void:
	for fiche: Dictionary in _heros.values():
		var etat: TickHerosDto = fiche["etat"]
		var animation: AnimationHeros = fiche["animation"]
		var planche: PlancheHd = fiche["planche"]
		var lieu: Vector2 = (fiche["precedent"] as TickHerosDto).position.lerp(etat.position, _lecteur.alpha())
		lieu += animation.decalage_esquive(_temps) / PlancheHd.PIXELS_PAR_CASE
		var case: Vector2i = Vector2i(lieu.round())
		planche.position = CadreHd.vers_monde(lieu, CadreHd.hauteur_de(case, _disposition)) + Vector3(0, 0, PIED_HEROS)
		planche.flip_h = animation.droite
		planche.montrer((animation.texture(_temps) as AtlasTexture).region)


# --- Données pour les jauges -------------------------------------------------

## Jauges à dessiner par-dessus la scène : lieu dans le monde, largeur en cases, part de PV.
func jauges() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for fiche: Dictionary in _ennemis.values():
		var etat: EnemyStateDto = fiche["etat"]
		var visuel: EnemyVisual = fiche["visuel"]
		var haut: float = visuel.display_cells * float(fiche["pied"]) * CadreHd.REDRESSEMENT
		var pied: Vector3 = (fiche["planche"] as Node3D).position
		liste.append({"pied": pied, "lieu": pied + Vector3(0, haut * 0.92, 0),
			"largeur": visuel.bar_cells, "part": float(etat.hp) / maxf(1, etat.max_hp)})
	for fiche: Dictionary in _heros.values():
		var etat: TickHerosDto = fiche["etat"]
		if fiche["jauge"] and etat.pv > 0:
			var pied: Vector3 = (fiche["planche"] as Node3D).position
			liste.append({"pied": pied, "lieu": pied + Vector3(0, 1.25 * CadreHd.REDRESSEMENT, 0),
				"largeur": 0.9, "part": float(etat.pv) / maxf(1, etat.pv_max), "allie": true})
	return liste
