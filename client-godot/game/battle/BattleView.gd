class_name BattleView
extends Node2D
## Vue du combat : décor, tours, ennemis, tirs, impacts.
##
## Reproduit le rendu du jeu web (frontend-web/components/game/GameScene.ts :
## drawEnemies, placeTowerParts, drawEffects, spawnProjectile, spawnImpact)
## à partir des données du VisualCatalog et du décor exporté (DecorSet).
## Enfant de MapView : même repère que Grid (CELL_SIZE = 40, comme le web).
## Ne décide rien : elle affiche les tours reçues et ce que le TickPlayer rejoue.

## Profondeurs du web (GameScene.ts DEPTH_*) : unités = 1 + pied / 100.
const DEPTH_UNITS: float = 1.0
## Délai d'attaque d'un ennemi arrivé au château avant de disparaître.
const REACHED_SECONDS: float = 0.6
const BAR_HEIGHT: float = 4.0
const DUREE_ECLAT_CHATEAU: float = 0.12
const TEINTE_ECLAT_CHATEAU: Color = Color("ff9982")
const PV_INCONNUS: int = -1
const BAR_GAP: float = 6.0
const BAR_OK: Color = Color("22c55e")
const BAR_LOW: Color = Color("ef4444")
const BAR_BACK: Color = Color(0, 0, 0, 0.5)
## Bruitage des impacts (IMPACT_SFX du web) : [son, intervalle mini en ms, volume].
## Pas de son pour l'éclat du Mage ni la flèche : leur tir porte déjà l'action.
const IMPACT_SOUNDS: Dictionary = {
	"explosion": ["catapult_impact", 100, 0.84],
	"destroy": ["tower_destroy", 60, 1.0],
	"bigboom": ["explosion", 40, 1.0],
	"heavy": ["impact_hit", 75, 0.72],
	"frost": ["frost_impact", 200, 0.9],
}
## Hauteur du cri de mort selon le gabarit (DEATH_PITCH du web).
const DEATH_PITCH: Dictionary = {
	"GOBLIN": 1.18, "SAPEUR": 1.12, "ORC": 1.0, "DARK_KNIGHT": 0.95,
	"CHARIOT": 0.95, "TROLL": 0.82, "BOSS_WARLORD": 0.68,
}

@export var catalog: VisualCatalog
@export var label_color: Color = Color(0.1, 0.08, 0.06)
## Bruitages du combat (coupés par le banc de perf, comme sur le web).
@export var play_sounds: bool = true
## Replay accéléré : filtre des bruitages répétés, null à la vitesse normale.
var bruitages_rapides: BruitagesRapides

var defenses: Fortifications = Fortifications.new()
var apercu: ApercuPose = ApercuPose.new()
## Météo, au-dessus des unités ; SeasonView y range la pluie et la grêle.
var ciel: CalquePlateau = CalquePlateau.new()
var _ambiance: AmbianceSaison
var _carte: String
var _siege: EffetsSiege = EffetsSiege.new(self)
var _chateau: Vector2
var _frappes: Array[Callable] = []
var _chute: float = INF
var _explosions: int = 0
var _allures: Dictionary = {}        # id ennemi → AllureEnnemi
var _heros: AnimationHeros = AnimationHeros.new()
var _player: TickPlayer
var plateau: PlateauHd
var _repere: Transform2D = Transform2D.IDENTITY
var _usure: int = 0
var _pv_chateau: int = PV_INCONNUS
var _chateau_touche: float = -INF
var _decor: DecorSet
var _road_dir: Dictionary = {}       # Vector2i → Vector2i (sens de déplacement des ennemis)
var _towers: Dictionary = {}         # id → TowerDto
var _tower_fx: Dictionary = {}       # id → état visuel, conservé entre deux instantanés
var _gestes: Dictionary = {}         # id ennemi → GesteEnnemi
var _last_pos: Dictionary = {}       # id ennemi → Vector2 (cases)
var _types: Dictionary = {}          # id ennemi → type
var _rayons: Array[Dictionary] = []
var _dying: Array[Dictionary] = []   # {visual, centre, depth, since, frames, fps}
var _projectiles: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
## Tours suspendues par la crue (id → true) : dessinées estompées.
var _dimmed: Dictionary = {}
var _dim_color: Color = Color.WHITE
## Cases où la brume réduit la portée (case → true).
var _brume: Dictionary = {}
var _time: float = 0.0
## Temps CPU passé dans cette vue (rejeu + animation + dessin), en µs, cumulé
## depuis la dernière lecture (banc de perf : take_cpu_usec).
var _cpu_usec: int = 0


func _init() -> void:
	ciel.name = "Ciel"
	add_child(ciel)


func bind(player: TickPlayer) -> void:
	_player = player
	_player.tick_played.connect(_on_tick)


