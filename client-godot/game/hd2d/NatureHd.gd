class_name NatureHd
extends RefCounted
## Matières des sols, de l'eau et de l'air : même grain, même heure pour toutes.

static var _grain: ImageTexture


static func matiere(nuanceur: Shader) -> ShaderMaterial:
	var nouvelle: ShaderMaterial = ShaderMaterial.new()
	nouvelle.shader = nuanceur
	preparer(nouvelle)
	return nouvelle


## Pour un nuanceur qui inclut nature.gdshaderinc.
static func preparer(ancienne: ShaderMaterial) -> void:
	ancienne.set_shader_parameter("grain", grain())
	ancienne.set_shader_parameter("allure", 0.0 if MouvementReduit.actif else 1.0)


## Bruit continu d'un bord à l'autre, calculé une fois pour toutes les cartes.
static func grain() -> ImageTexture:
	if _grain == null:
		var bruit: FastNoiseLite = FastNoiseLite.new()
		bruit.seed = 21
		bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		bruit.frequency = 1.0 / 16
		bruit.fractal_octaves = 2
		_grain = ImageTexture.create_from_image(bruit.get_seamless_image(128, 128))
	return _grain
