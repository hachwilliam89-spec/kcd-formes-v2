class_name AtoutsCompte
extends VBoxContainer
## Ce qu’un compte apporte, à côté du formulaire quand l’écran est assez large.

## Rang de l’icône dans la planche de la cour, puis texte.
const ATOUTS: Array[Array] = [
	[3, "Ton nom au classement du royaume"],
	[2, "La coopération et le versus en temps réel"],
	[0, "Ta survie gardée d’une visite à l’autre"],
]

var _icones: Array[TextureRect] = []
var _textes: Array[Label] = []


func _ready() -> void:
	var planche: Texture2D = TextureCache.get_texture("res://assets/accueil/icons.png")
	for atout: Array in ATOUTS:
		var ligne: HBoxContainer = HBoxContainer.new()
		add_child(ligne)
		var icone: TextureRect = TextureRect.new()
		icone.texture = TextureCache.icone_cour(planche, atout[0])
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ligne.add_child(icone)
		_icones.append(icone)
		var texte: Label = Label.new()
		texte.text = atout[1]
		texte.theme_type_variation = &"LegendeAtlas"
		ligne.add_child(texte)
		_textes.append(texte)


## `centre` : milieu de la colonne, en part de la largeur de l’écran.
func adapter(unite: float, taille_police: int, centre: float) -> void:
	add_theme_constant_override("separation", roundi(0.5 * unite))
	for index: int in _textes.size():
		_icones[index].custom_minimum_size = Vector2.ONE * 2.6 * unite
		_textes[index].add_theme_font_size_override("font_size", taille_police)
		(_textes[index].get_parent() as HBoxContainer).add_theme_constant_override("separation", roundi(unite))
	size = get_combined_minimum_size()
	var ecran: Vector2 = get_parent_area_size()
	position = Vector2(ecran.x * centre - size.x * 0.5, ecran.y - size.y - 4.2 * unite)