## Décor exporté (peut être null) et sens de la route (orientation des murs).
func setup(layout: MapLayoutDto, decor: DecorSet, histoire: bool = false) -> void:
	_carte = layout.id
	_chateau = Vector2(layout.castle)
	# Une autre partie peut commencer avec moins de PV, sans que le château ait été touché.
	_pv_chateau = PV_INCONNUS
	_chateau_touche = -INF
	_brume.clear()
	_siege.saison = maxi(0, catalog.duches.find(_carte))
	# Relue avant de bâtir le plateau, dont le vent et l'eau en dépendent.
	MouvementReduit.relire()
	var vue: MapView = get_parent() as MapView
	if vue != null and vue.en_relief:
		vue.installer_relief(catalog, _player, histoire)
		plateau = vue.plateau
	if plateau == null:
		_installer_ambiance(Grid.map_size(layout.size()))
	else:
		ciel.size = Grid.map_size(layout.size())
		_towers.clear()
		_tower_fx.clear()
		_dimmed.clear()
	catalog.charger_planches()
	defenses.charger(catalog.fortifications, catalog.saisons.get(_carte, "desert"))
	_decor = decor
	_road_dir.clear()
	for lane: Array in layout.lane_paths:
		for i: int in range(lane.size() - 1):
			var cell: Vector2i = lane[i]
			_road_dir[cell] = (lane[i + 1] as Vector2i) - cell
	queue_redraw()


func _installer_ambiance(taille: Vector2) -> void:
	ciel.size = taille
	if _ambiance == null:
		_ambiance = AmbianceSaison.new()
		# Le halo et la chaleur éclairent le sol ; les grains ont leur propre calque au-dessus.
		_ambiance.show_behind_parent = true
		add_child(_ambiance)
		_ambiance.placer_grains(ciel)
	_ambiance.installer(catalog.saisons.get(_carte, ""), taille, get_parent() as MapView)


func tour_affichee(cellule: Vector2i) -> TowerDto:
	for tour: TowerDto in _towers.values():
		if tour.cell == cellule:
			return tour
	return null


func show_towers(towers: Array[TowerDto]) -> void:
	_towers.clear()
	var effets: Dictionary = {}
	for tower: TowerDto in towers:
		_towers[tower.id] = tower
		# Le plateau d’essai peut modifier le même DTO en place.
		var etat: Dictionary = _tower_fx.get(tower.id, {})
		var niveau: int = etat.get("niveau", tower.level)
		if etat.is_empty() or niveau != tower.level:
			etat = {"niveau": tower.level, "aim": 0.0, "fired_at": -INF}
			if tower.level > niveau and tower.type != "WALL" and not MouvementReduit.actif:
				etat["promotion"] = _time
		effets[tower.id] = etat
	_tower_fx = effets
	if plateau != null:
		plateau.combat.montrer_tours(towers)
	queue_redraw()


## Tours suspendues par la crue (SeasonView) : estompées tant qu'elles le restent.
func set_dimmed_towers(ids: Array[String], alpha: float) -> void:
	_dimmed.clear()
	for id: String in ids:
		_dimmed[id] = true
	_dim_color = Color(1, 1, 1, alpha)
	queue_redraw()


## Cases dont la brume réduit la portée (SeasonView) : leurs tours portent un pictogramme.
func signaler_brume(cellules: Array[Vector2i]) -> void:
	_brume.clear()
	for cellule: Vector2i in cellules:
		_brume[cellule] = true
	queue_redraw()


## Un rempart n’a pas de portée à perdre : il ne porte pas la marque.
func tours_dans_la_brume() -> Array[Vector2i]:
	var cellules: Array[Vector2i] = []
	for tour: TowerDto in _towers.values():
		if tour.type != "WALL" and _brume.has(tour.cell):
			cellules.append(tour.cell)
	return cellules


## Case d'une tour affichée, (-1, -1) si elle n'y est pas.
func tower_cell(tower_id: String) -> Vector2i:
	var tower: TowerDto = _towers.get(tower_id)
	return tower.cell if tower != null else Vector2i(-1, -1)


## Renvoie le temps CPU cumulé de la vue depuis le dernier appel, puis le remet à zéro.
func take_cpu_usec() -> int:
	var value: int = _cpu_usec
	_cpu_usec = 0
	return value


## Nombre d'ennemis affichés (compteur de perf).
func enemy_count() -> int:
	return _player.current.enemies.size() if _player != null and _player.current != null and _player.playing else 0


# --- Rejeu d'un tick (GameScene.playWave → drawEnemies + drawEffects) --------

func _on_tick(tick: TickDto) -> void:
	var started: int = Time.get_ticks_usec()
	_replay_tick(tick)
	queue_redraw()
	_cpu_usec += Time.get_ticks_usec() - started


