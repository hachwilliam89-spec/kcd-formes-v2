class_name PanneauDefenses
extends PanelContainer
## Colonne de droite : cases de construction et fiche de la défense choisie, ou
## fiche de la tour inspectée.

const CADENCES: Dictionary = {"ARCHER": "Rapide", "MAGE": "Continue", "CATAPULT": "Lente", "BALLISTA": "Lente"}
const LIGNES: int = 4
const INVITATION: String = "Choisis une défense à poser ou une tour à inspecter."

var _conseils: Dictionary
var _mesures: MesuresSolo
var _choisie: TowerSpecDto


func presenter(catalogue: VisualCatalog, decor: DecorSet) -> void:
	_conseils = decor.presentation.get("tours", {}) if decor != null else {}
	%Role.possibles = PackedStringArray(Hud.ROLES.values())
	%Conseil.possibles = PackedStringArray(_conseils.values() + [INVITATION])
	%RuneDefenses.texture = TextureCache.get_texture(catalogue.habillage.path_join("rune.png"))


func adapter(mesures: MesuresSolo) -> void:
	_mesures = mesures
	%RuneDefenses.custom_minimum_size.y = mesures.rune_defenses
	var petit: MesuresMulti = mesures as MesuresMulti
	var compact: bool = petit != null and not petit.large
	if compact:
		%TowerBar.adapter_compact(mesures, petit.portrait)
	else:
		%TowerBar.adapter(mesures)
	%FicheDefense.visible = not compact
	# Un libellé garde la hauteur de son ancien corps : refaire les chiffres maintenant évite
	# que le prochain choix ne déplace les boutons.
	if %Chiffres.get_child_count() > 0:
		choisir(_choisie)
	_montrer()


func choisir(spec: TowerSpecDto) -> void:
	_choisie = spec
	for ancien: Node in %Chiffres.get_children():
		%Chiffres.remove_child(ancien)
		ancien.queue_free()
	var niveau: TowerSpecDto.Level = spec.level(1) if spec != null else null
	if spec == null:
		%Role.text = ""
		%Conseil.text = INVITATION
	else:
		%Role.text = Hud.ROLES.get(spec.type, "")
		%Conseil.text = _conseils.get(spec.type, "")
	if niveau != null:
		_chiffre("Solidité", "%d PV" % niveau.max_hp)
		if not spec.on_corridor:
			_chiffre("Dégâts", str(niveau.damage))
			_chiffre("Portée", Nombres.francais(niveau.range_cells))
			_chiffre("Cadence", CADENCES.get(spec.type, "—"))
	# Le mur a moins de chiffres : des lignes vides gardent les boutons à leur place.
	while %Chiffres.get_child_count() < LIGNES * %Chiffres.columns:
		_chiffre("", "")
	_montrer()


func _montrer() -> void:
	var serre: bool = _mesures != null and _mesures.tres_court
	%TitreDefenses.visible = not serre
	%RuneDefenses.visible = not serre
	%MargeChiffres.visible = not serre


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
