extends PanelContainer
## Les six poses de magie sont alignées sur les quatre tenues d’un même héros.
## Au sommet du geste, un éclat relie les deux planches sans interrompre le mouvement.

const ECLAT: Shader = preload("res://ui/campagne/eclat_grade.gdshader")

var _groupe := HBoxContainer.new()


func _ready() -> void:
	theme_type_variation = &"PanneauBataille"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var contenu := VBoxContainer.new()
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenu)
	_texte(contenu, "MONTÉE EN GRADE", &"TitreBataille")
	_groupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_groupe.alignment = BoxContainer.ALIGNMENT_CENTER
	contenu.add_child(_groupe)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position.y = -32
	modulate.a = 0.0
	var entree := create_tween()
	entree.tween_property(self, "position:y", 12.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entree.parallel().tween_property(self, "modulate:a", 1.0, 0.2)
	entree.tween_interval(3.0)
	entree.tween_property(self, "modulate:a", 0.0, 0.28)
	entree.tween_callback(queue_free)


func ajouter(nom: String, rangs: String, gain: int, avant: SpriteFrames, apres: SpriteFrames) -> void:
	var colonne := VBoxContainer.new()
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.custom_minimum_size.x = 158
	_groupe.add_child(colonne)
	_texte(colonne, nom, &"TitreBataille")
	var socle := Control.new()
	socle.custom_minimum_size = Vector2(150, 100)
	socle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(socle)
	var grade := _texte(colonne, rangs, &"DetailsBataille")
	var bonus := _texte(colonne, "+%d dégâts" % gain, &"TitreBataille")
	if avant == null or apres == null:
		return
	var acteur := AnimatedSprite2D.new()
	acteur.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	acteur.sprite_frames = avant
	acteur.scale = Vector2(2, 2)
	acteur.position = Vector2(79, 45)
	socle.add_child(acteur)
	var lumiere := ShaderMaterial.new()
	lumiere.shader = ECLAT
	acteur.material = lumiere
	acteur.play(&"repos")
	grade.modulate.a = 0
	bonus.modulate.a = 0
	var jeu := create_tween()
	jeu.tween_interval(0.26 + 0.13 * (_groupe.get_child_count() - 1))
	jeu.tween_callback(acteur.play.bind(&"magie"))
	jeu.tween_interval(0.22)
	jeu.tween_property(lumiere, "shader_parameter/intensite", 1.0, 0.16)
	jeu.tween_callback(_changer_tenue.bind(acteur, apres))
	jeu.tween_property(lumiere, "shader_parameter/intensite", 0.0, 0.29)
	jeu.parallel().tween_property(grade, "modulate:a", 1.0, 0.17)
	jeu.parallel().tween_property(bonus, "modulate:a", 1.0, 0.22).set_delay(0.13)
	jeu.tween_interval(0.18)
	jeu.tween_callback(acteur.play.bind(&"repos"))


func _changer_tenue(acteur: AnimatedSprite2D, tenue: SpriteFrames) -> void:
	acteur.sprite_frames = tenue
	acteur.play(&"magie")
	acteur.set_frame_and_progress(3, 0.0)
	Sound.play("gold", 0.65, 1.12, 300)


func _texte(parent: Control, texte: String, style: StringName) -> Label:
	var ligne := Label.new()
	ligne.theme_type_variation = style
	ligne.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.text = texte
	parent.add_child(ligne)
	return ligne
