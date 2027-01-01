class_name PlateauHd
extends SubViewport
## Le HUD fournit le rectangle disponible. Le relief reste dans son propre monde,
## y compris en changeant de carte dans un salon ou en revenant à l’accueil.

const DECOR: String = "res://visuals/hd2d/%s/decor.json"
const PALAIS: String = "res://assets/duchies/%s.png"
const FOCALE: Shader = preload("res://game/hd2d/focale.gdshader")

var camera: CadreHd = CadreHd.new()
var combat: CombatHd = CombatHd.new()
var relief: ReliefHd = ReliefHd.new()
var intemperies: IntemperiesHd = IntemperiesHd.new()
var _disposition: MapLayoutDto
var _taille: Vector2
var _finesse: FinesseImage = FinesseImage.new()


func _init() -> void:
	own_world_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _process(delta: float) -> void:
	if _finesse.suivre(delta):
		_alleger()


## La taille de la vue ne change pas : les cases visées et les repères restent en place.
func _alleger() -> void:
	scaling_3d_scale = _finesse.valeur


func installer(disposition: MapLayoutDto, catalogue: VisualCatalog, lecteur: TickPlayer, histoire: bool) -> void:
	_disposition = disposition
	_taille = Grid.map_size(disposition.size())
	size = Vector2i(_taille * 1.5)
	var carte: String = disposition.id
	var decor: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DECOR % carte))
	# Seuls les motifs viennent de l’export. La grille est celle de cette partie.
	add_child(camera)
	camera.make_current()
	var marge: float = ReliefHd.RECUL_PORTAIL + 1.05
	var cadre := Rect2(Vector2(-marge, -1.5), Vector2(disposition.size()) + Vector2(2.0 * marge, 2.4))
	cadre = cadre.expand(Vector2(PalaisHd.bord_droit(disposition) + 0.6, 0))
	camera.cadrer(cadre)
	add_child(relief)
	OrnementsHd.completer(disposition, decor["motifs"])
	relief.construire(carte, disposition, decor["motifs"])
	add_child(intemperies)
	intemperies.niveau_du_lac.connect(relief.soulever_lac)
	intemperies.installer(disposition)
	_animer_le_decor(carte, decor["motifs"])
	var ambiance: AmbianceHd = AmbianceHd.new()
	add_child(ambiance)
	var heure: String = "crepuscule" if histoire else "jour"
	ambiance.installer(carte)
	ambiance.regler(carte, heure, camera.recul())
	combat.name = "Combat"
	add_child(combat)
	combat.catalogue = catalogue
	combat.preparer(disposition, TextureCache.get_texture(PALAIS % carte))
	combat.suivre(lecteur)
	_finir_image(SaisonHd.lumiere(carte, heure))


func _animer_le_decor(carte: String, motifs: Array) -> void:
	var vie: Dictionary = SaisonHd.fiche(carte)["vie"]
	relief.aerer(vie)
	var vegetation: VegetationHd = VegetationHd.new()
	add_child(vegetation)
	vegetation.semer(relief, _disposition, motifs, vie["vegetation"])
	var souffles: SoufflesHd = SoufflesHd.new()
	add_child(souffles)
	souffles.installer(relief, motifs, vie["fumee"])
	var vols: VolsHd = VolsHd.new()
	add_child(vols)
	vols.lancer(vie["vols"], _disposition, vegetation.fleurs)


func _finir_image(lumiere: Dictionary) -> void:
	var effet: ColorRect = ColorRect.new()
	effet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var matiere: ShaderMaterial = ShaderMaterial.new()
	matiere.shader = FOCALE
	matiere.set_shader_parameter("rais", lumiere["soleil"])
	matiere.set_shader_parameter("force_rais", lumiere["rais"])
	var chaleur: float = SaisonHd.fiche(_disposition.id)["vie"]["chaleur"]
	matiere.set_shader_parameter("chaleur", 0.0 if MouvementReduit.actif else chaleur)
	effet.material = matiere
	add_child(effet)
	var jauges: JaugesHd = JaugesHd.new()
	jauges.camera = camera
	jauges.combat = combat
	add_child(jauges)


## Flaques sur la route, ronds de pluie sur l'eau et la boue : de 0 (sec) à 1 (averse).
func mouiller(force: float) -> void:
	relief.mouiller(force)
	intemperies.pleuvoir(force)


func case_sous(point: Vector2) -> Vector2i:
	return camera.case_sous(point * Vector2(size) / _taille, _disposition)


## Repère des tracés existants, centré sur la vraie case projetée. Les portées
## suivent la pente de la vue tandis que les libellés et les sprites restent droits.
func repere(cellule: Vector2i, debout: bool = false) -> Transform2D:
	var centre: Vector2 = Grid.cell_center(cellule)
	var lieu: Vector3 = CadreHd.vers_monde(Vector2(cellule), CadreHd.hauteur_de(cellule, _disposition))
	var rapport: Vector2 = _taille / Vector2(size)
	var point: Vector2 = camera.unproject_position(lieu) * rapport
	var pas: Vector2 = (camera.unproject_position(lieu + Vector3.RIGHT) * rapport - point) / Grid.CELL_SIZE
	var hauteur: float = pas.x
	if not debout:
		hauteur = (camera.unproject_position(lieu + Vector3.BACK).y * rapport.y - point.y) / Grid.CELL_SIZE
	var echelle: Vector2 = Vector2(pas.x, hauteur)
	return Transform2D(0.0, echelle, 0.0, point - centre * echelle)
