extends Node
## Scène témoin de la refonte en 2D HD, hors ligne. Elle rejoue sur chaque carte une vague 10
## calculée par le serveur, avec les DTO et le TickPlayer du jeu. Aucune partie créée.
##
## Options : `-- --carte <id>` choisit la carte, `-- --capture <dossier>` enregistre des images puis quitte,
## `-- --mesure` affiche la durée des images sur une lecture puis quitte.
## Sur le web, `?mesure` dans l'adresse affiche le résultat à l'écran.

const CARTES: Array[String] = ["desert", "spring", "autumn", "fourche"]
const SEQUENCE: String = "res://game/bench/temoin_hd/%s.json"
const DECOR: String = "res://visuals/hd2d/%s/decor.json"
const PALAIS: String = "res://assets/duchies/%s.png"
const PV_PALAIS: int = 100
const RESOLUTION_GRAND_ECRAN: Vector2i = Vector2i(1120, 630)
## Le plateau entier, puis un plan sur le dernier virage.
const PLAN_LARGE: Rect2 = Rect2(-0.9, -3.0, 21.8, 19.4)
const PLAN_PROCHE: Rect2 = Rect2(1.6, -0.2, 12.4, 9.1)

## Gardée d'une carte à l'autre, car changer de carte recharge la scène.
static var _carte: String = ""
static var _heure: String = "jour"

@export var catalogue: VisualCatalog

var _disposition: MapLayoutDto
var _ticks: Array[TickDto] = []
var _tours: Array[TowerDto] = []
var _proche: bool = false
var _durees: Array[float] = []
var _mesure: bool = false
var _palais: Hud.CastleBar = Hud.CastleBar.new()
var _dragon: Hud.CastleBar = Hud.CastleBar.new()
var _resolution_du_jeu: Vector2i

@onready var _camera: CadreHd = %Camera
@onready var _ambiance: AmbianceHd = %Ambiance
@onready var _relief: ReliefHd = %Relief
@onready var _combat: CombatHd = %Combat
@onready var _lecteur: TickPlayer = %Lecteur
@onready var _jauges: JaugesHd = %Jauges
@onready var _focale: ColorRect = %Focale
@onready var _survol: MeshInstance3D = %Survol


func _ready() -> void:
	# La résolution de base du jeu vise le téléphone. L'interface y est trop grosse ici.
	_resolution_du_jeu = get_window().content_scale_size
	get_window().content_scale_size = RESOLUTION_GRAND_ECRAN
	HabillageBataille.charger(catalogue.habillage)
	_dragon.hostile = true
	for jauge: Hud.CastleBar in [_palais, _dragon]:
		jauge.custom_minimum_size = Vector2(190, 9)
	%Lignes.add_child(_palais)
	%LignesDragon.add_child(_dragon)
	Sound.music("")
	if _carte.is_empty():
		_carte = _carte_demandee()
	var donnees: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(SEQUENCE % _carte)))
	var decor: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(DECOR % _carte)))
	_disposition = MapLayoutDto.from_variant(decor["disposition"])
	_relief.construire(_carte, _disposition, decor["motifs"])
	var palais: Texture2D = TextureCache.get_texture(PALAIS % _carte)
	if palais == null or not FileAccess.file_exists(catalogue.bestiaire):
		%Aide.text = "Images absentes. Lancer scripts/essayer-2d-hd.command."
		return
	%Titre.text = SaisonHd.fiche(_carte)["palais"]
	%Nom.text = SaisonHd.fiche(_carte)["gardien"]
	_ambiance.installer(_carte)
	_lire_sequence(donnees)
	_combat.catalogue = catalogue
	_combat.preparer(_disposition, palais)
	_combat.suivre(_lecteur)
	for poste: Dictionary in donnees["palais"]:
		_combat.poster_heros(poste["heros"], Vector2(float(poste["x"]), float(poste["y"])))
	_jauges.camera = _camera
	_jauges.combat = _combat
	_lecteur.tick_played.connect(_afficher)
	_lecteur.finished.connect(_rejouer)
	%Saison.pressed.connect(_changer_carte)
	%Heure.pressed.connect(_changer_heure)
	%Plan.pressed.connect(_changer_plan)
	%Effets.toggled.connect(_activer_effets)
	%Pause.toggled.connect(_suspendre)
	get_viewport().size_changed.connect(_cadrer)
	_cadrer()
	_rejouer()
	_lire_options()


func _exit_tree() -> void:
	if get_viewport().size_changed.is_connected(_cadrer):
		get_viewport().size_changed.disconnect(_cadrer)
	get_window().content_scale_size = _resolution_du_jeu


func _lire_sequence(donnees: Dictionary) -> void:
	for fiche: Dictionary in donnees["tours"]:
		_tours.append(TowerDto.from_variant(fiche))
	# Seul Solkar a des héros dessinés pour le moment.
	var heros: Array = donnees["heros"]
	for i: int in (donnees["ticks"] as Array).size():
		var tick: TickDto = TickDto.from_variant(donnees["ticks"][i])
		if i < heros.size():
			tick.heros = TickHerosDto.lire(heros[i])
		_ticks.append(tick)


func _rejouer() -> void:
	_combat.montrer_tours(_tours)
	_lecteur.play(_ticks)


