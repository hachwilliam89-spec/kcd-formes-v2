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
## Cadence d'un tick rejoué (TickPlayer) : sert à la durée de vol des projectiles (70 % d'un tick).
const PROJECTILE_FLIGHT: float = TickPlayer.TICK_SECONDS * 0.7
## Délai d'attaque d'un ennemi arrivé au château avant de disparaître.
const REACHED_SECONDS: float = 0.6
const BAR_HEIGHT: float = 4.0
const BAR_GAP: float = 6.0
const BAR_OK: Color = Color("22c55e")
const BAR_LOW: Color = Color("ef4444")
const BAR_BACK: Color = Color(0, 0, 0, 0.5)
## Bruitage des impacts (IMPACT_SFX du web) : [son, intervalle mini en ms, volume].
## Pas de son pour l'éclat du Mage ni la flèche : leur tir porte déjà l'action.
const IMPACT_SOUNDS: Dictionary = {
	"explosion": ["catapult_impact", 60, 1.0],
	"destroy": ["tower_destroy", 60, 1.0],
	"bigboom": ["explosion", 40, 1.0],
	"heavy": ["impact_hit", 70, 1.0],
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

var defenses: Fortifications = Fortifications.new()
var _taille_carte: Vector2
var _carte: String
var _gauche: Dictionary = {}
var _positions_heros: Array[TickHerosDto] = []
var _animations: Dictionary[String, AnimationHeros] = {}
var _poses: Dictionary[String, SpriteFrames] = {}
var _player: TickPlayer
var _usure: int = 0
var _decor: DecorSet
var _road_dir: Dictionary = {}       # Vector2i → Vector2i (sens de déplacement des ennemis)
var _towers: Dictionary = {}         # id → TowerDto
var _tower_fx: Dictionary = {}       # id → {aim, fired_at, channeling, channel_at}
var _enemy_fx: Dictionary = {}       # id → {state, since}
var _last_pos: Dictionary = {}       # id ennemi → Vector2 (cases)
var _types: Dictionary = {}          # id ennemi → type
const DUREE_FRAPPE: float = 0.62
var _frappes: Array[Dictionary] = []
var _sorts: Array[Dictionary] = []
var _rayons: Array[Dictionary] = []
var _dying: Array[Dictionary] = []   # {visual, pos, since, frames, fps}
var _projectiles: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
## Tours suspendues par la crue (id → true) : dessinées estompées.
var _dimmed: Dictionary = {}
var _dim_color: Color = Color.WHITE
var _time: float = 0.0
var _seuil: Dictionary = {}
var _phase_dragon: String = ""
var _cible_dragon: String = ""
var _instant_dragon: float = -INF
var _phase_solaire: String = ""
var _debut_phase: float = -INF
var _zone_solaire: Array[Vector2] = []
var _origine_phase: Vector2
## Temps CPU passé dans cette vue (rejeu + animation + dessin), en µs, cumulé
## depuis la dernière lecture (banc de perf : take_cpu_usec).
var _cpu_usec: int = 0


func bind(player: TickPlayer) -> void:
	_player = player
	_player.tick_played.connect(_on_tick)


## Décor exporté (peut être null) et sens de la route (orientation des murs).
func setup(layout: MapLayoutDto, decor: DecorSet) -> void:
	_carte = layout.id
	_taille_carte = Grid.map_size(layout.size())
	catalog.charger_planches()
	defenses.charger(catalog.fortifications, catalog.saisons.get(_carte, "desert"))
	_decor = decor
	_road_dir.clear()
	for lane: Array in layout.lane_paths:
		for i: int in range(lane.size() - 1):
			var cell: Vector2i = lane[i]
			_road_dir[cell] = (lane[i + 1] as Vector2i) - cell
	queue_redraw()


func montrer_escouade(etat: GameStateDto) -> void:
	_phase_solaire = ""
	_phase_dragon = ""
	_seuil = etat.seuil if etat != null else {}
	_positions_heros = []
	_animations.clear()
	_poses.clear()
	if etat != null:
		_positions_heros = etat.positions
		for fiche: GameStateDto.FicheHeros in etat.escouade:
			_animations[fiche.id] = AnimationHeros.new()
			_poses[fiche.id] = catalog.poses_heros(fiche.id, fiche.grade)
		for membre: TickHerosDto in _positions_heros:
			_animations[membre.id].suivre(membre, null, _poses[membre.id], _time)
	queue_redraw()


func _precedent(id: String) -> TickHerosDto:
	return _player.previous.heros.get(id) if _player.previous != null else null


func show_towers(towers: Array[TowerDto]) -> void:
	_towers.clear()
	for tower: TowerDto in towers:
		_towers[tower.id] = tower
		if not _tower_fx.has(tower.id):
			_tower_fx[tower.id] = {"aim": 0.0, "fired_at": -INF, "channeling": false, "channel_at": 0.0}
	queue_redraw()


## Tours suspendues par la crue (SeasonView) : estompées tant qu'elles le restent.
func set_dimmed_towers(ids: Array[String], alpha: float) -> void:
	_dimmed.clear()
	for id: String in ids:
		_dimmed[id] = true
	_dim_color = Color(1, 1, 1, alpha)
	queue_redraw()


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
	_cpu_usec += Time.get_ticks_usec() - started


func _replay_tick(tick: TickDto) -> void:
	var acteur: String = ""
	if not tick.dragon.is_empty():
		_seuil = tick.dragon["seuil"]
		_phase_dragon = str(tick.dragon["phase"])
		_cible_dragon = str(tick.dragon["heros"])
		_instant_dragon = _time
		if _phase_dragon in ["SOUFFLE", "TRAIT"]:
			_spawn_impact("fireball", tick.heros[_cible_dragon].position, 1.9, 0)
			_sound("explosion", 0.7, 0.85, 180)
		elif _phase_dragon in ["FRAPPE", "RUPTURE", "FERMETURE"]:
			acteur = _cible_dragon
			_spawn_impact("bigboom", _entree(), 2.4, 0)
	var zahir: TickHerosDto = tick.heros.get("zahir")
	if zahir != null and not zahir.phase.is_empty():
		_phase_solaire = zahir.phase
		if zahir.phase == "SEISME":
			_sound("explosion", 0.85, 0.72, 200)
		elif zahir.phase == "SOLEIL":
			_sound("shoot_mage", 0.8, 0.85, 120)
		else:
			_sound("impact_hit", 0.9, 1.35, 100)
		_debut_phase = _time
		_zone_solaire.clear()
		for point: Vector2 in zahir.cibles:
			_zone_solaire.append(Grid.grid_to_local(point))
			if zahir.phase == "SOLEIL":
				_spawn_impact("bigboom", point, 1.7, 0)
			elif zahir.phase == "LAMES":
				_spawn_impact("heavy", point, 2.0, -35)
		acteur = {"SEISME": "zahir", "SOLEIL": "idriss", "LAMES": "nayla"}[_phase_solaire]
		_origine_phase = Grid.grid_to_local(tick.heros[acteur].position)
	for heros: TickHerosDto in tick.heros.values():
		_animations[heros.id].suivre(heros, _precedent(heros.id), _poses[heros.id], _time, acteur == heros.id)
	var attacking: Dictionary = {}
	for enemy_id: String in tick.attackers:
		attacking[enemy_id] = true
	var by_id: Dictionary = {}
	for enemy: EnemyStateDto in tick.enemies:
		var avant: Vector2 = _last_pos.get(enemy.id, enemy.pos)
		if not is_equal_approx(avant.x, enemy.pos.x):
			_gauche[enemy.id] = enemy.pos.x < avant.x
		by_id[enemy.id] = enemy
		_types[enemy.id] = enemy.type
		var wanted: String = "attack" if attacking.has(enemy.id) else "walk"
		var fx: Dictionary = _enemy_fx.get(enemy.id, {})
		if fx.is_empty() or str(fx["state"]) != wanted:
			_enemy_fx[enemy.id] = {"state": wanted, "since": _time}
	# Le coup fatal est annoncé après la disparition de la cible.
	if _player.previous != null and not tick.deaths.is_empty():
		for precedent: EnemyStateDto in _player.previous.enemies:
			if tick.deaths.has(precedent.id):
				by_id[precedent.id] = precedent
	for heros: TickHerosDto in tick.heros.values():
		var id_cible := heros.cible if not heros.cible.is_empty() else heros.cible_visee
		if id_cible.is_empty():
			continue
		var cible: EnemyStateDto = by_id.get(id_cible)
		if cible == null:
			continue
		var point: Vector2 = _last_pos.get(id_cible, cible.pos)
		var precedent_heros := _precedent(heros.id)
		var depart := heros.position if precedent_heros == null else precedent_heros.position
		var origine := Grid.grid_to_local(depart) + _formation(heros.id)
		var direction := Grid.grid_to_local(point) - origine
		_animations[heros.id].orienter(direction, heros.id)
		if heros.cible.is_empty():
			if heros.id == "idriss":
				_sorts.append({"source": origine + Vector2.UP * 21, "id": id_cible,
					"debut": _time, "duree": heros.preparation})
				_sound("shoot_mage", 0.55, 1.2, 150)
			continue
		_frappes.append({"id": heros.id, "cible": Grid.grid_to_local(point),
			"debut": _time, "degats": heros.degats, "magie": heros.magie > 0})
		if heros.ricochet:
			_spawn_impact("frost", point, 0.95, 0)
		elif heros.id == "idriss":
			_spawn_impact("explosion", point, 1.45, 0)
		elif heros.id == "zahir":
			_spawn_impact("heavy", point, 1.9, rad_to_deg(direction.angle()) + 180)
			_sound("catapult_impact", 0.45, 0.75, 120)
		else:
			_spawn_impact("heavy", point, 1.6 if heros.ouverture > 0 else 1.35,
				-42.0 if heros.riposte_esquivee else 42.0)
	for id_tour: String in tick.pv_tours:
		var tour: TowerDto = _towers.get(id_tour)
		if tour != null:
			tour.hp = tick.pv_tours[id_tour]
	for tir: Dictionary in tick.tirs_briseur:
		var origine := Vector2(float(tir["x"]), float(tir["y"]))
		var cible_tour := Vector2(float(tir["tx"]), float(tir["ty"]))
		_rayons.append({"origine": Grid.grid_to_local(origine), "cible": Grid.grid_to_local(cible_tour),
			"debut": _time, "niveau": 3, "briseur": true})
		_spawn_impact("heavy", cible_tour, 1.4, 0)
		_sound("catapult_impact", 0.65, 0.72, 200)
	_jouer_sons_siege(tick)
	# Morts : animation de mort sur place. Arrivés au château : brève attaque puis disparition.
	for enemy_id: String in tick.deaths:
		# Hauteur selon le gabarit, avec un léger aléa pour éviter la répétition.
		var pitch: float = float(DEATH_PITCH.get(str(_types.get(enemy_id, "")), 1.0)) * randf_range(0.95, 1.05)
		_sound("enemy_death", 0.7, pitch, 55)
		_start_leaving(enemy_id, "die")
	for enemy_id: String in tick.reached_castle:
		_start_leaving(enemy_id, "attack")
	for enemy: EnemyStateDto in tick.enemies:
		_last_pos[enemy.id] = enemy.pos
	for tower_id: String in tick.destroyed_towers:
		# Feu de destruction à l'emplacement de la tour, avant de la retirer.
		var destroyed: TowerDto = _towers.get(tower_id)
		if destroyed != null:
			_spawn_impact("destroy", Vector2(destroyed.cell), 1.8, 0.0)
		_towers.erase(tower_id)
	_play_effects(tick, by_id)


func _start_leaving(enemy_id: String, kind: String) -> void:
	if not _last_pos.has(enemy_id):
		return
	var visual: EnemyVisual = catalog.combattant(str(_types.get(enemy_id, "")), enemy_id, _carte)
	var gauche: bool = _gauche.get(enemy_id, false)
	_gauche.erase(enemy_id)
	_types.erase(enemy_id)
	_enemy_fx.erase(enemy_id)
	if visual.texture() == null:
		return
	var dying: bool = kind == "die"
	_dying.append({
		"visual": visual, "gauche": gauche, "pos": _last_pos[enemy_id], "since": _time,
		"frames": visual.die_frames if dying else visual.attack_frames,
		"fps": visual.die_fps if dying else visual.attack_fps,
		"loop": not dying,
		"until": visual.die_duration() if dying else REACHED_SECONDS,
	})
	_last_pos.erase(enemy_id)


func _jouer_sons_siege(tick: TickDto) -> void:
	if not tick.tirs_chateau.is_empty():
		_sound("shoot_arrow", 0.8, 1, 45)
	for id: String in tick.sieges:
		if _player.previous != null and _player.previous.sieges.get(id) == tick.sieges[id]:
			continue
		match _types.get(id):
			"CHARIOT":
				_sound("shoot_frost", 0.55, 1, 240)
			"TROLL":
				_sound("catapult_impact", 0.55, 0.72, 200)
			_:
				if tick.sieges[id] == "CONTACT":
					_sound("impact_hit", 0.4, 1, 160)


## Tirs du tick, comme GameScene.drawEffects : un seul tir visible par tour et par tick.
func _play_effects(tick: TickDto, enemies: Dictionary) -> void:
	var fired: Dictionary = {}
	for hit: HitDto in tick.hits:
		var tower: TowerDto = _towers.get(hit.tower_id)
		var enemy: EnemyStateDto = enemies.get(hit.enemy_id)
		if tower == null or enemy == null:
			continue
		var visual: TowerVisual = catalog.tower(tower.type)
		var target: Vector2 = Grid.grid_to_local(enemy.pos)
		var state: Dictionary = _tower_fx[tower.id]
		match tower.damage_type:
			"CONTINUOUS":
				if not bool(state["channeling"]):
					state["channeling"] = true
					state["channel_at"] = _time
				fired[tower.id] = true
				var dernier: int = int(state.get("dernier_eclat", -3))
				if tick.tick < dernier or tick.tick - dernier >= 3:
					state["dernier_eclat"] = tick.tick
					_sound("shoot_mage", 0.32, 1.0, 300)
				_rayons.append({"origine": _weapon_pivot(tower, visual), "cible": target,
					"debut": _time, "niveau": tower.level})
			"AOE":
				if fired.has(tower.id):
					continue
				fired[tower.id] = true
				_sound("shoot_catapult", 0.8, 1.0, 50)
				_spawn_impact(visual.impact, enemy.pos, maxf(tower.splash_radius * 2.0, 1.2), 0.0)
				_aim(tower, visual, target)
			_:
				if fired.has(tower.id):
					continue
				fired[tower.id] = true
				_sound("shoot_bolt" if tower.type == "BALLISTA" else "shoot_arrow", 0.8, 1.0, 50)
				var projectile: EffectVisual = catalog.effect(visual.projectile)
				if projectile != null:
					_aim(tower, visual, target)
					var origin: Vector2 = Grid.cell_center(tower.cell) - Vector2(0, Grid.CELL_SIZE * 0.45)
					var angle: float = rad_to_deg((target - origin).angle()) + 180.0
					_projectiles.append({"effect": projectile, "from": origin, "to": target, "since": _time,
						"impact": visual.impact, "impact_at": enemy.pos, "impact_scale": visual.impact_scale,
						"impact_angle": angle})
				else:
					_spawn_impact(visual.impact, enemy.pos, visual.impact_scale, 0.0)
	# Mage sans cible ce tick : l'orbe revient au repos.
	for tower_id: String in _tower_fx:
		if not fired.has(tower_id):
			(_tower_fx[tower_id] as Dictionary)["channeling"] = false


## Oriente l'arme vers la cible et relance son animation de tir (aimAndFireWeapon).
func _aim(tower: TowerDto, visual: TowerVisual, target: Vector2) -> void:
	if defenses.texture == null and visual.weapon_texture() == null:
		return
	var state: Dictionary = _tower_fx[tower.id]
	state["aim"] = (target - _weapon_pivot(tower, visual)).angle() + PI / 2.0
	state["fired_at"] = _time


func _sound(sound: String, level: float, rate: float, gap_ms: int) -> void:
	if play_sounds:
		Sound.play(sound, level, rate, gap_ms)


func _spawn_impact(key: String, cell_pos: Vector2, scale_cells: float, angle_deg: float) -> void:
	if IMPACT_SOUNDS.has(key):
		var sound: Array = IMPACT_SOUNDS[key]
		_sound(str(sound[0]), float(sound[2]), 1.0, int(sound[1]))
	var effect: EffectVisual = catalog.effect(key)
	if effect == null or effect.texture() == null:
		return
	_impacts.append({"effect": effect, "at": Grid.grid_to_local(cell_pos), "size": Grid.CELL_SIZE * scale_cells,
		"angle": deg_to_rad(angle_deg), "since": _time})


# --- Animation -----------------------------------------------------------------

func _process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_animate(delta)
	_cpu_usec += Time.get_ticks_usec() - started


func _animate(delta: float) -> void:
	_time += delta
	_sorts.assign(_sorts.filter(func(sort: Dictionary) -> bool:
		return _time - float(sort["debut"]) < float(sort["duree"])))
	_frappes.assign(_frappes.filter(func(coup: Dictionary) -> bool:
		return _time - float(coup["debut"]) < DUREE_FRAPPE))
	_rayons.assign(_rayons.filter(func(rayon: Dictionary) -> bool:
		return _time - float(rayon["debut"]) < 0.142))
	var arrived: Array[Dictionary] = []
	for p: Dictionary in _projectiles:
		if _time - float(p["since"]) >= PROJECTILE_FLIGHT:
			arrived.append(p)
	for p: Dictionary in arrived:
		_projectiles.erase(p)
		_spawn_impact(str(p["impact"]), p["impact_at"], float(p["impact_scale"]), float(p["impact_angle"]))
	_impacts.assign(_impacts.filter(func(fx: Dictionary) -> bool:
		return _time - float(fx["since"]) < (fx["effect"] as EffectVisual).duration()))
	_dying.assign(_dying.filter(func(fx: Dictionary) -> bool:
		return _time - float(fx["since"]) < float(fx["until"])))
	# Le décor animé (portails) et les tours en action demandent un rendu continu.
	queue_redraw()


# --- Rendu (un seul _draw, trié par profondeur comme les GameObjects Phaser) ---

func _draw() -> void:
	var started: int = Time.get_ticks_usec()
	_render()
	_cpu_usec += Time.get_ticks_usec() - started


func _render() -> void:
	if catalog == null:
		return
	var items: Array[Dictionary] = []
	if not _phase_solaire.is_empty() and _temps_phase() < 1.0:
		var obscurite := 0.5
		if _phase_solaire == "SEISME":
			obscurite *= smoothstep(0.0, 0.7, _temps_phase())
		elif _phase_solaire == "LAMES":
			obscurite *= 1.0 - _temps_phase()
		draw_rect(Rect2(Vector2.ZERO, _taille_carte), Color(0.075, 0.024, 0.16, obscurite))
	if _decor != null:
		for item: DecorSet.Item in _decor.items:
			var profondeur := item.depth
			if not _seuil.is_empty() and not item.chateau:
				# La forteresse du seuil ne doit pas recouvrir le premier rang.
				profondeur = minf(profondeur, DEPTH_UNITS - 0.01)
			items.append({"depth": profondeur, "decor": item})
	for tower: TowerDto in _towers.values():
		var visual: TowerVisual = catalog.tower(tower.type)
		var foot: float = 0.5 if visual.centered_on_road else 1.0
		items.append({"depth": _unit_depth(tower.cell.y + foot), "tower": tower})
	var positions: Dictionary = {}
	if _player != null and _player.current != null and _player.playing:
		positions = _player.enemy_positions()
		for heros: TickHerosDto in _player.current.heros.values():
			var lieu: Vector2 = heros.position
			var precedent := _precedent(heros.id)
			if precedent != null:
				lieu = precedent.position.lerp(lieu, _player.alpha())
			_ajouter_heros(items, heros, lieu)
		for enemy: EnemyStateDto in _player.current.enemies:
			var pos: Vector2 = positions.get(enemy.id, enemy.pos)
			items.append({"depth": _unit_depth(pos.y + 0.75), "enemy": enemy, "pos": pos})
	else:
		for heros: TickHerosDto in _positions_heros:
			_ajouter_heros(items, heros, heros.position)
	for fx: Dictionary in _dying:
		items.append({"depth": _unit_depth((fx["pos"] as Vector2).y + 0.75), "dying": fx})
	if not _seuil.is_empty():
		items.append({"depth": DEPTH_UNITS, "gardien": true})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["depth"]) < float(b["depth"]))

	# Repères au sol des unités (profondeur 0 du web), sous tout ce qui est trié.
	if _decor == null or not _decor.ground_covers_depth0:
		for item: Dictionary in items:
			if item.has("enemy"):
				_draw_ring(catalog.enemy((item["enemy"] as EnemyStateDto).type), Grid.grid_to_local(item["pos"]))

	var bars: Array[Dictionary] = []
	for item: Dictionary in items:
		if item.has("decor"):
			_draw_decor(item["decor"])
		elif item.has("gardien"):
			_dessiner_gardien()
		elif item.has("tower"):
			var tower: TowerDto = item["tower"]
			var top: float = _draw_tower(tower)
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
			var center: Vector2 = Grid.grid_to_local(item["pos"])
			if enemy.type == "DARK_KNIGHT":
				center.y -= 12 + sin(_time * PI / 0.88) * 4
			if enemy.type == "BRISEUR":
				draw_arc(center, Grid.CELL_SIZE * 0.52, 0.0, TAU, 32, Color("#ffb447"), 3.0, true)
			_draw_enemy(enemy, visual, center)
			bars.append({"x": center.x, "y": center.y - Grid.CELL_SIZE * visual.bar_radius_cells - BAR_GAP,
				"w": Grid.CELL_SIZE * visual.bar_cells, "ratio": float(enemy.hp) / maxf(1.0, float(enemy.max_hp))})
		elif item.has("dying"):
			_draw_leaving(item["dying"])
	for rayon: Dictionary in _rayons:
		_dessiner_rayon(rayon)
	_dessiner_seuil()
	for sort: Dictionary in _sorts:
		_dessiner_sort(sort, positions)
	_dessiner_eclipse()
	for bar: Dictionary in bars:
		_draw_bar(bar)
	for p: Dictionary in _projectiles:
		_draw_projectile(p)
	for fx: Dictionary in _impacts:
		var effect: EffectVisual = fx["effect"]
		var size: float = fx["size"]
		_draw_region(effect.texture(), TextureCache.frame_rect(effect.texture(), effect.frame_size,
			effect.frame_at(_time - float(fx["since"]))), fx["at"], Vector2(size, size), Vector2(0.5, 0.5), fx["angle"])
	for coup: Dictionary in _frappes:
		_dessiner_frappe(coup)