func _replay_tick(tick: TickDto) -> void:
	if plateau == null and tick.heros != null:
		var precedent: TickHerosDto = _player.previous.heros if _player.previous != null else null
		_heros.suivre(tick.heros, precedent, catalog.heros.get(tick.heros.id), _time)
	if plateau == null:
		_siege.recevoir(tick, _time, _player.previous == null)
	if _player.previous == null:
		for etat: Dictionary in _tower_fx.values():
			etat.erase("dernier_eclat")
		_gestes.clear()
		_allures.clear()
		_last_pos.clear()
		_types.clear()
	var attacking: Dictionary = {}
	for enemy_id: String in tick.attackers:
		attacking[enemy_id] = true
	var by_id: Dictionary = {}
	for enemy: EnemyStateDto in tick.enemies:
		by_id[enemy.id] = enemy
		_types[enemy.id] = enemy.type
		if plateau != null:
			continue
		var visee: TraceSiege = tick.visees.get(enemy.id)
		var visuel: EnemyVisual = catalog.combattant(enemy.type, enemy.id, _carte)
		_geste(enemy.id).suivre(visee, attacking.has(enemy.id), _time,
			GesteEnnemi.duree(enemy.type, _carte, visuel))
	# Le coup fatal est annoncé après la disparition de la cible.
	if _player.previous != null and not tick.deaths.is_empty():
		for precedent: EnemyStateDto in _player.previous.enemies:
			if tick.deaths.has(precedent.id):
				by_id[precedent.id] = precedent
	if tick.heros != null and not tick.heros.cible.is_empty():
		# À l'instant de l'impact, l'interpolation part encore de la pose précédente.
		var cible: EnemyStateDto = by_id.get(tick.heros.cible)
		if _last_pos.has(tick.heros.cible):
			_spawn_impact("heavy", _last_pos[tick.heros.cible], 0.85, 0)
		elif cible != null:
			_spawn_impact("heavy", cible.pos, 0.85, 0)
	_jouer_sons_siege(tick)
	# Morts : animation de mort sur place. Arrivés au château : brève attaque puis disparition.
	for enemy_id: String in tick.deaths:
		# Hauteur selon le gabarit, avec un léger aléa pour éviter la répétition.
		var pitch: float = float(DEATH_PITCH.get(str(_types.get(enemy_id, "")), 1.0)) * randf_range(0.95, 1.05)
		_sound("enemy_death", 0.7, pitch, 55)
		if plateau == null:
			_start_leaving(enemy_id, "die")
	for enemy_id: String in tick.reached_castle:
		if plateau == null:
			_start_leaving(enemy_id, "attack")
	for enemy: EnemyStateDto in tick.enemies:
		_last_pos[enemy.id] = enemy.pos
	for tower_id: String in tick.destroyed_towers:
		# Feu de destruction à l'emplacement de la tour, avant de la retirer.
		var destroyed: TowerDto = _towers.get(tower_id)
		if destroyed != null:
			_spawn_impact("destroy", Vector2(destroyed.cell), 1.8, 0.0)
		_towers.erase(tower_id)
		_tower_fx.erase(tower_id)
	_play_effects(tick, by_id)


func _start_leaving(enemy_id: String, kind: String) -> void:
	if not _last_pos.has(enemy_id):
		return
	var type: String = str(_types.get(enemy_id, ""))
	var visual: EnemyVisual = catalog.combattant(type, enemy_id, _carte)
	var allure: AllureEnnemi = _allures.get(enemy_id)
	_allures.erase(enemy_id)
	_types.erase(enemy_id)
	_gestes.erase(enemy_id)
	if visual.texture() == null:
		return
	var dying: bool = kind == "die"
	# L’agonie se joue là où l’ennemi était affiché, en vol compris.
	var centre: Vector2 = Grid.grid_to_local(_last_pos[enemy_id])
	var sol: float = centre.y
	if allure != null:
		sol = allure.centre.y
		centre = allure.centre + Vector2.UP * GesteEnnemi.hauteur_vol(type, enemy_id, _carte, _time)
	_dying.append({
		"visual": visual, "gauche": allure != null and allure.a_gauche, "centre": centre,
		"depth": _unit_depth(sol / Grid.CELL_SIZE + 0.25), "since": _time,
		"frames": visual.die_frames if dying else visual.attack_frames,
		"fps": visual.die_fps if dying else visual.attack_fps,
		"loop": not dying,
		"until": visual.die_duration() if dying else REACHED_SECONDS,
	})
	_last_pos.erase(enemy_id)


func _jouer_sons_siege(tick: TickDto) -> void:
	if not tick.tirs_chateau.is_empty():
		_sound("shoot_arrow", 0.8, 1, 45)
	for id: String in tick.visees:
		var trace: TraceSiege = tick.visees[id]
		if _player.previous != null and _player.previous.visees.has(id) and _player.previous.visees[id].genre == trace.genre:
			continue
		match trace.type:
			"CHARIOT":
				_sound("shoot_frost", 0.55, 1, 240)
			"TROLL":
				_sound("catapult_impact", 0.55, 0.72, 200)
			_:
				if trace.genre == "CONTACT":
					_sound("impact_hit", 0.4, 1, 160)


