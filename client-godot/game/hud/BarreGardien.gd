class_name BarreGardien
extends VBoxContainer
## En duel, plusieurs gardiens peuvent arriver ensemble (BattleHud.tsx).

var jauge: Hud.CastleBar = Hud.CastleBar.new()
var _titre: Label = Label.new()
var _nom: String = "Boss"


func _init() -> void:
	hide()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titre.theme_type_variation = &"DetailsBataille"
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_titre)
	jauge.hostile = true
	jauge.custom_minimum_size.y = 12
	add_child(jauge)


func presenter(decor: DecorSet) -> void:
	var presentation: Dictionary = decor.presentation if decor != null else {}
	_nom = presentation.get("bestiaire", {}).get("BOSS_WARLORD", {}).get("title", "Boss")


func actualiser(ennemis: Array[EnemyStateDto]) -> void:
	var nombre: int = 0
	var pv: int = 0
	var maximum: int = 0
	for ennemi: EnemyStateDto in ennemis:
		if ennemi.type == "BOSS_WARLORD":
			nombre += 1
			pv += ennemi.hp
			maximum += ennemi.max_hp
	visible = maximum > 0
	if not visible:
		return
	_montrer(nombre, pv, maximum)
	jauge.ratio = float(pv) / maximum
	jauge.queue_redraw()


func _montrer(nombre: int, pv: int, maximum: int) -> void:
	var groupe: String = " ×%d" % nombre if nombre > 1 else ""
	_titre.text = "%s%s    %d / %d" % [_nom, groupe, pv, maximum]