func _dessiner_sort(sort: Dictionary, positions: Dictionary) -> void:
	var effet := catalog.effect("firearrow")
	if effet == null or effet.texture() == null or not positions.has(sort["id"]):
		return
	var cible := Grid.grid_to_local(positions[sort["id"]])
	var source: Vector2 = sort["source"]
	var age := _time - float(sort["debut"])
	var t := clampf(age / float(sort["duree"]), 0.0, 1.0)
	var vol := smoothstep(0.35, 1.0, t)
	var centre := source.lerp(cible, vol) + Vector2.UP * sin(PI * vol) * 13.0
	var cadre := TextureCache.frame_rect(effet.texture(), effet.frame_size, effet.frame_at(age))
	var cote := 12.0 + 26.0 * smoothstep(0.0, 0.45, t)
	_draw_region(effet.texture(), cadre, centre, Vector2.ONE * cote, Vector2(0.5, 0.5), (source - cible).angle())


func _dessiner_frappe(coup: Dictionary) -> void:
	var t := clampf((_time - float(coup["debut"])) / DUREE_FRAPPE, 0.0, 1.0)
	var valeur := str(coup["degats"]) if coup["degats"] > 0 else "Bloqué"
	var police := ThemeDB.fallback_font
	var couleur := Color("ffce66")
	var cote := 0.0
	match coup["id"]:
		"nayla":
			cote = 23.0
			couleur = Color("ffc0bf")
		"idriss":
			cote = -23.0
			couleur = Color("84ecff")
	if coup["magie"]:
		couleur = Color("cda4ff")
	if coup["degats"] == 0:
		couleur = Color("ccd6e5")
	var taille := 14 + roundi(6 * sin(PI * minf(t * 4, 1.0)))
	var largeur := police.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var point: Vector2 = coup["cible"]
	point.x = maxf(8, point.x + cote - largeur * 0.5)
	point.y -= 28.0 + 33.0 * ease(t, 0.4) + 10.0 * sin(t * PI)
	couleur.a = 1.0 - smoothstep(0.62, 1.0, t)
	draw_string_outline(police, point, valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 4, Color(0.08, 0.04, 0.1, couleur.a))
	draw_string(police, point, valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)


