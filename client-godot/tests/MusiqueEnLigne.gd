extends SceneTree
## L'export web publié ne contient pas les musiques privées : il les demande au site.

## Une trame MP3 muette dure 26 ms : en-tête MPEG-1 couche III, 128 kbit/s, 44,1 kHz.
const ENTETE_TRAME: Array[int] = [0xFF, 0xFB, 0x90, 0x00]
const TAILLE_TRAME: int = 417
const TRAMES: int = 400

var _ecoute: TCPServer = TCPServer.new()
var _demandes: Array[String] = []
var _morceau: PackedByteArray
var _absente: bool = false
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	_morceau = _silence()
	_exiger(_ecoute.listen(0, "127.0.0.1") == OK, "Serveur de musique prêt")
	process_frame.connect(_servir)
	var son: Node = root.get_node("Sound")
	son.muted = true
	son.adresse_musiques = "http://127.0.0.1:%d/sounds" % _ecoute.get_local_port()
	for nom: String in ["duchies", "seasons", "siege", "menu", "game"]:
		son._streams["music_" + nom] = null
	son._streams.erase("music_siege")
	var lecteur: AudioStreamPlayer = son._music

	son.music("game")
	await create_timer(0.8).timeout
	_exiger(lecteur.stream is AudioStreamMP3 and lecteur.playing, "Le morceau téléchargé est joué")
	_exiger(_demandes == ["/sounds/music_siege.mp3"], "Un seul téléchargement : " + str(_demandes))
	son.music("")
	await create_timer(0.8).timeout
	son.music("game")
	await create_timer(0.3).timeout
	_exiger(lecteur.playing and _demandes.size() == 1, "Le morceau gardé en mémoire est réutilisé")
	son.music("")
	await create_timer(0.8).timeout

	son._streams.erase("music_siege")
	son.music("game")
	son.music("")
	await create_timer(0.8).timeout
	_exiger(not lecteur.playing, "Un morceau arrivé trop tard n'est pas joué")

	_absente = true
	son._streams.erase("music_siege")
	son.music("game")
	await create_timer(0.8).timeout
	_exiger(not lecteur.playing, "Sans musique sur le site, le jeu reste muet")
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _silence() -> PackedByteArray:
	var trame: PackedByteArray = PackedByteArray(ENTETE_TRAME)
	trame.resize(TAILLE_TRAME)
	var piste: PackedByteArray = PackedByteArray()
	for i: int in range(TRAMES):
		piste.append_array(trame)
	return piste


func _servir() -> void:
	while _ecoute.is_connection_available():
		_repondre(_ecoute.take_connection())


func _repondre(connexion: StreamPeerTCP) -> void:
	while connexion.get_available_bytes() == 0:
		connexion.poll()
		await process_frame
	_demandes.append(connexion.get_utf8_string(connexion.get_available_bytes()).get_slice(" ", 1))
	var corps: PackedByteArray = "<html>Introuvable</html>".to_utf8_buffer() if _absente else _morceau
	var entete: String = "HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [
		"404 Not Found" if _absente else "200 OK", corps.size()]
	connexion.put_data(entete.to_utf8_buffer() + corps)


func _exiger(condition: bool, message: String) -> void:
	if condition:
		return
	_echecs += 1
	push_error(message)
