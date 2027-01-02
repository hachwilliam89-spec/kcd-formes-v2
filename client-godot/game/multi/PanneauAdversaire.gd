class_name PanneauAdversaire
extends PanelContainer
## Château de l'adversaire : nom, points de vie, vague, aperçu de son plateau et tours posées.

var _catalogue: VisualCatalog
var _atlas: Fortifications
var _legende: String = "?"
@onready var _jauge: Hud.CastleBar = Hud.CastleBar.new()


func _ready() -> void:
	%OppBox.add_child(_jauge)
	%OppBox.move_child(_jauge, 1)


func presenter(catalogue: VisualCatalog, atlas: Fortifications, carte: MapLayoutDto, sol: Texture2D) -> void:
	_catalogue = catalogue
	_atlas = atlas
	_legende = "?"
	%MiniBoard.setup(carte, sol)


func adapter(mesures: MesuresMulti) -> void:
	_jauge.custom_minimum_size.y = mesures.jauge
	# Sur un écran court, l'aperçu passe avant le détail des tours.
	%Legende.visible = not mesures.tres_court or not mesures.large


func montrer(adverse: VersusViewDto.Opponent) -> void:
	%MiniBoard.show_opponent(adverse)
	if adverse == null:
		return
	%NomAdverse.text = adverse.username
	%Vaincu.visible = adverse.defeated
	%PvAdverse.text = "%d / %d" % [maxi(adverse.castle_hp, 0), adverse.castle_max_hp]
	_jauge.ratio = float(adverse.castle_hp) / maxi(1, adverse.castle_max_hp)
	_jauge.queue_redraw()
	%OppInfo.text = "Vague %d  ·  %d tués" % [adverse.wave, adverse.score]
	_compter_tours(adverse.towers)


func _compter_tours(tours: Array[VersusViewDto.Blip]) -> void:
	var nombres: Dictionary[String, int] = {}
	for tour: VersusViewDto.Blip in tours:
		nombres[tour.type] = nombres.get(tour.type, 0) + 1
	# Un état arrive à chaque tick : ne reconstruire la légende que si elle change.
	if str(nombres) == _legende:
		return
	_legende = str(nombres)
	for ancien: Node in %Legende.get_children():
		%Legende.remove_child(ancien)
		ancien.queue_free()
	if nombres.is_empty():
		_ajouter_texte("Aucune tour posée", &"DuelScore")
	# Toujours dans le même ordre : un tir ou une pose ne mélange pas la légende.
	for type: String in MiniBoard.TOWER_COLOR:
		if nombres.has(type):
			_ajouter_tour(type, nombres[type])


func _ajouter_tour(type: String, nombre: int) -> void:
	var portrait: PortraitTour = PortraitTour.new()
	portrait.type = type
	portrait.atlas = _atlas
	portrait.repli = _catalogue.tower(type).base_texture()
	portrait.grand = true
	portrait.remplissage = 1.0
	portrait.custom_minimum_size = Vector2(32 if type == "WALL" else 21, 32)
	portrait.tooltip_text = TowerNames.label(type)
	%Legende.add_child(portrait)
	# Le nombre prend la couleur des carrés de l'aperçu.
	_ajouter_texte("×%d " % nombre, &"DuelTours", MiniBoard.TOWER_COLOR[type])


func _ajouter_texte(texte: String, style: StringName, teinte: Color = Color.WHITE) -> void:
	var libelle: Label = Label.new()
	libelle.text = texte
	libelle.theme_type_variation = style
	libelle.self_modulate = teinte
	libelle.texture_filter = TEXTURE_FILTER_LINEAR
	libelle.size_flags_vertical = SIZE_SHRINK_CENTER
	%Legende.add_child(libelle)