func _centre_dragon(entree: Vector2) -> Vector2:
	return entree + Vector2(56, -72 + 3 * sin(_time * 2.4))


func _dessiner_gardien() -> void:
	if _seuil.is_empty() or bool(_seuil["ferme"]):
		return
	var entree := Grid.grid_to_local(_entree())
	var age := _time - _instant_dragon
	var alerte := _phase_dragon in ["ALERTE", "VISEE"]
	var impact := _phase_dragon in ["SOUFFLE", "TRAIT"] and age < 0.42
	var or_solaire := Color("ffcb68")
	var dragon := catalog.combattant("BOSS_WARLORD", "dragon_solkar", _carte)
	# Le passage est en bord de carte. Recentrer la silhouette vers l’intérieur.
	var centre := _centre_dragon(entree)
	var texture := dragon.texture()
	if texture != null:
		var cadre := EnemyVisual.anim_frame(dragon.walk_frames, dragon.walk_fps, _time, true)
		if impact or alerte:
			cadre = EnemyVisual.anim_frame(dragon.attack_frames, dragon.attack_fps, age, true)
		var cote := dragon.display_cells * Grid.CELL_SIZE
		_draw_region(texture, dragon.frame_rect(cadre), centre, Vector2(cote, cote), Vector2(0.5, 0.5), 0)
	else:
		draw_circle(centre, 19, or_solaire)