## Tirs du tick, comme GameScene.drawEffects : un seul tir visible par tour et par tick.
func _play_effects(tick: TickDto, enemies: Dictionary) -> void:
	for id: String in tick.tirs_chateau:
		var cible: EnemyStateDto = enemies.get(id)
		if cible != null:
			_lancer("castle", 1, Grid.grid_to_local(_chateau - Vector2(0, 0.6)), cible.pos)
	var fired: Dictionary = {}
	for hit: HitDto in tick.hits:
		var tower: TowerDto = _towers.get(hit.tower_id)
		var enemy: EnemyStateDto = enemies.get(hit.enemy_id)
		if tower == null or enemy == null or fired.has(hit.tower_id):
			continue
		var origine: Vector2 = _weapon_pivot(tower)
		var cible: Vector2 = Grid.grid_to_local(enemy.pos)
		var state: Dictionary = _tower_fx[tower.id]
		fired[tower.id] = true
		state["fired_at"] = _time
		if tower.type == "MAGE":
			var dernier: int = int(state.get("dernier_eclat", -3))
			if tick.tick < dernier or tick.tick - dernier >= 3:
				state["dernier_eclat"] = tick.tick
				_sound("shoot_mage", 0.32, 1.0, 300)
				_spawn_impact("fireball", enemy.pos, 0.85 + tower.level * 0.1, 0, tower.level)
			_rayons.append({"origine": origine + Vector2.UP * 2, "cible": cible,
				"debut": _time, "niveau": tower.level})
			continue
		state["aim"] = (cible - origine).angle() + PI / 2.0
		var diametre: float = 0.0
		if tower.type == "CATAPULT":
			_sound("shoot_catapult", 0.8, 1.0, 95)
			diametre = maxf(1.2, tower.splash_radius * 2)
		else:
			# Un peu de variation sur le bois évite les salves mécaniquement identiques.
			if tower.type == "BALLISTA":
				_sound("shoot_bolt", 0.78, randf_range(0.97, 1.03), 75)
			else:
				_sound("shoot_arrow", 0.72, randf_range(0.96, 1.04), 60)
		_lancer(tower.type, tower.level, origine, enemy.pos, diametre)


func _lancer(type: String, niveau: int, depart: Vector2, cellule: Vector2, diametre: float = 0) -> void:
	var arrivee: Vector2 = Grid.grid_to_local(cellule)
	var impact: String = "firearrow"
	if type == "CATAPULT":
		impact = "explosion"
	elif type == "BALLISTA":
		impact = "heavy"
	_projectiles.append({"type": type, "niveau": niveau, "from": depart, "to": arrivee, "since": _time,
		"impact": impact, "impact_at": cellule, "impact_scale": diametre if diametre > 0 else 0.87 + niveau * 0.08,
		"impact_angle": rad_to_deg((arrivee - depart).angle()), "duree": EffetsTir.duree_vol(type)})


func _sound(sound: String, level: float, rate: float, gap_ms: int) -> void:
	if not play_sounds:
		return
	if bruitages_rapides != null and not bruitages_rapides.laisser_passer(sound, gap_ms, Time.get_ticks_msec()):
		return
	Sound.play(sound, level, rate, gap_ms)


func _spawn_impact(key: String, cell_pos: Vector2, scale_cells: float, angle_deg: float, niveau: int = 1,
		debut: float = -1.0) -> void:
	if IMPACT_SOUNDS.has(key):
		var sound: Array = IMPACT_SOUNDS[key]
		_sound(str(sound[0]), float(sound[2]), 1.0, int(sound[1]))
	if plateau != null:
		return
	_impacts.append({"type": key, "niveau": niveau, "at": Grid.grid_to_local(cell_pos), "size": Grid.CELL_SIZE * scale_cells,
		"angle": deg_to_rad(angle_deg), "since": _time if debut < 0 else debut})


# --- Animation -----------------------------------------------------------------

func _process(delta: float) -> void:
	if _player != null and _player.est_en_pause():
		return
	var started: int = Time.get_ticks_usec()
	_animate(delta)
	_cpu_usec += Time.get_ticks_usec() - started


func _animate(delta: float) -> void:
	_time += delta
	for etat: Dictionary in _tower_fx.values():
		if etat.has("promotion") and _time - float(etat.promotion) >= EffetsTir.DUREE_PROMOTION:
			etat.erase("promotion")
	while _explosions < 6 and _time >= _chute + _explosions * 0.11:
		_spawn_impact("bigboom", _chateau + Vector2(randf_range(-1, 1), randf_range(-0.8, 0.8)), 2.6, 0)
		_explosions += 1
	_rayons.assign(_rayons.filter(func(rayon: Dictionary) -> bool:
		return _time - float(rayon["debut"]) < 0.142))
	var arrived: Array[Dictionary] = []
	for p: Dictionary in _projectiles:
		if _time - float(p["since"]) >= float(p.duree):
			arrived.append(p)
	for p: Dictionary in arrived:
		_projectiles.erase(p)
		# L’arrivée peut tomber entre deux images, notamment après un ralentissement.
		var arrivee: float = float(p.since) + float(p.duree)
		_spawn_impact(p.impact, p.impact_at, p.impact_scale, p.impact_angle, p.niveau, arrivee)
	_impacts.assign(_impacts.filter(func(fx: Dictionary) -> bool:
		return _time - float(fx["since"]) < EffetsTir.duree_impact(fx.type)))
	_dying.assign(_dying.filter(func(fx: Dictionary) -> bool:
		return _time - float(fx["since"]) < float(fx["until"])))
	# Le décor animé (portails) et les tours en action demandent un rendu continu.
	queue_redraw()


# --- Rendu (un seul _draw, trié par profondeur comme les GameObjects Phaser) ---

func _draw() -> void:
	var started: int = Time.get_ticks_usec()
	if plateau == null:
		_render()
	else:
		_dessiner_reperes()
	apercu.dessiner(self, _towers)
	placer_repere(Transform2D.IDENTITY)
	_cpu_usec += Time.get_ticks_usec() - started


