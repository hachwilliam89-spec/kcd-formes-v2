extends Node
## Son du jeu, comme frontend-web/lib/audio.ts : bruitages et musique de fond, mêmes
## fichiers que le web (copiés par scripts/sync-godot-assets.sh dans assets/sounds/,
## hors git), même mixage (bus Bruitages plus bas que la Musique) et mêmes réglages
## (volume général, coupure, Musique et Bruitages), gardés dans user://audio.cfg.
##
## Un fichier absent est ignoré sans erreur : le jeu tourne muet sans les assets.

signal changed

const ROOT: String = "res://assets/sounds"
const THEMES_MENU: Array[String] = ["music_duchies", "music_seasons"]
const THEME_SIEGE: String = "music_siege"
const PAUSE_MENU: float = 1.5
const PAUSE_SIEGE: float = 8.0
const TRANSITION: float = 0.65
## Gains de base des bus (mix de référence du web) ; les réglages 0..1 les multiplient.
const SFX_BASE: float = 0.11
const MUSIC_BASE: float = 0.32
const SFX_BUS: StringName = &"Sfx"
const MUSIC_BUS: StringName = &"Music"
## Bruitages joués en même temps au plus (les plus anciens sont coupés).
const VOICES: int = 16
const PREFS_FILE: String = "user://audio.cfg"

var volume: float = 0.7
var muted: bool = false
var sfx_level: float = 1.0
var music_level: float = 1.0

var _streams: Dictionary = {}
## Anti-rafale : dernier départ (ms) de chaque bruitage.
var _last_played: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _music: AudioStreamPlayer
var _music_key: String = ""
var _prochain_theme: int = 0
var _transition: Timer
var _fondu: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(SFX_BUS)
	_ensure_bus(MUSIC_BUS)
	for i: int in range(VOICES):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		add_child(voice)
		_voices.append(voice)
	_music = AudioStreamPlayer.new()
	_music.bus = MUSIC_BUS
	add_child(_music)
	_music.finished.connect(_piste_terminee)
	_transition = Timer.new()
	_transition.one_shot = true
	_transition.timeout.connect(_demarrer_piste)
	add_child(_transition)
	_load_prefs()
	_apply()


## Joue un bruitage (chevauchement autorisé). `level` relatif 0..1, `rate` = hauteur
## et vitesse (1 = normal) ; `gap_ms` : pas de nouveau départ avant ce délai.
func play(sound: String, level: float = 1.0, rate: float = 1.0, gap_ms: int = 0) -> void:
	if muted:
		return
	var now: int = Time.get_ticks_msec()
	if gap_ms > 0 and now - int(_last_played.get(sound, -1000000)) < gap_ms:
		return
	var stream: AudioStream = _stream(sound)
	if stream == null:
		return
	_last_played[sound] = now
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = linear_to_db(maxf(level, 0.0001))
	voice.pitch_scale = rate
	voice.play()


func silence_narratif(actif: bool) -> void:
	_music.stream_paused = actif
	_transition.paused = actif


## Une nouvelle vague ne doit ni couper la piste ni écourter le silence entre deux sièges.
func music(key: String) -> void:
	if key == _music_key:
		return
	_music_key = key
	_transition.stop()
	if _music.playing:
		_fondre(0.0, TRANSITION)
		_transition.start(TRANSITION)
	else:
		_demarrer_piste()


func _demarrer_piste() -> void:
	_music.stop()
	_music.stream = null
	if _music_key.is_empty():
		return
	var nom: String = THEME_SIEGE
	if _music_key == "menu":
		nom = THEMES_MENU[_prochain_theme]
		_prochain_theme = (_prochain_theme + 1) % THEMES_MENU.size()
	var piste: AudioStream = _stream(nom)
	if piste == null:
		piste = _stream("music_" + _music_key)
	if piste == null:
		return
	_music.stream = piste
	_music.volume_db = -80.0
	_music.play()
	_fondre(1.0, 1.75)


func _fondre(volume_cible: float, duree: float) -> void:
	if _fondu != null:
		_fondu.kill()
	_fondu = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_fondu.tween_method(_regler_gain, _music.volume_linear, volume_cible, duree)


func _regler_gain(gain: float) -> void:
	# La conversion logarithmique du silence absolu produirait une valeur infinie.
	_music.volume_db = _db(gain)


func _piste_terminee() -> void:
	if _transition.is_stopped() and not _music_key.is_empty():
		_transition.start(PAUSE_SIEGE if _music_key == "game" else PAUSE_MENU)


func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
	_streams.clear()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply()


func set_muted(value: bool) -> void:
	muted = value
	_apply()


func set_sfx_level(value: float) -> void:
	sfx_level = clampf(value, 0.0, 1.0)
	_apply()


func set_music_level(value: float) -> void:
	music_level = clampf(value, 0.0, 1.0)
	_apply()


func _apply() -> void:
	AudioServer.set_bus_volume_db(0, _db(volume))
	AudioServer.set_bus_mute(0, muted)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(SFX_BUS), _db(SFX_BASE * sfx_level))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC_BUS), _db(MUSIC_BASE * music_level))
	_save_prefs()
	changed.emit()


static func _db(linear: float) -> float:
	return linear_to_db(linear) if linear > 0.0001 else -80.0


func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path: String = "%s/%s.mp3" % [ROOT, sound]
		_streams[sound] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[sound]


func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, &"Master")


func _load_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PREFS_FILE) != OK:
		return
	volume = float(cfg.get_value("audio", "volume", volume))
	muted = bool(cfg.get_value("audio", "muted", muted))
	sfx_level = float(cfg.get_value("audio", "sfx", sfx_level))
	music_level = float(cfg.get_value("audio", "music", music_level))


func _save_prefs() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "sfx", sfx_level)
	cfg.set_value("audio", "music", music_level)
	cfg.save(PREFS_FILE)