func _dessiner_seuil() -> void:
	if _seuil.is_empty() or bool(_seuil["ferme"]):
		return
	var entree := Grid.grid_to_local(_entree())
	var centre := _centre_dragon(entree)
	var age := _time - _instant_dragon
	var tir := _phase_dragon in ["VISEE", "TRAIT"]
	var alerte := _phase_dragon in ["ALERTE", "VISEE"]
	var impact := _phase_dragon in ["SOUFFLE", "TRAIT"] and age < 0.42
	var or_solaire := Color("ffcb68")
	for i: int in 2:
		var base := entree + Vector2(0, -27 if i == 0 else 40)
		var pv := int(_seuil["premiere" if i == 0 else "seconde"])
		draw_rect(Rect2(base + Vector2(-11, 0), Vector2(22, 6)), Color("674634"))
		if pv <= 0:
			continue
		var pointe := base + Vector2.UP * 30
		var pierre := PackedVector2Array([base + Vector2(-7, 0), pointe + Vector2(-6, 8),
			pointe, pointe + Vector2(6, 8), base + Vector2(7, 0)])
		draw_colored_polygon(pierre, Color("422a24"))
		draw_polyline(pierre, or_solaire, 1.5, true)
		for point: int in pv:
			draw_circle(base + Vector2(0, -7 - point * 9), 3, or_solaire)
	if not (alerte or impact) or _player == null or _player.current == null:
		return
	var cible: TickHerosDto = _player.current.heros.get(_cible_dragon)
	if cible == null or cible.pv == 0:
		return
	var visee := Grid.grid_to_local(cible.position) + _formation(cible.id)
	if tir:
		# Le trait tombe à la verticale pour distinguer la seconde visée du souffle frontal.
		var sommet := visee + Vector2.UP * 92
		if alerte:
			draw_arc(visee, 18, 0, TAU, 32, or_solaire, 2, true)
			draw_arc(visee, 11 + 4 * sin(age * 14), 0, TAU, 24, or_solaire, 2, true)
			draw_dashed_line(sommet, visee, or_solaire, 2, 4)
		else:
			draw_line(sommet, visee, or_solaire, 10, true)
			draw_line(sommet, visee, Color.WHITE, 3, true)
	elif alerte:
		draw_arc(visee, 19 + 3 * sin(age * 14), 0, TAU, 32, Color("ff633a"), 3, true)
		draw_dashed_line(centre, visee, or_solaire, 2, 5)
	else:
		draw_line(centre, visee, Color("e44921"), 14, true)
		draw_line(centre, visee, or_solaire, 6, true)


