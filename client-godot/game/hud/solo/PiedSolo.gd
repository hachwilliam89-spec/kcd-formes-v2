class_name PiedSolo
extends PanelContainer
## Pied du HUD : prochaine vague, consigne et lancement, ou jauge du gardien.

const PREPARATION: String = "Choisis une défense, puis une case."
const COMBAT: String = "Sélectionne une tour pour l’inspecter."

var _catalogue: VisualCatalog
var _carte: String
var _mesures: MesuresSolo


func _ready() -> void:
	%Barre.get_parent().resized.connect(_cadrer_liste)
	%Barre.minimum_size_changed.connect(_cadrer_liste)


func presenter(catalogue: VisualCatalog, carte: String, decor: DecorSet) -> void:
	_catalogue = catalogue
	_carte = carte
	%Gardien.illustrer(catalogue, carte)
	%Gardien.presenter(decor)
	consigne(PREPARATION)


func adapter(mesures: MesuresSolo) -> void:
	_mesures = mesures
	%Consigne.visible = mesures.indication_visible
	%Gardien.adapter(mesures)
	for portrait: Control in %Apercu.get_children():
		portrait.custom_minimum_size = Vector2.ONE * mesures.portrait_apercu
	_cadrer_liste()


## `noms` : libellés des ennemis, déjà résolus par le bestiaire.
func annoncer(prevision: WavePreviewDto, noms: PackedStringArray) -> void:
	for ancien: Node in %Apercu.get_children():
		%Apercu.remove_child(ancien)
		ancien.queue_free()
	%ProchaineVague.visible = prevision != null and not prevision.enemy_types.is_empty()
	if not %ProchaineVague.visible:
		return
	%TitreVague.text = "Vague %d" % prevision.wave_number
	%Resume.text = " · ".join(noms)
	%Resume.tooltip_text = %Resume.text
	for indice: int in prevision.enemy_types.size():
		var portrait: Hud.EnemyIcon = Hud.EnemyIcon.new()
		portrait.visual = _catalogue.combattant(prevision.enemy_types[indice], "", _carte)
		portrait.tooltip_text = noms[indice]
		%Apercu.add_child(portrait)
		if _mesures != null:
			portrait.custom_minimum_size = Vector2.ONE * _mesures.portrait_apercu
	_cadrer_liste()


func consigne(texte: String) -> void:
	%Consigne.text = texte


func actualiser_gardien(ennemis: Array[EnemyStateDto]) -> void:
	%Gardien.actualiser(ennemis)
	%Barre.visible = not %Gardien.visible


## La liste prend sa largeur naturelle jusqu'à 28 % de la fenêtre, puis se coupe.
## Elle cède aussi sa place au bouton de lancement quand la barre est trop étroite.
func _cadrer_liste() -> void:
	if _mesures == null or %Resume.text.is_empty():
		return
	var police: Font = %Resume.get_theme_font(&"font")
	var corps: int = %Resume.get_theme_font_size(&"font_size")
	var naturelle: float = police.get_string_size(%Resume.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var voisins: float = %Barre.get_combined_minimum_size().x - %Resume.custom_minimum_size.x
	var libre: float = maxf(0, %Barre.get_parent().size.x - voisins)
	%Resume.custom_minimum_size.x = minf(minf(ceilf(naturelle) + 1, _mesures.taille.x * 0.28), libre)
