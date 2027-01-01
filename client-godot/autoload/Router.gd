extends Node
## Navigation entre les écrans. Centralisée pour que la logique réseau
## (ex. token expiré) puisse renvoyer à la connexion sans connaître les scènes.

const LOGIN: String = "res://ui/login/Login.tscn"
const HOME: String = "res://ui/home/Home.tscn"
const GAME: String = "res://game/Game.tscn"
const ESSAI_SIEGE: String = "res://game/bench/EssaiSiege.tscn"
const ESSAI_PLACEMENT: String = "res://game/bench/EssaiPlacement.tscn"
const BENCH: String = "res://game/bench/Bench.tscn"
const COOP: String = "res://game/multi/Coop.tscn"
const VERSUS: String = "res://game/multi/Versus.tscn"
const CARTE_SOLKAR: String = "desert"

## Carte à ouvrir par l'écran de jeu, ou à proposer à la création d'une partie
## multijoueur (posée par goto_game / goto_coop / goto_versus avant le changement de scène).
var ordre_mission: String = ""
var heros_mission: String = ""
var current_map_id: String = "desert"
var preparer_mission_solkar: bool = false
var reprise_solo: RepriseSolo
var retour_atlas: bool = false
## Au lancement du jeu, l’accueil s’ouvre sur son titre avant le menu.
var ouvrir_sur_titre: bool = false


func _ready() -> void:
	Api.unauthorized.connect(goto_login)


func _unhandled_key_input(evenement: InputEvent) -> void:
	if not OS.is_debug_build() or not evenement is InputEventKey:
		return
	if evenement.keycode != KEY_F2 or not evenement.pressed or evenement.echo:
		return
	var scene: Node = get_tree().current_scene
	if scene != null and scene.scene_file_path in [LOGIN, HOME]:
		get_viewport().set_input_as_handled()
		ouvrir_essai_siege()


func ouvrir_essai_siege() -> void:
	_goto(ESSAI_SIEGE)


func ouvrir_essai_placement() -> void:
	_goto(ESSAI_PLACEMENT)


func goto_login() -> void:
	_goto(LOGIN)


func goto_home() -> void:
	_goto(HOME)


func reprendre_solo(reprise: RepriseSolo) -> void:
	if reprise.correspond(Config.api_base_url(), Session.player_id):
		reprise_solo = reprise
		goto_game(reprise.carte)


func goto_game(map_id: String) -> void:
	ordre_mission = ""
	heros_mission = ""
	preparer_mission_solkar = false
	current_map_id = map_id
	_goto(GAME)


func goto_atlas() -> void:
	retour_atlas = true
	goto_home()


func est_campagne_solkar() -> bool:
	return preparer_mission_solkar or not ordre_mission.is_empty()


## Lobby coop ; une partie créée depuis l'écran se joue sur `map_id`.
func goto_coop(map_id: String) -> void:
	current_map_id = map_id
	_goto(COOP)


## Lobby versus ; un duel créé depuis l'écran se joue sur `map_id`.
func goto_versus(map_id: String) -> void:
	current_map_id = map_id
	_goto(VERSUS)


func goto_bench() -> void:
	_goto(BENCH)


func goto_conseil_solkar() -> void:
	current_map_id = CARTE_SOLKAR
	ordre_mission = ""
	heros_mission = ""
	preparer_mission_solkar = true
	_goto(GAME)


## Banc demandé au lancement : `godot --path client-godot -- --bench` (desktop/Android)
## ou `?bench` dans l'URL (export web).
func bench_requested() -> bool:
	if OS.get_cmdline_user_args().has("--bench"):
		return true
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("location.search", true)).contains("bench")
	return false


func _goto(path: String) -> void:
	if path != GAME or est_campagne_solkar():
		reprise_solo = null
	# Différé : un changement de scène pendant un _ready() ou un signal est refusé.
	get_tree().change_scene_to_file.call_deferred(path)