func _temps_phase() -> float:
	return clampf((_time - _debut_phase) / 0.36, 0.0, 1.0)


func _dessiner_eclipse() -> void:
	var t := _temps_phase()
	if _phase_solaire.is_empty() or t >= 1.0:
		return
	var or_solaire := Color(1.0, 0.78, 0.25, 1.0 - t)
	if _phase_solaire == "SEISME":
		draw_arc(_origine_phase, 12.0 + 108.0 * t, 0, TAU, 48, or_solaire, 5.0, true)
	for cible: Vector2 in _zone_solaire:
		match _phase_solaire:
			"SEISME":
				draw_arc(cible, 16, 0, TAU, 24, or_solaire, 2.0, true)
			"SOLEIL":
				var soleil := _origine_phase + Vector2.UP * 65.0
				draw_line(soleil, cible, or_solaire, 8.0 * (1.0 - t), true)
				draw_line(soleil, cible, Color(1, 1, 1, 1.0 - t), 2.0, true)
			"LAMES":
				var lame := Vector2(18, -22)
				draw_line(cible - lame, cible + lame, or_solaire, 5.0, true)
	if _phase_solaire == "SOLEIL":
		var disque := _origine_phase + Vector2.UP * 65.0
		draw_circle(disque, 20.0, or_solaire)
		draw_circle(disque, 16.0, Color("20152c"))


