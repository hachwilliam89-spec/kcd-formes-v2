class_name Invitation
extends VBoxContainer
## Vignette et code du salon, comme RoomCode.tsx.

@onready var _apercu: TextureRect = TextureRect.new()
@onready var duche: Label = Label.new()
@onready var code: LineEdit = LineEdit.new()
@onready var copier: Button = Button.new()
@onready var aide: Label = Label.new()


func _ready() -> void:
	_apercu.custom_minimum_size.y = 114
	_apercu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_apercu.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_apercu)
	duche.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duche.theme_type_variation = &"TitreBataille"
	duche.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(duche)
	var titre: Label = Label.new()
	titre.theme_type_variation = &"DetailsBataille"
	titre.text = "Code d’invitation"
	add_child(titre)
	var ligne: HBoxContainer = HBoxContainer.new()
	add_child(ligne)
	code.editable = false
	code.theme_type_variation = &"CodeInvitation"
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.size_flags_horizontal = SIZE_EXPAND_FILL
	ligne.add_child(code)
	copier.theme_type_variation = &"CommandeBataille"
	copier.pressed.connect(_copier)
	ligne.add_child(copier)
	aide.text = "Sélectionne le code et copie-le pour inviter un ami."
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aide.theme_type_variation = &"DetailsBataille"
	add_child(aide)


func presenter(valeur: String, carte: String, image: Texture2D = null) -> void:
	_apercu.texture = image
	_apercu.visible = image != null
	var saison: String = MapNames.SAISONS.get(carte, "")
	duche.text = MapNames.label(carte)
	if not saison.is_empty():
		duche.text = saison + " · " + duche.text
	if code.text != valeur:
		code.text = valeur
		copier.text = "Copier"
		aide.hide()


func _copier() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		resultat_copie(false)
		return
	DisplayServer.clipboard_set(code.text)
	resultat_copie(DisplayServer.clipboard_get() == code.text)


func resultat_copie(reussie: bool) -> void:
	copier.text = "Copié" if reussie else "Copier"
	aide.visible = not reussie
	if not reussie:
		code.grab_focus()
		code.select_all()
