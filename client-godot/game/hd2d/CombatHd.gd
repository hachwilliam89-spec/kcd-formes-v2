class_name CombatHd
extends Node3D
## Pendant 2D HD de BattleView : affiche les tours reçues et les ticks rejoués par
## TickPlayer. Les positions, les cibles et les dégâts viennent du serveur.

const PIED_UNITE: float = 0.2
const PIED_TOUR: float = 0.38
const PIED_HEROS: float = 0.25
const CADRE_HEROS: Vector2 = Vector2(80, 76)
const ANCRE_HEROS: float = 62.0 / 76.0
const LUEUR_MAGE: float = 0.7
const TAILLE_PALAIS: Vector2 = Vector2(144, 176)
const IMAGES_PALAIS: int = 12
## En cases par seconde.
const VITESSE_MONTEE: float = 3.0

var catalogue: VisualCatalog

var _lecteur: TickPlayer
var _disposition: MapLayoutDto
var _defenses: Fortifications = Fortifications.new()
var _eclats: EclatsHd = EclatsHd.new()
var _palais: PlancheHd
var _usure: int = 0
var _tours: Dictionary = {}
var _ennemis: Dictionary = {}
var _partants: Array[Dictionary] = []
var _heros: Dictionary = {}
var _temps: float = 0.0


func _ready() -> void:
	add_child(_eclats)


func suivre(lecteur: TickPlayer) -> void:
	_lecteur = lecteur
	_lecteur.tick_played.connect(_rejouer)


func preparer(disposition: MapLayoutDto, palais: Texture2D) -> void:
	_disposition = disposition
	catalogue.charger_planches()
	_defenses.charger(catalogue.fortifications, catalogue.saisons.get(disposition.id, "desert"))
	var largeur: float = SaisonHd.fiche(disposition.id)["largeur_palais"]
	_palais = PlancheHd.creer(palais, TAILLE_PALAIS, largeur, 0.95)
	# Un palais au bord du plateau rentre entièrement dans le cadre.
	var milieu: float = minf(disposition.castle.x + 0.5, disposition.width - largeur * 0.5)
	_palais.position = Vector3(milieu, 0, disposition.castle.y + largeur * 0.5)
	add_child(_palais)


func montrer_tours(tours: Array[TowerDto]) -> void:
	for id: String in _tours:
		(_tours[id]["socle"] as Node).queue_free()
	_tours.clear()
	for tour: TowerDto in tours:
		_batir(tour)


func _batir(tour: TowerDto) -> void:
	var ligne: int = _defenses.ligne(tour.type, tour.level)
	if ligne < 0:
		return
	var taille: Vector2 = Vector2(_defenses.taille)
	var lueur: float = LUEUR_MAGE if tour.type == "MAGE" else 0.0
	var socle: PlancheHd = PlancheHd.creer(_defenses.texture, taille, 1.0, 0.97, lueur)
	socle.position = CadreHd.vers_monde(Vector2(tour.cell), CadreHd.hauteur_de(tour.cell, _disposition))
	socle.position.z += PIED_TOUR
	add_child(socle)
	var arme: PlancheHd
	if tour.type != "MAGE":
		arme = PlancheHd.creer(_defenses.texture, taille, 1.0, 0.5, lueur)
		arme.scale.y = 1.0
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


func _suivre_heros(etat: TickHerosDto, precedent: TickHerosDto) -> void:
	if not _heros.has(etat.id):
		var poses: SpriteFrames = catalogue.heros.get(etat.id)
		if poses == null:
			return
		var planche: PlancheHd = PlancheHd.creer(poses.get_frame_texture(&"repos", 0).atlas, CADRE_HEROS, 2.0, ANCRE_HEROS)
		add_child(planche)
		_heros[etat.id] = {"planche": planche, "animation": AnimationHeros.new(), "jauge": true}
	var fiche: Dictionary = _heros[etat.id]
	fiche["etat"] = etat
	fiche["precedent"] = precedent if precedent != null else etat
	(fiche["animation"] as AnimationHeros).suivre(etat, precedent, catalogue.heros.get(etat.id), _temps)


# --- Rejeu d'un tick ---------------------------------------------------------

