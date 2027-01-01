class_name PlancheHd
extends Sprite3D
## Sprite du jeu posé debout dans le décor : ancrage au pied, lumière et ombre portée.

const NUANCEUR: Shader = preload("res://game/hd2d/planche.gdshader")
const PIXELS_PAR_CASE: float = 40.0

static var _matieres: Dictionary = {}

var _au_jour: bool = false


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
	planche.material_override = matiere(image, lueur)
	return planche


func montrer(cadre: Rect2) -> void:
	region_rect = cadre


## Un ennemi vu à travers le château échappe à son ombre pour rester lisible.
func mettre_au_jour(actif: bool) -> void:
	if _au_jour == actif:
		return
	_au_jour = actif
	material_override = matiere(texture, 0.0, 0.0, actif)


## Une matière par image : les unités du même type partagent leur appel de rendu.
## `vent` : balancement de la cime, en cases, pour les arbres et les herbes.
static func matiere(image: Texture2D, lueur: float, vent: float = 0.0, au_jour: bool = false) -> ShaderMaterial:
	var cle: String = "%d/%.2f/%.2f/%s/%s" % [image.get_rid().get_id(), lueur, vent, au_jour, MouvementReduit.actif]
	if not _matieres.has(cle):
		var nouvelle: ShaderMaterial = ShaderMaterial.new()
		nouvelle.shader = NUANCEUR
		nouvelle.set_shader_parameter("planche", image)
		nouvelle.set_shader_parameter("eclat", lueur)
		nouvelle.set_shader_parameter("vent", 0.0 if MouvementReduit.actif else vent)
		nouvelle.set_shader_parameter("au_jour", float(au_jour))
		_matieres[cle] = nouvelle
	return _matieres[cle]
