class_name PalaisHd
extends Node3D
## Château à défendre : dessin debout, pied fondu dans le terrain, usure.
## Il reste plein devant les ennemis : ils atteignent ses portes et disparaissent en quelques secondes.

const NUANCEUR_PIED: Shader = preload("res://game/hd2d/pied.gdshader")
const TAILLE: Vector2 = Vector2(144, 176)
const IMAGES: int = 12
const PIED: float = 0.95
## La matière s'arrête avant les emplacements de tour posés devant le château.
const DEMI_PROFONDEUR: float = 0.5

var _largeur: float
var _facade: PlancheHd
var _usure: int = 0


## Milieu du château sur la largeur du plateau.
static func milieu(disposition: MapLayoutDto) -> float:
	var fiche: Dictionary = SaisonHd.fiche(disposition.id)
	var centre: float = disposition.castle.x + 0.5
	if fiche.has("recul_palais"):
		return centre + float(fiche["recul_palais"])
	# Un château au bord du plateau rentre entièrement dans le cadre.
	return minf(centre, disposition.width - float(fiche["largeur_palais"]) * 0.5)


static func bord_droit(disposition: MapLayoutDto) -> float:
	return milieu(disposition) + float(SaisonHd.fiche(disposition.id)["largeur_palais"]) * 0.5


func installer(disposition: MapLayoutDto, image: Texture2D) -> void:
	_largeur = SaisonHd.fiche(disposition.id)["largeur_palais"]
	position = Vector3(milieu(disposition), 0, disposition.castle.y + _largeur * 0.5)
	_fondre_au_sol(SaisonHd.fiche(disposition.id)["pied_palais"])
	_facade = PlancheHd.creer(image, TAILLE, _largeur, PIED)
	add_child(_facade)


func teinter(couleur: Color) -> void:
	_facade.modulate = couleur


## Créneaux d'où partent les flèches de la garnison.
func toit() -> Vector3:
	return position + Vector3(0, 3.2, 0.1)


func user(pv: int, maximum: int) -> void:
	_usure = 0
	if pv <= 0:
		_usure = 4
	elif pv * 3 <= maximum:
		_usure = 3
	elif pv * 3 <= maximum * 2:
		_usure = 2
	elif pv < maximum:
		_usure = 1


func animer(temps: float) -> void:
	var numero: int = _usure * IMAGES + int(temps * 10) % IMAGES
	_facade.montrer(TextureCache.frame_rect(_facade.texture, Vector2i(TAILLE), numero))


## La matière du terrain s'amasse au pied, sous une ombre de contact.
func _fondre_au_sol(reglage: Dictionary) -> void:
	var matiere: ShaderMaterial = NatureHd.matiere(NUANCEUR_PIED)
	var demi: Vector2 = Vector2(_largeur * 0.5 + float(reglage["debord"]), DEMI_PROFONDEUR)
	matiere.set_shader_parameter("clair", reglage["clair"])
	matiere.set_shader_parameter("sombre", reglage["sombre"])
	matiere.set_shader_parameter("dispersion", reglage["dispersion"])
	matiere.set_shader_parameter("semis", reglage.get("semis", Color.TRANSPARENT))
	matiere.set_shader_parameter("demi_facade", _largeur * 0.5)
	matiere.set_shader_parameter("demi_tache", demi)
	var sol: PlaneMesh = PlaneMesh.new()
	sol.size = demi * 2
	sol.material = matiere
	var pied: MeshInstance3D = MeshInstance3D.new()
	pied.name = "Pied"
	pied.mesh = sol
	pied.position.y = 0.015
	pied.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pied)