func placer_repere(transformation: Transform2D) -> void:
	_repere = transformation
	draw_set_transform_matrix(_repere)


func _dessiner_reperes() -> void:
	var combat: CombatHd = plateau.combat
	var touche: bool = _time - _chateau_touche < DUREE_ECLAT_CHATEAU and not MouvementReduit.actif
	combat.teinter_palais(TEINTE_ECLAT_CHATEAU if touche else Color.WHITE)
	for tour: TowerDto in _towers.values():
		var teinte: Color = apercu.teinte(tour)
		if _dimmed.has(tour.id):
			teinte *= _dim_color
		var mur: bool = tour.type == "WALL"
		placer_repere(plateau.repere(tour.cell, not mur))
		if mur:
			dessiner_tour(tour, teinte)
		else:
			combat.teinter_tour(tour.id, teinte)
		var centre: Vector2 = Grid.cell_center(tour.cell)
		var haut: float = centre.y - (18 if mur else defenses.taille.y - 12)
		var abimee: bool = tour.max_hp > 0 and tour.hp < tour.max_hp
		if abimee:
			_draw_bar({"x": centre.x, "y": haut, "w": Grid.CELL_SIZE * 0.8, "ratio": float(tour.hp) / tour.max_hp})
		if tour.level >= 2 and not mur:
			_dessiner_niveau(tour.level, Vector2(centre.x, haut - (9 if abimee else 3)))
		if _brume.has(tour.cell) and not mur:
			MarqueBrume.dessiner(self, tour.cell)
		var etat: Dictionary = _tower_fx[tour.id]
		if etat.has("promotion"):
			EffetsTir.promotion(self, centre + Vector2.DOWN * 14, tour.type, tour.level, (_time - float(etat.promotion)) / EffetsTir.DUREE_PROMOTION)
		if _player.playing and _player.current != null and tour.id in _player.current.tours_etourdies:
			draw_rect(Grid.cell_rect(tour.cell), Color("64748b", 0.55))


func _render() -> void:
	if catalog == null:
		return
	var items: Array[Dictionary] = []
	if _decor != null:
		for item: DecorSet.Item in _decor.items:
			items.append({"depth": item.depth, "decor": item})
	for tower: TowerDto in _towers.values():
		var visual: TowerVisual = catalog.tower(tower.type)
		var foot: float = 0.5 if visual.centered_on_road else 1.0
		items.append({"depth": _unit_depth(tower.cell.y + foot), "tower": tower})
	var positions: Dictionary = {}
	if _player != null and _player.current != null and _player.playing:
		positions = _player.enemy_positions()
		var heros: TickHerosDto = _player.current.heros
		if heros != null:
			var lieu: Vector2 = heros.position
			if _player.previous != null and _player.previous.heros != null:
				lieu = _player.previous.heros.position.lerp(lieu, _player.alpha())
			var decalage: Vector2 = _heros.decalage_esquive(_time)
			var profondeur: float = _unit_depth(lieu.y + 0.76 + decalage.y / Grid.CELL_SIZE)
			items.append({"depth": profondeur, "heros": heros, "centre": Grid.grid_to_local(lieu) + decalage})
		for enemy: EnemyStateDto in _player.current.enemies:
			var pos: Vector2 = positions.get(enemy.id, enemy.pos)
			var allure: AllureEnnemi = _suivre_allure(enemy, Grid.grid_to_local(pos))
			items.append({"depth": _unit_depth(allure.centre.y / Grid.CELL_SIZE + 0.25), "enemy": enemy, "allure": allure})
	for fx: Dictionary in _dying:
		items.append({"depth": fx["depth"], "dying": fx})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["depth"]) < float(b["depth"]))

	# Ombres et particules au sol (profondeur 0 du web), sous tout ce qui est trié.
	for item: Dictionary in items:
		var chevalier: EnemyStateDto = item.get("enemy")
		if chevalier != null and chevalier.type == "DARK_KNIGHT":
			var moment: float = LevitationChevalier.instant(_time, chevalier.id)
			LevitationChevalier.dessiner_sol(self, (item["allure"] as AllureEnnemi).centre, moment)

	var bars: Array[Dictionary] = []
	for item: Dictionary in items:
		if item.has("decor"):
			_draw_decor(item["decor"])
		elif item.has("tower"):
			var tower: TowerDto = item["tower"]
			var teinte: Color = apercu.teinte(tower)
			if _dimmed.has(tower.id):
				teinte *= _dim_color
			var top: float = dessiner_tour(tower, teinte)
			var abimee: bool = tower.max_hp > 0 and tower.hp < tower.max_hp
			if tower.level >= 2 and not catalog.tower(tower.type).centered_on_road:
				var hauteur: float = top - (13 if abimee else 7)
				_dessiner_niveau(tower.level, Vector2(Grid.cell_center(tower.cell).x, hauteur))
			if abimee:
				var x: float = Grid.cell_center(tower.cell).x
				bars.append({"x": x, "y": top - BAR_GAP, "w": Grid.CELL_SIZE * 0.8, "ratio": float(tower.hp) / tower.max_hp})
		elif item.has("heros"):
			_dessiner_heros(item["heros"], item["centre"], bars)
		elif item.has("enemy"):
			var enemy: EnemyStateDto = item["enemy"]
			var visual: EnemyVisual = catalog.combattant(enemy.type, enemy.id, _carte)
			var allure: AllureEnnemi = item["allure"]
			var center: Vector2 = allure.centre + Vector2.UP * GesteEnnemi.hauteur_vol(enemy.type, enemy.id, _carte, _time)
			_draw_enemy(enemy, visual, center, allure)
			bars.append({"x": center.x, "y": maxf(2, center.y - Grid.CELL_SIZE * visual.bar_radius_cells - BAR_GAP),
				"w": Grid.CELL_SIZE * visual.bar_cells, "ratio": float(enemy.hp) / maxf(1.0, float(enemy.max_hp))})
		elif item.has("dying"):
			_draw_leaving(item["dying"])
	if _player != null and _player.playing and _player.current != null:
		for id: String in _player.current.tours_etourdies:
			if _towers.has(id):
				var case_tour: Rect2 = Grid.cell_rect(tower_cell(id))
				draw_rect(case_tour, Color("64748b", 0.55))
				draw_rect(case_tour.grow(-2), Color("94a3b8", 0.9), false, 2)
	for cellule: Vector2i in tours_dans_la_brume():
		MarqueBrume.dessiner(self, cellule)
	# Les tours au premier plan ne doivent pas masquer les frappes de siège.
	_siege.dessiner_ondes(_time)
	for frappe: Callable in _frappes:
		frappe.call()
	_frappes.clear()
	for tour: TowerDto in _towers.values():
		var etat: Dictionary = _tower_fx[tour.id]
		if etat.has("promotion"):
			var pied: Vector2 = Grid.cell_center(tour.cell) + Vector2.DOWN * 18
			EffetsTir.promotion(self, pied, tour.type, tour.level, (_time - float(etat.promotion)) / EffetsTir.DUREE_PROMOTION)
	for rayon: Dictionary in _rayons:
		_dessiner_rayon(rayon)
	for bar: Dictionary in bars:
		_draw_bar(bar)
	for p: Dictionary in _projectiles:
		EffetsTir.projectile(self, p, (_time - float(p.since)) / float(p.duree))
	for fx: Dictionary in _impacts:
		EffetsTir.impact(self, fx, (_time - float(fx.since)) / EffetsTir.duree_impact(fx.type))


