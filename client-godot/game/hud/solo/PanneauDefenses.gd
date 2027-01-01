class_name PanneauDefenses
extends PanelContainer
## Colonne de droite : cases de construction et fiche de la défense choisie, ou
## fiche de la tour inspectée.

const CADENCES: Dictionary = {"ARCHER": "Rapide", "MAGE": "Continue", "CATAPULT": "Lente", "BALLISTA": "Lente"}
const INVITATION: String = "Choisis une défense à poser ou une tour à inspecter."

var _conseils: Dictionary
var _mesures: MesuresSolo
var _inspection: bool = false
var _chiffres_connus: bool = false


func presenter(catalogue: VisualCatalog, decor: DecorSet) -> void:
	_conseils = decor.presentation.get("tours", {}) if decor != null else {}
	%RuneDefenses.texture = TextureCache.get_texture(catalogue.habillage.path_join("rune.png"))


func adapter(mesures: MesuresSolo) -> void:
	_mesures = mesures
	%RuneDefenses.custom_minimum_size.y = mesures.rune_defenses
	%TowerBar.adapter(mesures)
	_montrer()


func choisir(spec: TowerSpecDto) -> void:
	for ancien: Node in %Chiffres.get_children():
		%Chiffres.remove_child(ancien)
		ancien.queue_free()
	%Role.visible = spec != null
	var niveau: TowerSpecDto.Level = spec.level(1) if spec != null else null
	_chiffres_connus = niveau != null
	if spec == null:
		%Conseil.text = INVITATION
	else:
		%Role.text = Hud.ROLES.get(spec.type, "")
		%Conseil.text = _conseils.get(spec.type, "")
	if niveau != null:
		_chiffre("Solidité", "%d PV" % niveau.max_hp)
		if not spec.on_corridor:
			_chiffre("Dégâts", str(niveau.damage))
			_chiffre("Portée", String.num(niveau.range_cells, 1).trim_suffix(".0").replace(".", ","))
			_chiffre("Cadence", CADENCES.get(spec.type, "—"))
	_montrer()


## La fiche d'une tour posée remplace les cases, comme l'atelier du web.
func inspecter(actif: bool) -> void:
	_inspection = actif
	_montrer()


func _montrer() -> void:
	var serre: bool = _mesures != null and _mesures.tres_court
	%TowerCard.visible = _inspection
	%TowerBar.visible = not _inspection
	%TitreDefenses.visible = not _inspection and not serre
	%RuneDefenses.visible = not _inspection and not serre
	%FicheDefense.visible = not _inspection
	%MargeChiffres.visible = _chiffres_connus and not serre


func _chiffre(nom: String, valeur: String) -> void:
	for colonne: int in 2:
		var label: Label = Label.new()
		label.text = [nom, valeur][colonne]
		label.theme_type_variation = [&"HudChiffre", &"HudValeur"][colonne]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if colonne == 1:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		%Chiffres.add_child(label)
