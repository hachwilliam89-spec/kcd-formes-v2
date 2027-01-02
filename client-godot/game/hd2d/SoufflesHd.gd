class_name SoufflesHd
extends Node3D
## Fumée des cheminées et des bivouacs, braises des feux et éclats de la glace, un seul lot par effet.

const CHEMINEES: Dictionary = {"Maison": Vector3(0.28, 0.51, 0), "lodge": Vector3(0.22, 1.0, 0), "chalet": Vector3(0.24, 0.98, 0), "fire": Vector3(0, 0.6, -0.05)}
const GLACES: Array[String] = ["crystal", "wellIce", "shrine"]


func installer(relief: ReliefHd, motifs: Array, teinte_fumee: Color) -> void:
	var cheminees: PackedVector3Array = []
	var feux: PackedVector3Array = []
	var glaces: PackedVector3Array = []
	for motif: Dictionary in motifs:
		var genre: String = motif["kind"]
		var pied: Vector3 = relief.pied_de(motif)
		if CHEMINEES.has(genre):
			cheminees.append(pied + (CHEMINEES[genre] as Vector3) * Vector3(1, CadreHd.REDRESSEMENT, 1))
		if genre in ReliefHd.FEUX and genre != "beacon":
			feux.append(pied + Vector3(0, 0.75, 0.05))
		elif genre in GLACES:
			glaces.append(pied + Vector3(0, 0.45, 0.1))
	_fumer(cheminees, teinte_fumee)
	_couver(feux)
	_scintiller(glaces)


func _fumer(points: PackedVector3Array, teinte: Color) -> void:
	var fumee: CPUParticles3D = _lot(points, 9, 3.6, MotifsVie.BOUFFEE, {"a": Color.WHITE, "b": Color(0.78, 0.78, 0.84)}, 0.3)
	if fumee == null:
		return
	fumee.direction = Vector3(0.22, 1, 0)
	fumee.spread = 6
	fumee.initial_velocity_min = 0.36
	fumee.initial_velocity_max = 0.46
	fumee.gravity = Vector3(0.1, 0, 0)
	fumee.scale_amount_curve = _courbe(0.4, 1.0, 1.7)
	fumee.color_ramp = _fondu([Color(teinte, 0.6), Color(teinte, 0.42), Color(teinte, 0.18), Color(teinte, 0.0)])


func _couver(points: PackedVector3Array) -> void:
	var braises: CPUParticles3D = _lot(points, 6, 1.5, MotifsVie.ROND, {"a": Color.WHITE}, 0.05)
	if braises == null:
		return
	braises.spread = 24
	braises.initial_velocity_min = 0.5
	braises.initial_velocity_max = 1.1
	braises.gravity = Vector3(0.25, 0.2, 0)
	braises.color_ramp = _fondu([Color(1.0, 0.86, 0.45), Color(1.0, 0.55, 0.16), Color(0.85, 0.2, 0.08, 0.0)])


func _scintiller(points: PackedVector3Array) -> void:
	var eclats: CPUParticles3D = _lot(points, 2, 1.8, MotifsVie.ETINCELLE, {"a": Color(0.72, 0.9, 1, 0.8), "b": Color.WHITE}, 0.34)
	if eclats == null:
		return
	# Un départ dispersé, sans vitesse : l'éclat s'allume et s'éteint sur la glace.
	eclats.direction = Vector3(1, 0.6, 0)
	eclats.spread = 180
	eclats.initial_velocity_min = 0.04
	eclats.initial_velocity_max = 0.14
	eclats.scale_amount_curve = _courbe(0.0, 1.0, 0.0)


func _lot(points: PackedVector3Array, par_point: int, duree: float, dessin: Array[String],
		palette: Dictionary, taille: float) -> CPUParticles3D:
	if points.is_empty() or MouvementReduit.actif:
		return null
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.vertex_color_use_as_albedo = true
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matiere.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	matiere.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	matiere.albedo_texture = MotifsVie.peindre(dessin, palette)
	var panneau: QuadMesh = QuadMesh.new()
	panneau.size = Vector2.ONE * taille
	panneau.material = matiere
	var lot: CPUParticles3D = CPUParticles3D.new()
	lot.mesh = panneau
	lot.amount = par_point * points.size()
	lot.lifetime = duree
	lot.preprocess = duree
	lot.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	lot.emission_points = points
	lot.direction = Vector3.UP
	lot.gravity = Vector3.ZERO
	lot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lot)
	return lot


func _courbe(debut: float, milieu: float, fin: float) -> Curve:
	var courbe: Curve = Curve.new()
	courbe.max_value = 2.0
	courbe.add_point(Vector2(0, debut))
	courbe.add_point(Vector2(0.5, milieu))
	courbe.add_point(Vector2(1, fin))
	return courbe


func _fondu(couleurs: Array[Color]) -> Gradient:
	var fondu: Gradient = Gradient.new()
	fondu.colors = PackedColorArray(couleurs)
	fondu.offsets = PackedFloat32Array(range(couleurs.size()).map(func(i: int) -> float: return float(i) / (couleurs.size() - 1)))
	return fondu