func _dessiner_rayon(rayon: Dictionary) -> void:
	EffetsTir.rayon_magique(self, rayon.origine, rayon.cible, rayon.niveau,
		(_time - float(rayon.debut)) / 0.142)


func _dessiner_niveau(niveau: int, centre: Vector2) -> void:
	for i: int in niveau:
		var point: Vector2 = centre + Vector2((i - (niveau - 1) * 0.5) * 7, 0)
		var etoile: PackedVector2Array = PackedVector2Array()
		for j: int in 8:
			etoile.append(point + Vector2.RIGHT.rotated(j * PI / 4) * (4 if j % 2 == 0 else 1.6))
		draw_colored_polygon(etoile, Color("f2c94c"))
		etoile.append(etoile[0])
		draw_polyline(etoile, Color("3a2a10"), 1)


func _dessiner_heros(etat: TickHerosDto, centre: Vector2, barres: Array[Dictionary]) -> void:
	var pose: Texture2D = _heros.texture(_time)
	if pose == null:
		return
	var pied: Vector2 = (centre + Vector2.DOWN * Grid.CELL_SIZE * 0.25).round()
	draw_set_transform(pied, 0, Vector2(-1 if _heros.droite else 1, 1))
	draw_texture(pose, Vector2(-40, -62))
	draw_set_transform_matrix(_repere)
	if etat.pv > 0:
		barres.append({"x": pied.x, "y": pied.y - 46 - BAR_GAP, "w": Grid.CELL_SIZE * 0.8,
			"ratio": float(etat.pv) / etat.pv_max})


func _unit_depth(foot_cell_y: float) -> float:
	return DEPTH_UNITS + foot_cell_y / 100.0


## Rangées de la forteresse exportée, selon les PV reçus (duchy.ts).
func afficher_etat_chateau(pv: int, maximum: int) -> void:
	if plateau != null:
		plateau.combat.afficher_etat_palais(pv, maximum)
	if pv < _pv_chateau:
		_chateau_touche = _time
	_pv_chateau = pv
	_usure = 0
	if pv > 0:
		_chute = INF
	if maximum <= 0 or pv >= maximum:
		return
	if pv <= 0:
		_usure = 4
		if is_inf(_chute):
			_chute = _time
			_explosions = 0
	elif pv * 3 <= maximum:
		_usure = 3
	elif pv * 3 <= 2 * maximum:
		_usure = 2
	else:
		_usure = 1


func teinte_chateau(chateau: DecorSet.Item) -> Color:
	var teinte: Color = chateau.modulate
	if _time - _chateau_touche < DUREE_ECLAT_CHATEAU and not MouvementReduit.actif:
		teinte *= TEINTE_ECLAT_CHATEAU
	teinte.a *= apercu.opacite_chateau(chateau)
	return teinte


