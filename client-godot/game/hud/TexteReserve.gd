class_name TexteReserve
extends Label
## Libellé qui garde la hauteur de son plus long texte possible. En passer un plus court ne
## déplace donc pas les boutons voisins sous la souris.

## Tous les textes que ce libellé peut afficher.
var possibles: PackedStringArray = []:
	set(valeurs):
		possibles = valeurs
		_reserver()

var _largeur: float = -1


func _ready() -> void:
	resized.connect(_suivre_la_largeur)
	theme_changed.connect(_reserver)
	_reserver()


func _suivre_la_largeur() -> void:
	if not is_equal_approx(size.x, _largeur):
		_reserver()


## Chaque texte est mesuré par le libellé lui-même : police, interligne et coupures sont
## ceux de l'affichage.
func _reserver() -> void:
	if not is_node_ready():
		return
	_largeur = size.x
	var affiche: String = text
	var hauteur: float = 0
	# Réaffecter le texte déjà affiché ne le remesure pas : sans ce vidage, il compterait
	# avec son ancienne largeur, celle d'une lettre par ligne quand le panneau était caché.
	text = ""
	for possible: String in possibles:
		text = possible
		hauteur = maxf(hauteur, get_minimum_size().y)
	text = affiche
	custom_minimum_size.y = hauteur
