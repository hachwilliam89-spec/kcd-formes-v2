class_name EauxHd
extends RefCounted
## Eaux du paysage, hors de la grille : la rivière au pied du plateau, la chute du fond
## et son bassin. Elles ne montent pas avec la crue, qui reste celle du lac.

const RIVIERE: Shader = preload("res://game/hd2d/riviere.gdshader")
const CHUTE: Shader = preload("res://game/hd2d/chute.gdshader")
const BASSIN: float = 0.24
const DEMI_LARGEUR: float = 0.72
const MARCHES: int = 10


static func couler(relief: ReliefHd, disposition: MapLayoutDto) -> void:
	var terrain: TerrainHd = relief.terrain
	var eau: Dictionary = SaisonHd.fiche(disposition.id)["eau"]
	var zone := Rect2(terrain.origine.x, disposition.height + 0.5, disposition.width + 16.0, TerrainHd.MARGES.w - 0.5)
	_nappe(relief, "Riviere", zone, TerrainHd.RIVIERE, terrain.rives(TerrainHd.RIVE), eau)
	if not terrain.chute.is_finite():
		return
	var rayon: Vector2 = Vector2.ONE * (TerrainHd.LARGEUR_BASSIN + 0.6)
	_nappe(relief, "Bassin", Rect2(terrain.chute - rayon, rayon * 2), BASSIN, terrain.rives(TerrainHd.TERRASSE), eau)
	_chute(relief, eau)
	_embruns(relief, eau)


static func _nappe(relief: ReliefHd, nom: String, zone: Rect2, niveau: float, rives: Texture2D, eau: Dictionary) -> void:
	var plan: PlaneMesh = PlaneMesh.new()
	plan.size = zone.size
	plan.material = _matiere(RIVIERE, eau)
	var matiere: ShaderMaterial = plan.material
	matiere.set_shader_parameter("rives", rives)
	matiere.set_shader_parameter("origine", Vector2(relief.terrain.origine))
	matiere.set_shader_parameter("etendue", Vector2(relief.terrain.cotes - Vector2i.ONE) / TerrainHd.FINESSE)
	if nom == "Bassin":
		matiere.set_shader_parameter("source", relief.terrain.chute + Vector2(0, -0.45))
	var nappe: MeshInstance3D = MeshInstance3D.new()
	nappe.name = nom
	nappe.mesh = plan
	nappe.position = Vector3(zone.get_center().x, niveau, zone.get_center().y)
	nappe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	relief.add_child(nappe)


## La nappe glisse sur la crête, bascule, puis tombe dans le bassin.
static func _chute(relief: ReliefHd, eau: Dictionary) -> void:
	var pied: Vector2 = relief.terrain.chute + Vector2(0, -0.34)
	var sommet: float = relief.terrain.hauteur_en(pied - Vector2(0, 1.2))
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profil: Array[Vector3] = [Vector3(pied.x, sommet + 0.03, pied.y - 1.5)]
	for i: int in MARCHES + 1:
		var part: float = float(i) / MARCHES
		profil.append(Vector3(pied.x, lerpf(sommet + 0.03, BASSIN, part * part * 0.35 + part * 0.65), pied.y - 0.3 * pow(1.0 - part, 2.0)))
	var longueur: float = 0.0
	for i: int in profil.size() - 1:
		var suite: float = longueur + profil[i].distance_to(profil[i + 1])
		var coins: Array[Array] = [[-1, i, longueur], [1, i, longueur], [1, i + 1, suite], [-1, i, longueur], [1, i + 1, suite], [-1, i + 1, suite]]
		for coin: Array in coins:
			surface.set_normal(Vector3(0, 0.3, 0.95))
			surface.set_uv(Vector2(float(coin[0]) * DEMI_LARGEUR, coin[2]))
			surface.add_vertex(profil[coin[1]] + Vector3(float(coin[0]) * DEMI_LARGEUR, 0, 0))
		longueur = suite
	var nappe: MeshInstance3D = MeshInstance3D.new()
	nappe.name = "Chute"
	nappe.mesh = surface.commit()
	nappe.material_override = _matiere(CHUTE, eau)
	(nappe.material_override as ShaderMaterial).set_shader_parameter("longueur", longueur)
	relief.add_child(nappe)


static func _embruns(relief: ReliefHd, eau: Dictionary) -> void:
	if MouvementReduit.actif or float(eau["gel"]) > 0.5:
		return
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.vertex_color_use_as_albedo = true
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matiere.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	matiere.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	matiere.albedo_texture = MotifsVie.peindre(MotifsVie.ROND, {"a": Color.WHITE})
	var panneau: QuadMesh = QuadMesh.new()
	panneau.size = Vector2.ONE * 0.3
	panneau.material = matiere
	var embruns: CPUParticles3D = CPUParticles3D.new()
	embruns.name = "Embruns"
	embruns.mesh = panneau
	embruns.amount = 26
	embruns.lifetime = 1.5
	embruns.preprocess = 1.5
	embruns.position = Vector3(relief.terrain.chute.x, BASSIN + 0.1, relief.terrain.chute.y - 0.35)
	embruns.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embruns.emission_box_extents = Vector3(DEMI_LARGEUR, 0.02, 0.1)
	embruns.direction = Vector3(0, 1, 0.5)
	embruns.spread = 38
	embruns.initial_velocity_min = 0.25
	embruns.initial_velocity_max = 0.7
	embruns.gravity = Vector3(0.12, -0.25, 0.1)
	embruns.scale_amount_min = 0.4
	embruns.scale_amount_max = 1.1
	var fondu: Gradient = Gradient.new()
	fondu.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.0)])
	fondu.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	embruns.color_ramp = fondu
	embruns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	relief.add_child(embruns)


static func _matiere(nuanceur: Shader, eau: Dictionary) -> ShaderMaterial:
	var matiere: ShaderMaterial = NatureHd.matiere(nuanceur)
	matiere.set_shader_parameter("flots", PackedColorArray(eau["flots"]))
	matiere.set_shader_parameter("gel", eau["gel"])
	matiere.set_shader_parameter("flottants", eau["flottants"])
	return matiere