func _afficher(tick: TickDto) -> void:
	_actualiser(_palais, float(tick.castle_hp) / PV_PALAIS)
	_combat.afficher_etat_palais(tick.castle_hp, PV_PALAIS)
	var present: bool = false
	for ennemi: EnemyStateDto in tick.enemies:
		if ennemi.type == "BOSS_WARLORD":
			present = true
			_actualiser(_dragon, float(ennemi.hp) / ennemi.max_hp)
	%PlaqueDragon.visible = present


func _actualiser(jauge: Hud.CastleBar, part: float) -> void:
	jauge.ratio = part
	jauge.queue_redraw()


func _cadrer(glisser: bool = false) -> void:
	_camera.cadrer(PLAN_PROCHE if _proche else PLAN_LARGE, glisser)
	_regler_ambiance()


func _regler_ambiance() -> void:
	var cadre: Rect2 = PLAN_PROCHE if _proche else PLAN_LARGE
	var ecran: Vector2 = get_viewport().get_visible_rect().size
	var vue: float = maxf(cadre.size.y * sin(deg_to_rad(CadreHd.INCLINAISON)), cadre.size.x * ecran.y / ecran.x)
	_ambiance.regler(_carte, _heure, vue * 0.5 / tan(deg_to_rad(CadreHd.CHAMP * 0.5)))
	%Heure.text = "Crépuscule" if _heure == "jour" else "Plein jour"
	var matiere: ShaderMaterial = _focale.material
	var fiche: Dictionary = SaisonHd.lumiere(_carte, _heure)
	matiere.set_shader_parameter("rais", fiche["soleil"])
	matiere.set_shader_parameter("force_rais", fiche["rais"])


func _changer_carte() -> void:
	_carte = CARTES[(CARTES.find(_carte) + 1) % CARTES.size()]
	get_tree().reload_current_scene()


func _changer_heure() -> void:
	_heure = "crepuscule" if _heure == "jour" else "jour"
	_regler_ambiance()


func _changer_plan() -> void:
	_proche = not _proche
	%Plan.text = "Plan large" if _proche else "Plan proche"
	_cadrer(true)


func _activer_effets(actifs: bool) -> void:
	_focale.visible = actifs


func _suspendre(actif: bool) -> void:
	if actif:
		_lecteur.pause()
	else:
		_lecteur.reprendre()


func _unhandled_input(evenement: InputEvent) -> void:
	if evenement is InputEventMouseMotion:
		_survoler((evenement as InputEventMouseMotion).position)
	elif evenement.is_action_pressed("ui_cancel"):
		Router.goto_login()


func _survoler(point: Vector2) -> void:
	var case: Vector2i = _camera.case_sous(point, _disposition)
	_survol.visible = _disposition.is_buildable(case)
	_survol.position = CadreHd.vers_monde(Vector2(case), CadreHd.HAUTEUR_TERRASSE + 0.03)


# --- Captures et mesure --------------------------------------------------------

func _carte_demandee() -> String:
	var options: PackedStringArray = OS.get_cmdline_user_args()
	var rang: int = options.find("--carte")
	if rang >= 0 and rang + 1 < options.size() and options[rang + 1] in CARTES:
		return options[rang + 1]
	return CARTES[0]


func _lire_options() -> void:
	var options: PackedStringArray = OS.get_cmdline_user_args()
	var rang: int = options.find("--capture")
	if rang >= 0 and rang + 1 < options.size():
		_capturer.call_deferred(options[rang + 1])
	_mesure = options.has("--mesure") or _mesure_web_demandee()
	if _mesure:
		_lecteur.finished.connect(_conclure_mesure)


func _mesure_web_demandee() -> bool:
	if not OS.has_feature("web"):
		return false
	return str(JavaScriptBridge.eval("location.search", true)).contains("mesure")


func _process(delta: float) -> void:
	if _mesure:
		_durees.append(delta * 1000)


func _conclure_mesure() -> void:
	_durees = _durees.slice(30)
	_durees.sort()
	var somme: float = 0
	for duree: float in _durees:
		somme += duree
	var bilan: String = "MESURE images=%d moyenne=%.2f ms p95=%.2f ms pire=%.2f ms appels=%d" % [
		_durees.size(), somme / _durees.size(), _durees[int(_durees.size() * 0.95)], _durees.back(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	print(bilan)
	if OS.has_feature("web"):
		_mesure = false
		%Aide.text = bilan
		return
	get_tree().quit()


## Ne dessine que les dernières images avant chaque cliché. À lancer avec --fixed-fps 60.
## À retirer si la scène reçoit des particules calculées par la carte graphique.
func _patienter(duree: float) -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(duree).timeout
	RenderingServer.render_loop_enabled = true
	for i: int in 5:
		await RenderingServer.frame_post_draw


func _capturer(dossier: String) -> void:
	await _patienter(3.4)
	await _enregistrer(dossier, "jour-large")
	_changer_plan()
	await _patienter(1.5)
	await _enregistrer(dossier, "jour-proche")
	_changer_heure()
	await _patienter(0.6)
	await _enregistrer(dossier, "crepuscule-proche")
	_changer_plan()
	await _patienter(1.5)
	await _enregistrer(dossier, "crepuscule-large")
	get_tree().quit()


func _enregistrer(dossier: String, nom: String) -> void:
	get_viewport().get_texture().get_image().save_png(dossier.path_join("%s-%s.png" % [_carte, nom]))