func _pose_chateau() -> int:
	return 0 if MouvementReduit.actif else int(_time * 10) % 12


func _draw_decor(item: DecorSet.Item) -> void:
	var cadre: Rect2 = item.frame_at(_time)
	var teinte: Color = item.modulate
	if item.chateau:
		cadre = TextureCache.frame_rect(item.texture, Vector2i(item.frame.size), _usure * 12 + _pose_chateau())
		teinte = teinte_chateau(item)
	_draw_region(item.texture, cadre, item.position, item.size, item.origin, item.rotation,
		item.flip_x, item.flip_y, teinte)


## Dessine une tour (placeTowerParts) et renvoie le haut de son sprite (pour la barre de vie).
func dessiner_tour(tower: TowerDto, tint: Color) -> float:
	var visual: TowerVisual = catalog.tower(tower.type)
	var origin: Vector2 = Grid.cell_origin(tower.cell)
	var width: float = Grid.CELL_SIZE * visual.width_cells
	var center_x: float = origin.x + Grid.CELL_SIZE * 0.5
	var foot_y: float = origin.y + Grid.CELL_SIZE - 1.0
	var state: Dictionary = _tower_fx.get(tower.id, {})

	if visual.centered_on_road and visual.base_texture() != null:
		var tex: Texture2D = visual.base_texture()
		var size: Vector2 = Vector2(width, width * tex.get_height() / tex.get_width())
		var dir: Vector2i = _road_dir_at(tower.cell)
		var angle: float = -90.0 if dir.x > 0 else 90.0 if dir.x < 0 else 180.0 if dir.y < 0 else 0.0
		_draw_region(tex, Rect2(Vector2.ZERO, tex.get_size()), Grid.cell_center(tower.cell), size, Vector2(0.5, 0.5), deg_to_rad(angle),
			false, false, tint)
		return origin.y

	var ligne: int = defenses.ligne(tower.type, tower.level)
	if ligne >= 0:
		return _dessiner_defense(tower, visual, ligne, Vector2(center_x, foot_y), state, tint)

	return _draw_tower_fallback(tower, visual, tint)


func _dessiner_defense(tour: TowerDto, visuel: TowerVisual, ligne: int, pied: Vector2,
		etat: Dictionary, teinte: Color) -> float:
	var taille: Vector2 = Vector2(defenses.taille)
	var image: int = (int(_time * 8) + tour.cell.x * 7 + tour.cell.y * 3) % defenses.images
	if MouvementReduit.actif:
		image = 0
	var ecoule: float = _time - float(etat.get("fired_at", -INF))
	var canalise: bool = tour.type == "MAGE" and ecoule < visuel.duree_tir
	var socle: int = ligne + defenses.decalage if canalise else ligne
	_draw_region(defenses.texture, defenses.cadre(socle, image), pied, taille, Vector2(0.5, 1), 0, false, false, teinte)
	if tour.type != "MAGE":
		var tir: int = 0
		if ecoule < visuel.duree_tir and not MouvementReduit.actif:
			tir = int(defenses.images * ecoule / visuel.duree_tir)
		_draw_region(defenses.texture, defenses.cadre(ligne + defenses.decalage, tir),
			_weapon_pivot(tour), taille, Vector2(0.5, 0.5), float(etat.get("aim", 0)), false, false, teinte)
	return pied.y - taille.y + maxf(0, defenses.pivot(tour.type, tour.level) - 20)


func _weapon_pivot(tower: TowerDto) -> Vector2:
	var pied: Vector2 = Grid.cell_center(tower.cell) + Vector2.DOWN * (Grid.CELL_SIZE * 0.5 - 1)
	if defenses.ligne(tower.type, tower.level) < 0:
		return Grid.cell_center(tower.cell)
	return pied + Vector2.UP * (defenses.taille.y - defenses.pivot(tower.type, tower.level))


func _road_dir_at(cell: Vector2i) -> Vector2i:
	if _road_dir.has(cell):
		return _road_dir[cell]
	for dy: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			var near: Vector2i = cell + Vector2i(dx, dy)
			if _road_dir.has(near):
				return _road_dir[near]
	return Vector2i.ZERO


func _draw_tower_fallback(tower: TowerDto, visual: TowerVisual, tint: Color) -> float:
	var side: float = Grid.CELL_SIZE * 0.7
	var center: Vector2 = Grid.cell_center(tower.cell)
	draw_rect(Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), visual.color * tint)
	if not visual.short_label.is_empty():
		var font: Font = ThemeDB.fallback_font
		var text_size: Vector2 = font.get_string_size(visual.short_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.3), visual.short_label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, label_color * tint)
	return center.y - side * 0.5


func _geste(id: String) -> GesteEnnemi:
	if not _gestes.has(id):
		_gestes[id] = GesteEnnemi.new(_time)
	return _gestes[id]