func _rejouer(tick: TickDto) -> void:
	if tick.heros != null:
		_suivre_heros(tick.heros, _lecteur.previous.heros if _lecteur.previous != null else null)
	var presents: Dictionary = {}
	for ennemi: EnemyStateDto in tick.enemies:
		presents[ennemi.id] = true
		_suivre_ennemi(ennemi, tick)
	for id: String in _ennemis.keys():
		if not presents.has(id):
			_retirer_ennemi(id, tick.deaths.has(id))
	_jouer_tirs(tick)
	_jouer_siege(tick)
	for id: String in tick.destroyed_towers:
		if _tours.has(id):
			_eclats.exploser((_tours[id]["socle"] as Node3D).position + Vector3.UP * 0.6, 1.6)
			(_tours[id]["socle"] as Node).queue_free()
			_tours.erase(id)


func _suivre_ennemi(ennemi: EnemyStateDto, tick: TickDto) -> void:
	if not _ennemis.has(ennemi.id):
		var visuel: EnemyVisual = catalogue.combattant(ennemi.type, ennemi.id, _disposition.id)
		if visuel.texture() == null:
			return
		var pied: float = (PIED_UNITE - visuel.offset_cells + visuel.display_cells * 0.5) / visuel.display_cells
		var planche: PlancheHd = PlancheHd.creer(visuel.texture(), Vector2(visuel.frame_size), visuel.display_cells, pied)
		add_child(planche)
		_ennemis[ennemi.id] = {"visuel": visuel, "planche": planche, "pose": "marche", "depuis": _temps, "pied": pied, "gauche": false}
	var fiche: Dictionary = _ennemis[ennemi.id]
	if fiche.has("etat"):
		var ecart: float = ennemi.pos.x - (fiche["etat"] as EnemyStateDto).pos.x
		if absf(ecart) > 0.005:
			fiche["gauche"] = ecart < 0
	fiche["etat"] = ennemi
	var visee: TraceSiege = tick.visees.get(ennemi.id)
	var pose: String = "attaque" if visee != null or tick.attackers.has(ennemi.id) else "marche"
	if pose != fiche["pose"]:
		fiche["pose"] = pose
		fiche["depuis"] = _temps


func _retirer_ennemi(id: String, tue: bool) -> void:
	var fiche: Dictionary = _ennemis[id]
	_ennemis.erase(id)
	if not tue:
		(fiche["planche"] as Node).queue_free()
		return
	fiche["depuis"] = _temps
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
		_eclats.tirer(tour.type, tour.level, depart, cible, maxf(1.2, tour.splash_radius * 2))
	for id: String in tick.tirs_chateau:
		var cible: Variant = _cible(id)
		if cible != null:
			_eclats.tirer("ARCHER", 1, _palais.position + Vector3(0, 3.2, 0.1), cible, 1.0)


func _jouer_siege(tick: TickDto) -> void:
	for id: String in tick.visees:
		var trace: TraceSiege = tick.visees[id]
		var cible: Vector3 = CadreHd.vers_monde(trace.cible, CadreHd.HAUTEUR_TERRASSE + 0.6)
		if trace.genre == "RAY":
			_eclats.rayonner(CadreHd.vers_monde(trace.origine, 1.2), cible, EclatsHd.FEU, 3)
		else:
			_eclats.eclater(cible, EclatsHd.BRAISE, 4, 1.3)
	for onde: TraceSiege in tick.ondes:
		_eclats.onduler(CadreHd.vers_monde(onde.origine), onde.rayon, EclatsHd.FEU)
	if tick.heros != null and not tick.heros.cible.is_empty():
		var cible: Variant = _cible(tick.heros.cible)
		if cible != null:
			_eclats.eclater(cible, EclatsHd.OR, 10, 2.0)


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
	return -Vector2(ecart.x, ecart.y * cos(inclinaison) - ecart.z * sin(inclinaison)).angle_to(Vector2.DOWN) + PI


# --- Animation ---------------------------------------------------------------

func _process(delta: float) -> void:
	if _lecteur == null or _lecteur.est_en_pause():
		return
	_temps += delta
	_animer_palais()
	_animer_tours()
	_animer_ennemis(delta)
	_animer_partants()
	_animer_heros()
	_eclats.avancer(delta)