func _traversee(origine: Vector2) -> Vector2:
	# La trajectoire visuelle relie exclusivement les points d’impact du journal.
	var t := _temps_phase()
	if _phase_solaire != "LAMES" or _zone_solaire.is_empty() or t >= 1.0:
		return origine
	var pas: float = t * (_zone_solaire.size() + 1)
	var i := floori(pas)
	var depart: Vector2 = origine if i == 0 else _zone_solaire[i - 1]
	var arrivee: Vector2 = origine if i == _zone_solaire.size() else _zone_solaire[i]
	return depart.lerp(arrivee, pas - i)


func _dessiner_rayon(rayon: Dictionary) -> void:
	var origine: Vector2 = rayon["origine"]
	var cible: Vector2 = rayon["cible"]
	var intensite: float = 1.0 - pow((_time - float(rayon["debut"])) / 0.142, 2)
	var niveau: float = float(rayon["niveau"])
	if rayon.get("briseur", false):
		draw_line(origine, cible, Color(1, 0.36, 0.08, 0.6 * intensite), 8)
		draw_line(origine, cible, Color(1, 0.88, 0.53, intensite), 3)
		return
	draw_line(origine, cible, Color(0.35, 0.7, 1, 0.25 * intensite), niveau + 4)
	draw_line(origine, cible, Color(0.52, 0.94, 1, 0.8 * intensite), niveau + 1)
	draw_line(origine, cible, Color(1, 1, 1, intensite), 1)


func _dessiner_niveau(niveau: int, centre: Vector2) -> void:
	for i: int in niveau:
		var point: Vector2 = centre + Vector2((i - (niveau - 1) * 0.5) * 7, 0)
		var etoile: PackedVector2Array = PackedVector2Array()
		for j: int in 8:
			etoile.append(point + Vector2.RIGHT.rotated(j * PI / 4) * (4 if j % 2 == 0 else 1.6))
		draw_colored_polygon(etoile, Color("f2c94c"))
		etoile.append(etoile[0])
		draw_polyline(etoile, Color("3a2a10"), 1)


func _formation(id: String) -> Vector2:
	match id:
		"zahir": return Vector2(-5, -17)
		"nayla": return Vector2(11, 18)
		_: return Vector2.ZERO


