class_name PlancheHd
extends Sprite3D
## Sprite du jeu posé debout dans le décor : ancrage au pied, lumière et ombre portée.

const NUANCEUR: Shader = preload("res://game/hd2d/planche.gdshader")
const PIXELS_PAR_CASE: float = 40.0
## Épaisseur du contour des unités et des tours, en cases : un pixel de tour.
const CONTOUR: float = 1.0 / PIXELS_PAR_CASE

static var _matieres: Dictionary = {}

var _lueur: float = 0.0
var _avance: float = 0.0


## `largeur` en cases. `pied` : hauteur du pied dans l'image, en fraction depuis le haut.
static func creer(image: Texture2D, cadre: Vector2, largeur: float, pied: float = 1.0, lueur: float = 0.0) -> PlancheHd:
	var planche: PlancheHd = PlancheHd.new()
	planche.texture = image
	planche.region_enabled = true
	planche.region_rect = Rect2(Vector2.ZERO, cadre)
	planche.pixel_size = largeur / cadre.x
	planche.centered = false
	planche.offset = Vector2(-cadre.x * 0.5, -cadre.y * (1.0 - pied))
	planche.scale.y = CadreHd.REDRESSEMENT
	planche._lueur = lueur
	planche.material_override = matiere(image, lueur)
	return planche


## Pour les unités : voir `avance` dans le nuanceur.
func passer_devant_les_rebords(avance: float) -> void:
	_avance = avance
	material_override = matiere(texture, _lueur, 0.0, _avance)


## Trait sombre autour d'une unité ou d'une tour, pour la détacher d'un décor chargé. Les dessins
## n'ont pas tous la même finesse : l'épaisseur se compte en cases, puis en pixels entiers.
func cerner() -> void:
	var cernee: ShaderMaterial = matiere(texture, _lueur, 0.0, _avance, region_rect.size)
	cernee.set_shader_parameter("contour", maxf(1.0, roundf(CONTOUR / pixel_size)))
	material_override = cernee


## Un corps qui se dissout part en miettes : cernée, chacune deviendrait un point noir.
func effacer_contour() -> void:
	material_override = matiere(texture, _lueur, 0.0, _avance)


func montrer(cadre: Rect2) -> void:
	region_rect = cadre


## Une matière par image : les unités du même type partagent leur appel de rendu.
## `cadre` : taille d'une image, pour les seules planches cernées.
## `vent` : balancement de la cime, en cases, pour les arbres et les herbes.
static func matiere(image: Texture2D, lueur: float, vent: float = 0.0, avance: float = 0.0,
		cadre: Vector2 = Vector2.ZERO) -> ShaderMaterial:
	var cle: String = "%d/%.2f/%.2f/%.2f/%s/%s" % [image.get_rid().get_id(), lueur, vent, avance, cadre, MouvementReduit.actif]
	if not _matieres.has(cle):
		var nouvelle: ShaderMaterial = ShaderMaterial.new()
		nouvelle.shader = NUANCEUR
		nouvelle.set_shader_parameter("planche", image)
		nouvelle.set_shader_parameter("eclat", lueur)
		nouvelle.set_shader_parameter("avance", avance)
		nouvelle.set_shader_parameter("vent", 0.0 if MouvementReduit.actif else vent)
		nouvelle.set_shader_parameter("cadre", cadre)
		_matieres[cle] = nouvelle
	return _matieres[cle]