func afficher_etat_palais(pv: int, maximum: int) -> void:
	_usure = 0
	if pv <= 0:
		_usure = 4
	elif pv * 3 <= maximum:
		_usure = 3
	elif pv * 3 <= maximum * 2:
		_usure = 2
	elif pv < maximum:
		_usure = 1


func _animer_palais() -> void:
	var numero: int = _usure * IMAGES_PALAIS + int(_temps * 10) % IMAGES_PALAIS
	_palais.montrer(TextureCache.frame_rect(_palais.texture, Vector2i(TAILLE_PALAIS), numero))


func _animer_tours() -> void:
	for fiche: Dictionary in _tours.values():
		var tour: TowerDto = fiche["tour"]
		var duree: float = catalogue.tower(tour.type).duree_tir
		var ecoule: float = _temps - float(fiche["tir"])
		var image: int = (int(_temps * 8) + tour.cell.x * 7 + tour.cell.y * 3) % _defenses.images
		var ligne: int = fiche["ligne"]
		var arme: PlancheHd = fiche["arme"]
		if arme == null:
			ligne += _defenses.decalage if ecoule < duree else 0
		else:
			var tir: int = int(_defenses.images * ecoule / duree) if ecoule < duree else 0
			arme.montrer(_defenses.cadre(int(fiche["ligne"]) + _defenses.decalage, tir))
			arme.rotation.z = lerp_angle(arme.rotation.z, fiche["angle"], 0.35)
		(fiche["socle"] as PlancheHd).montrer(_defenses.cadre(ligne, image))


func _animer_ennemis(delta: float) -> void:
	var positions: Dictionary = _lecteur.enemy_positions()
	for id: String in _ennemis:
		var fiche: Dictionary = _ennemis[id]
		var visuel: EnemyVisual = fiche["visuel"]
		var planche: PlancheHd = fiche["planche"]
		var lieu: Vector2 = positions.get(id, (fiche["etat"] as EnemyStateDto).pos)
		# Les sapeurs quittent la route pour monter vers une tour : la marche est adoucie.
		var sol: float = CadreHd.hauteur_de(Vector2i(lieu.round()), _disposition)
		fiche["sol"] = move_toward(float(fiche.get("sol", sol)), sol, delta * VITESSE_MONTEE)
		planche.position = CadreHd.vers_monde(lieu, fiche["sol"]) + Vector3(0, 0, PIED_UNITE)
		if (fiche["etat"] as EnemyStateDto).type == "DARK_KNIGHT":
			planche.position.y += 0.3 + sin(_temps * PI / 0.88) * 0.1
		planche.flip_h = fiche["gauche"]
		var attaque: bool = fiche["pose"] == "attaque"
		var images: Vector2i = visuel.attack_frames if attaque else visuel.walk_frames
		var cadence: float = visuel.attack_fps if attaque else visuel.walk_fps
		planche.montrer(visuel.frame_rect(EnemyVisual.anim_frame(images, cadence, _temps - float(fiche["depuis"]), true)))


func _animer_partants() -> void:
	for fiche: Dictionary in _partants:
		var visuel: EnemyVisual = fiche["visuel"]
		var ecoule: float = _temps - float(fiche["depuis"])
		(fiche["planche"] as PlancheHd).montrer(visuel.frame_rect(
			EnemyVisual.anim_frame(visuel.die_frames, visuel.die_fps, ecoule, false)))
		if ecoule >= visuel.die_duration():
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
		liste.append({"lieu": (fiche["planche"] as Node3D).position + Vector3(0, haut * 0.92, 0),
			"largeur": visuel.bar_cells, "part": float(etat.hp) / maxf(1, etat.max_hp)})
	for fiche: Dictionary in _heros.values():
		var etat: TickHerosDto = fiche["etat"]
		if fiche["jauge"] and etat.pv > 0:
			liste.append({"lieu": (fiche["planche"] as Node3D).position + Vector3(0, 1.25 * CadreHd.REDRESSEMENT, 0),
				"largeur": 0.9, "part": float(etat.pv) / maxf(1, etat.pv_max), "allie": true})
	return liste
