extends MatchScreen

class Transport extends StompClient:
	var choix: Array[String] = []
	var poses: int = 0

	func send(destination: String, corps: Dictionary = {}) -> bool:
		if destination == "/app/match/essai/tower":
			poses += 1
			return true
		assert(destination == "/app/match/essai/bonus")
		choix.append(corps.type)
		return true


# La scène conserve ses commandes, sans connexion ni chargement HTTP.
func _ready() -> void:
	_match = MatchStateDto.new()
	_match.id = "essai"
	_match.status = "RUNNING"
	_stomp = Transport.new()
	add_child(_stomp)
	_stomp.state = StompClient.State.CONNECTED
	HabillageBataille.charger(_battle.catalog.habillage)
	%Entete.construire(_battle.catalog, "Essai", "SeigneurDesMontagnes")
	_grille.afficher_partie(true)
	_set_online(true)