## Sens, appui et foulée de l’ennemi pour cette image, créés à sa première apparition.
func _suivre_allure(enemy: EnemyStateDto, sol: Vector2) -> AllureEnnemi:
	var allure: AllureEnnemi = _allures.get(enemy.id)
	if allure == null:
		var sens: Vector2i = _road_dir.get(Vector2i(enemy.pos.round()), Vector2i.ZERO)
		allure = AllureEnnemi.new(sol, sens.x < 0)
		_allures[enemy.id] = allure
	var geste: GesteEnnemi = _geste(enemy.id)
	var sans_appui: bool = GesteEnnemi.est_dragon(enemy.type, _carte) or GesteEnnemi.vole(enemy.type, _carte)
	allure.avancer(sol, _time, geste.visee, geste.pose(_time, catalog.combattant(enemy.type, enemy.id, _carte)),
		enemy.type, sans_appui)
	return allure


func _draw_enemy(enemy: EnemyStateDto, visual: EnemyVisual, center: Vector2, allure: AllureEnnemi) -> void:
	var tex: Texture2D = visual.texture()
	if tex == null:
		draw_circle(center, Grid.CELL_SIZE * visual.radius_cells, visual.color)
		return
	var geste: GesteEnnemi = _geste(enemy.id)
	var taille: Vector2 = Vector2(allure.largeur, 1) * Grid.CELL_SIZE * visual.display_cells
	var position_image: Vector2 = center + Vector2(0, Grid.CELL_SIZE * visual.offset_cells)
	var frappe: bool = geste.visee != null and not visual.origines.is_empty()
	if frappe and GesteEnnemi.est_dragon(enemy.type, _carte):
		_dessiner_dragon(geste, visual, position_image, allure)
		return
	_draw_region(tex, visual.frame_rect(geste.image(_time, visual, allure)), position_image, taille,
		Vector2.ONE * 0.5, 0, allure.a_gauche)
	if not frappe:
		return
	var pose: float = geste.pose(_time, visual)
	var depart: Vector2 = position_image + GesteEnnemi.main(enemy.type, visual, allure, pose)
	_frappes.append(_siege.frapper.bind(geste.visee, visual.variante, GesteEnnemi.pose_effet(enemy.type, pose), depart,
		GesteEnnemi.echelle(visual), allure.a_gauche, Vector2.ZERO))


func _dessiner_dragon(geste: GesteEnnemi, visual: EnemyVisual, centre: Vector2, allure: AllureEnnemi) -> void:
	var pose: float = DragonSolaire.pose_du_souffle(geste.ecoule(_time), visual.attack_fps)
	var image: int = GesteEnnemi.image_dragon(visual, allure, pose)
	if not GesteEnnemi.cou_dresse(allure, pose):
		var taille: Vector2 = Vector2(allure.largeur, 1) * Grid.CELL_SIZE * visual.display_cells
		_draw_region(visual.texture(), visual.frame_rect(image), centre, taille, Vector2.ONE * 0.5, 0, allure.a_gauche)
		return
	var tete: DragonSolaire = geste.tete(allure.a_gauche)
	var visee: Vector2 = Grid.grid_to_local(geste.visee.cible) + EffetsSiege.VISEE_GARDIEN
	var echelle: float = GesteEnnemi.echelle(visual)
	tete.viser(visee - centre, allure.a_gauche, 7.0 if MouvementReduit.actif else pose, echelle)
	var gueule: Vector2 = tete.dessiner(self, visual, centre, allure.a_gauche, image)
	_frappes.append(_siege.frapper.bind(geste.visee, visual.variante, pose, gueule, echelle, allure.a_gauche, tete.direction))


func _draw_leaving(fx: Dictionary) -> void:
	var visual: EnemyVisual = fx["visual"]
	var frame: int = EnemyVisual.anim_frame(fx["frames"], float(fx["fps"]), _time - float(fx["since"]), bool(fx["loop"]))
	var side: float = Grid.CELL_SIZE * visual.display_cells
	var center: Vector2 = fx["centre"]
	_draw_region(visual.texture(), visual.frame_rect(frame), center + Vector2(0, Grid.CELL_SIZE * visual.offset_cells),
		Vector2(side, side), Vector2(0.5, 0.5), 0, fx["gauche"])


func _draw_bar(bar: Dictionary) -> void:
	var ratio: float = clampf(float(bar["ratio"]), 0.0, 1.0)
	var x: float = float(bar["x"]) - float(bar["w"]) * 0.5
	var y: float = bar["y"]
	draw_rect(Rect2(x, y, bar["w"], BAR_HEIGHT), BAR_BACK)
	draw_rect(Rect2(x, y, float(bar["w"]) * ratio, BAR_HEIGHT), BAR_OK if ratio > 0.3 else BAR_LOW)


## Dessine une zone de texture comme un GameObject Phaser : position, taille
## affichée, ancrage (origin, fraction de la taille), rotation, miroirs, teinte.
func _draw_region(texture: Texture2D, source: Rect2, at: Vector2, size: Vector2, origin: Vector2,
		rotation: float = 0.0, flip_x: bool = false, flip_y: bool = false, modulate: Color = Color.WHITE) -> void:
	if texture == null:
		return
	var miroir: Vector2 = Vector2(-1.0 if flip_x else 1.0, -1.0 if flip_y else 1.0)
	draw_set_transform_matrix(_repere * Transform2D(rotation, miroir, 0.0, at))
	draw_texture_rect_region(texture, Rect2(-size * origin, size), source, modulate)
	draw_set_transform_matrix(_repere)
