class_name LivreBestiaire
extends PanelContainer
## Ennemis de la prochaine vague et fiche du type choisi (WaveBook).

## Hauteur minimale de l'estrade quand le texte manque de place (`min-height`).
const SOCLE_MINIMAL: float = 70.0
## Hauteur ajoutée aux cases qui portent aussi « Nouveau ».
const PLACE_NOUVEAU: float = 8.0
const TITRE: String = "BESTIAIRE"
const TITRE_NOUVEAU: String = "NOUVEL ENNEMI"
const ECLAT: Color = Color(1.9, 1.6, 1.1)
const ATTAQUES_GARDIENS: Array[String] = ["Étreinte des racines", "Souffle solaire", "Lame écarlate", "Lance de glace"]

var _catalogue: VisualCatalog
var _carte: String
var _fiches: Dictionary
var _mesures: MesuresSolo
var _cases: Dictionary[String, CaseHud] = {}
var _eclat: Tween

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
	_cases.clear()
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
			case_ennemi.set_meta(&"nouveau", true)
		case_ennemi.resized.connect(case_ennemi.ajuster_titre)
		_bestiaire.add_child(case_ennemi)
		_cases[type] = case_ennemi
		_adapter_case(case_ennemi)
		case_ennemi.button_pressed = type == choix
		case_ennemi.pressed.connect(_decrire.bind(type))
	_decrire(choix)


## Pendant la vague, le conseil sur un ennemi jamais vu prend la place de sa fiche.
func signaler_nouveau(type: String, titre: String, conseil: String) -> void:
	show()
	if _cases.has(type):
		_cases[type].button_pressed = true
		_liste.ensure_control_visible(_cases[type])
	_decrire(type)
	%TitreBestiaire.text = TITRE_NOUVEAU
	%NomEnnemi.text = titre
	%FicheEnnemi.text = conseil
	if _eclat != null:
		_eclat.kill()
	_eclat = create_tween().set_loops(3)
	_eclat.tween_property(self, "self_modulate", ECLAT, 0.3)
	_eclat.tween_property(self, "self_modulate", Color.WHITE, 0.5)


func nom(type: String) -> String:
	return _fiches.get(type, {}).get("title", EnemyNames.label(type))


func _adapter_case(case_ennemi: CaseHud) -> void:
	if _mesures == null:
		return
	case_ennemi.custom_minimum_size.y = _mesures.rangee_bestiaire
	if case_ennemi.has_meta(&"nouveau") and not _mesures.tres_court:
		case_ennemi.custom_minimum_size.y += PLACE_NOUVEAU
	case_ennemi.illustration.custom_minimum_size = Vector2.ONE * _mesures.portrait_bestiaire
	case_ennemi.espacer(4, 6)
	case_ennemi.ajuster_titre()


func _decrire(type: String) -> void:
	%TitreBestiaire.text = TITRE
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