func _ajouter_heros(items: Array, etat: TickHerosDto, lieu: Vector2) -> void:
	var decalage := _formation(etat.id) + _animations[etat.id].decalage_esquive(_time)
	if etat.id == "nayla":
		var origine := Grid.grid_to_local(lieu)
		decalage += _traversee(origine) - origine
	decalage += _animations[etat.id].mouvement_attaque(_time)
	var profondeur := _unit_depth(lieu.y + 0.76 + decalage.y / Grid.CELL_SIZE)
	items.append({"depth": profondeur, "heros": etat, "centre": Grid.grid_to_local(lieu) + decalage})


func _dessiner_heros(etat: TickHerosDto, centre: Vector2, barres: Array[Dictionary]) -> void:
	var pose: Texture2D = _animations[etat.id].texture(_time)
	if pose == null:
		return
	var pied: Vector2 = (centre + Vector2.DOWN * Grid.CELL_SIZE * 0.25).round()
	if etat.bouclier > 0:
		draw_arc(pied + Vector2.UP * 24, 27, 0, TAU, 36, Color("83ddff"), 2.0, true)
	draw_set_transform(pied, 0, Vector2(-1 if _animations[etat.id].droite else 1, 1))
	draw_texture(pose, Vector2(-40, -62))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if etat.pv > 0:
		barres.append({"x": pied.x, "y": pied.y - 46 - BAR_GAP, "w": Grid.CELL_SIZE * 0.8,
			"ratio": float(etat.pv) / etat.pv_max})


func _unit_depth(foot_cell_y: float) -> float:
	return DEPTH_UNITS + foot_cell_y / 100.0


## Rangées de la forteresse exportée, selon les PV reçus (duchy.ts).
func afficher_etat_chateau(pv: int, maximum: int) -> void:
	_usure = 0
	if maximum <= 0 or pv >= maximum:
		return
	if pv <= 0:
		_usure = 4
	elif pv * 3 <= maximum:
		_usure = 3
	elif pv * 3 <= 2 * maximum:
		_usure = 2
	else:
		_usure = 1


func _draw_decor(item: DecorSet.Item) -> void:
	var cadre: Rect2 = item.frame_at(_time)
	if item.chateau:
		cadre = TextureCache.frame_rect(item.texture, Vector2i(item.frame.size), _usure * 12 + int(_time * 10) % 12)
	_draw_region(item.texture, cadre, item.position, item.size, item.origin, item.rotation,
		item.flip_x, item.flip_y, item.modulate)


## Dessine une tour (placeTowerParts) et renvoie le haut de son sprite (pour la barre de vie).
func _draw_tower(tower: TowerDto) -> float:
	var visual: TowerVisual = catalog.tower(tower.type)
	var origin: Vector2 = Grid.cell_origin(tower.cell)
	var width: float = Grid.CELL_SIZE * visual.width_cells
	var center_x: float = origin.x + Grid.CELL_SIZE * 0.5
	var foot_y: float = origin.y + Grid.CELL_SIZE - 1.0
	var state: Dictionary = _tower_fx.get(tower.id, {})
	var tint: Color = _dim_color if _dimmed.has(tower.id) else Color.WHITE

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

	if visual.anim_texture() != null:
		var sheet: Texture2D = visual.anim_texture()
		var frame: int = 0
		if bool(state.get("channeling", false)):
			frame = int((_time - float(state["channel_at"])) * visual.anim_fps) % TextureCache.frame_count(sheet, visual.anim_frame_size)
		var size: Vector2 = Vector2(width, width * visual.anim_frame_size.y / visual.anim_frame_size.x)
		_draw_region(sheet, TextureCache.frame_rect(sheet, visual.anim_frame_size, frame), Vector2(center_x, foot_y), size, Vector2(0.5, 1.0),
			0.0, false, false, tint)
		return foot_y - size.y

	var base: Texture2D = visual.base_texture()
	if base == null:
		return _draw_tower_fallback(tower, visual)
	var scale: float = width / base.get_width()
	var base_size: Vector2 = base.get_size() * scale
	_draw_region(base, Rect2(Vector2.ZERO, base.get_size()), Vector2(center_x, foot_y), base_size, Vector2(0.5, 1.0),
		0.0, false, false, tint)
	var weapon: Texture2D = visual.weapon_texture()
	if weapon != null:
		var count: int = TextureCache.frame_count(weapon, visual.weapon_frame_size)
		var fired_at: float = float(state.get("fired_at", -INF))
		var frame: int = 0 if fired_at == -INF else mini(int((_time - fired_at) * visual.weapon_fps), count - 1)
		_draw_region(weapon, TextureCache.frame_rect(weapon, visual.weapon_frame_size, frame), _weapon_pivot(tower, visual),
			Vector2(visual.weapon_frame_size) * scale, visual.weapon_pivot, float(state.get("aim", 0.0)), false, false, tint)
	return foot_y - base_size.y


func _dessiner_defense(tour: TowerDto, visuel: TowerVisual, ligne: int, pied: Vector2,
		etat: Dictionary, teinte: Color) -> float:
	var taille: Vector2 = Vector2(defenses.taille)
	var image: int = (int(_time * 8) + tour.cell.x * 7 + tour.cell.y * 3) % defenses.images
	var canalise: bool = bool(etat.get("channeling", false))
	var socle: int = ligne + defenses.decalage if canalise else ligne
	_draw_region(defenses.texture, defenses.cadre(socle, image), pied, taille, Vector2(0.5, 1), 0, false, false, teinte)
	if tour.type != "MAGE":
		var ecoule: float = _time - float(etat.get("fired_at", -INF))
		var tir: int = 0
		if ecoule < visuel.duree_tir:
			tir = int(defenses.images * ecoule / visuel.duree_tir)
		_draw_region(defenses.texture, defenses.cadre(ligne + defenses.decalage, tir),
			_weapon_pivot(tour, visuel), taille, Vector2(0.5, 0.5), float(etat.get("aim", 0)), false, false, teinte)
	return pied.y - taille.y + maxf(0, defenses.pivot(tour.type, tour.level) - 20)


