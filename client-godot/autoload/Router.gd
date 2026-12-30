extends Node
## Navigation entre les écrans. Centralisée pour que la logique réseau
## (ex. token expiré) puisse renvoyer à la connexion sans connaître les scènes.

const LOGIN: String = "res://ui/login/Login.tscn"
const HOME: String = "res://ui/home/Home.tscn"
const GAME: String = "res://game/Game.tscn"
const BENCH: String = "res://game/bench/Bench.tscn"
const CONSEIL_SOLKAR: String = "res://ui/campagne/ConseilSolkar.tscn"
const COOP: String = "res://game/multi/Coop.tscn"
const VERSUS: String = "res://game/multi/Versus.tscn"

## Carte à ouvrir par l'écran de jeu, ou à proposer à la création d'une partie
## multijoueur (posée par goto_game / goto_coop / goto_versus avant le changement de scène).
var ordre_mission: String = ""
var heros_mission: String = ""
var current_map_id: String = "desert"


func _ready() -> void:
	Api.unauthorized.connect(goto_login)


func goto_login() -> void:
	_goto(LOGIN)


func goto_home() -> void:
	_goto(HOME)


func goto_game(map_id: String, ordre: String = "", heros: String = "") -> void:
	ordre_mission = ordre
	heros_mission = heros
	current_map_id = map_id
	_goto(GAME)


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
	_goto(CONSEIL_SOLKAR)


## Banc demandé au lancement : `godot --path client-godot -- --bench` (desktop/Android)
## ou `?bench` dans l'URL (export web).
func bench_requested() -> bool:
	if OS.get_cmdline_user_args().has("--bench"):
		return true
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("location.search", true)).contains("bench")
	return false


func _goto(path: String) -> void:
	# Différé : un changement de scène pendant un _ready() ou un signal est refusé.
	get_tree().change_scene_to_file.call_deferred(path)
