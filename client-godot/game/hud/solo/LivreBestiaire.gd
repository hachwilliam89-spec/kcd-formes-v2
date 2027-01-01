class_name LivreBestiaire
extends PanelContainer
## Ennemis de la prochaine vague et fiche du type choisi (WaveBook).

## Hauteur minimale de l'estrade quand le texte manque de place (`min-height`).
const SOCLE_MINIMAL: float = 70.0
const ATTAQUES_GARDIENS: Array[String] = ["Étreinte des racines", "Souffle solaire", "Lame écarlate", "Lance de glace"]

var _catalogue: VisualCatalog
var _carte: String
var _fiches: Dictionary
var _mesures: MesuresSolo

@onready var _defilement: ScrollContainer = %DefilementLivre
@onready var _contenu: VBoxContainer = %ContenuLivre
@onready var _liste: ScrollContainer = %DefilementBestiaire
@onready var _bestiaire: VBoxContainer = %Bestiaire
@onready var _estrade: Estrade = %Estrade


func _ready() -> void:
	_defilement.resized.connect(_ajuster)
	_contenu.minimum_size_changed.connect(_ajuster)
	# Un défilement ne transmet pas la taille de son contenu à ses parents.
	_bestiaire.minimum_size_changed.connect(_ajuster)
	hide()


func presenter(catalogue: VisualCatalog, carte: String, decor: DecorSet) -> void:
	_catalogue = catalogue
	_carte = carte
	_fiches = decor.presentation.get("bestiaire", {}) if decor != null else {}
	_estrade.socle = TextureCache.get_texture(catalogue.habillage.path_join("base.png"))
	%RuneBestiaire.texture = TextureCache.get_texture(catalogue.habillage.path_join("rune.png"))


func adapter(mesures: MesuresSolo) -> void:
	_mesures = mesures
	%RuneBestiaire.visible = not mesures.court
	_estrade.cote = mesures.sprite_socle
	for case_ennemi: CaseHud in _bestiaire.get_children():
		_adapter_case(case_ennemi)
	_ajuster()


func annoncer(prevision: WavePreviewDto) -> void:
	for ancienne: Node in _bestiaire.get_children():
		_bestiaire.remove_child(ancienne)
		ancienne.queue_free()
	visible = prevision != null and not prevision.enemy_types.is_empty()
	if not visible:
		return
	var groupe: ButtonGroup = ButtonGroup.new()
	var choix: String = "BOSS_WARLORD" if prevision.enemy_types.has("BOSS_WARLORD") else prevision.enemy_types[0]
	for type: String in prevision.enemy_types:
		var case_ennemi: CaseHud = CaseHud.new()
		case_ennemi.button_group = groupe
		case_ennemi.intituler(nom(type), &"HudCaseBestiaire")
		var portrait: Hud.EnemyIcon = Hud.EnemyIcon.new()
		portrait.visual = _catalogue.combattant(type, "", _carte)
		case_ennemi.illustrer(portrait)
		if prevision.wave_number > 1 and prevision.is_new(type):
			var nouveau: Label = Label.new()
			nouveau.text = "Nouveau"
			nouveau.theme_type_variation = &"HudNouveau"
			nouveau.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			case_ennemi.ajouter_detail(nouveau)
		_bestiaire.add_child(case_ennemi)
		_adapter_case(case_ennemi)
		case_ennemi.button_pressed = type == choix
		case_ennemi.pressed.connect(_decrire.bind(type))
	_decrire(choix)


func nom(type: String) -> String:
	return _fiches.get(type, {}).get("title", EnemyNames.label(type))


func _adapter_case(case_ennemi: CaseHud) -> void:
	if _mesures == null:
		return
	case_ennemi.custom_minimum_size.y = _mesures.rangee_bestiaire
	case_ennemi.illustration.custom_minimum_size = Vector2.ONE * _mesures.portrait_bestiaire
	case_ennemi.espacer(4, 6)


func _decrire(type: String) -> void:
	_estrade.presenter(_catalogue.combattant(type, "", _carte))
	var gardien: int = _catalogue.duches.find(_carte)
	%NomEnnemi.text = ATTAQUES_GARDIENS[gardien] if type == "BOSS_WARLORD" and gardien >= 0 else nom(type)
	%FicheEnnemi.text = _fiches.get(type, {}).get("body", "")


## La liste défile au-delà de 28 % de la fenêtre ; l'estrade cède ensuite sa place au texte.
func _ajuster() -> void:
	if _mesures == null:
		return
	_liste.custom_minimum_size.y = minf(_bestiaire.get_combined_minimum_size().y, _mesures.hauteur_bestiaire)
	var reste: float = _contenu.get_combined_minimum_size().y - _estrade.custom_minimum_size.y
	_estrade.custom_minimum_size.y = clampf(floorf(_defilement.size.y - reste), SOCLE_MINIMAL, _mesures.socle)