## Point de rotation de l'arme sur son socle (mountFrac depuis le haut du socle).
func _weapon_pivot(tower: TowerDto, visual: TowerVisual) -> Vector2:
	var base: Texture2D = visual.base_texture()
	var origin: Vector2 = Grid.cell_origin(tower.cell)
	var foot_y: float = origin.y + Grid.CELL_SIZE - 1.0
	if defenses.ligne(tower.type, tower.level) >= 0:
		return Vector2(origin.x + Grid.CELL_SIZE * 0.5, foot_y - defenses.taille.y + defenses.pivot(tower.type, tower.level))
	var base_height: float = 0.0
	if base != null:
		base_height = Grid.CELL_SIZE * visual.width_cells * base.get_height() / base.get_width()
	return Vector2(origin.x + Grid.CELL_SIZE * 0.5, foot_y - base_height * (1.0 - visual.mount_frac))


func _road_dir_at(cell: Vector2i) -> Vector2i:
	if _road_dir.has(cell):
		return _road_dir[cell]
	for dy: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			var near: Vector2i = cell + Vector2i(dx, dy)
			if _road_dir.has(near):
				return _road_dir[near]
	return Vector2i.ZERO


func _draw_tower_fallback(tower: TowerDto, visual: TowerVisual) -> float:
	var side: float = Grid.CELL_SIZE * 0.7
	var center: Vector2 = Grid.cell_center(tower.cell)
	var tint: Color = _dim_color if _dimmed.has(tower.id) else Color.WHITE
	draw_rect(Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), visual.color * tint)
	if not visual.short_label.is_empty():
		var font: Font = ThemeDB.fallback_font
		var text_size: Vector2 = font.get_string_size(visual.short_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.3), visual.short_label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, label_color)
	return center.y - side * 0.5


func _draw_enemy(enemy: EnemyStateDto, visual: EnemyVisual, center: Vector2) -> void:
	var tex: Texture2D = visual.texture()
	if tex == null:
		draw_circle(center, Grid.CELL_SIZE * visual.radius_cells, visual.color)
		return
	var fx: Dictionary = _enemy_fx.get(enemy.id, {"state": "walk", "since": _time})
	var elapsed: float = _time - float(fx["since"])
	var frame: int = EnemyVisual.anim_frame(visual.attack_frames, visual.attack_fps, elapsed, true) \
		if str(fx["state"]) == "attack" else EnemyVisual.anim_frame(visual.walk_frames, visual.walk_fps, elapsed, true)
	var side: float = Grid.CELL_SIZE * visual.display_cells
	_draw_region(tex, visual.frame_rect(frame), center + Vector2(0, Grid.CELL_SIZE * visual.offset_cells),
		Vector2(side, side), Vector2(0.5, 0.5), 0, _gauche.get(enemy.id, false))


## Anneau au sol (GameScene.drawEnemies : strokeEllipse sous le Chevalier noir).
func _draw_ring(visual: EnemyVisual, center: Vector2) -> void:
	if visual.ring_color.a <= 0.0:
		return
	var radii: Vector2 = visual.ring_size_cells * Grid.CELL_SIZE * 0.5
	var at: Vector2 = center + Vector2(0, Grid.CELL_SIZE * visual.ring_offset_cells)
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(33):
		var a: float = TAU * i / 32.0
		points.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_polyline(points, visual.ring_color, visual.ring_width)


func _draw_leaving(fx: Dictionary) -> void:
	var visual: EnemyVisual = fx["visual"]
	var frame: int = EnemyVisual.anim_frame(fx["frames"], float(fx["fps"]), _time - float(fx["since"]), bool(fx["loop"]))
	var side: float = Grid.CELL_SIZE * visual.display_cells
	var center: Vector2 = Grid.grid_to_local(fx["pos"])
	_draw_region(visual.texture(), visual.frame_rect(frame), center + Vector2(0, Grid.CELL_SIZE * visual.offset_cells),
		Vector2(side, side), Vector2(0.5, 0.5), 0, fx["gauche"])


func _draw_projectile(p: Dictionary) -> void:
	var effect: EffectVisual = p["effect"]
	var from: Vector2 = p["from"]
	var to: Vector2 = p["to"]
	var t: float = clampf((_time - float(p["since"])) / PROJECTILE_FLIGHT, 0.0, 1.0)
	# Sprite dessiné pointe vers le haut : rotation = angle du vecteur + 90°.
	_draw_region(effect.texture(), TextureCache.frame_rect(effect.texture(), effect.frame_size, effect.frame_at(_time - float(p["since"]))),
		from.lerp(to, t), Vector2(Grid.CELL_SIZE * 0.18, Grid.CELL_SIZE * 0.5), Vector2(0.5, 0.5), (to - from).angle() + PI / 2.0)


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
	draw_set_transform(at, rotation, Vector2(-1.0 if flip_x else 1.0, -1.0 if flip_y else 1.0))
	draw_texture_rect_region(texture, Rect2(-size * origin, size), source, modulate)
	draw_set_transform_matrix(Transform2D.IDENTITY)
