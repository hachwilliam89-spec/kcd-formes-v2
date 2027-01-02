class_name Invitation
extends VBoxContainer
## Duché de la partie et code à donner à l'autre joueur, comme RoomCode.tsx.

@onready var vue: VueDuche = VueDuche.new()
@onready var duche: Label = Label.new()
@onready var code: LineEdit = LineEdit.new()
@onready var copier: Button = Button.new()
@onready var aide: Label = Label.new()


func _ready() -> void:
	theme_type_variation = &"SalonSerre"
	vue.hide()
	add_child(vue)
	_libelle(duche, &"SalonDuche")
	var titre: Label = Label.new()
	titre.text = "CODE D’INVITATION"
	_libelle(titre, &"SalonRubrique")
	var ligne: HBoxContainer = HBoxContainer.new()
	add_child(ligne)
	code.editable = false
	code.theme_type_variation = &"SalonCode"
	code.texture_filter = TEXTURE_FILTER_LINEAR
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.size_flags_horizontal = SIZE_EXPAND_FILL
	ligne.add_child(code)
	copier.theme_type_variation = &"SalonCommande"
	copier.texture_filter = TEXTURE_FILTER_LINEAR
	copier.custom_minimum_size.x = 92
	copier.pressed.connect(_copier)
	ligne.add_child(copier)
	aide.text = "Sélectionne le code et copie-le pour inviter un ami."
	_libelle(aide, &"SalonAttente")


func presenter(valeur: String, carte: String, fresque: Texture2D = null) -> void:
	vue.presenter(fresque, carte)
	var saison: String = MapNames.SAISONS.get(carte, "")
	duche.text = MapNames.label(carte)
	if not saison.is_empty():
		duche.text = saison + " · " + duche.text
	if code.text != valeur:
		code.text = valeur
		copier.text = "Copier"
		aide.hide()


func _libelle(libelle: Label, style: StringName) -> void:
	libelle.theme_type_variation = style
	libelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	libelle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	libelle.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(libelle)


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
