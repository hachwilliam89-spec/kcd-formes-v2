class_name VolsHd
extends Node3D
## Ce qui vole au-dessus du décor : oiseaux de passage ou en ronde, papillons et
## tourbillon de feuilles ou de sable. Décor seulement, aucun effet sur la partie.

const PIXELS_PAR_CASE: float = 22.0
## Le passage suit le fond du plateau, loin des combats.
const LIGNE_DE_PASSAGE: float = 1.2
const HAUTEUR_DE_VOL: float = 3.4
const DEBORD: float = 6.0
const CENTRE_RONDE: Vector3 = Vector3(13.5, 3.2, 1.0)

var _temps: float = 0.0
var _groupes: Array[Dictionary] = []
var _largeur: float


## `vols` : une fiche par groupe, avec son `allure` (passage, ronde, papillon, tourbillon).
func lancer(vols: Array, disposition: MapLayoutDto, fleurs: Array[Vector3]) -> void:
	_largeur = disposition.width
	for vol: Dictionary in vols:
		var image: Texture2D = MotifsVie.peindre(vol["dessin"], vol["palette"])
		var poses: int = vol.get("poses", 1)
		var panneau: QuadMesh = QuadMesh.new()
		panneau.size = Vector2(float(image.get_width()) / poses, image.get_height()) / PIXELS_PAR_CASE * float(vol["echelle"])
		var matiere: ShaderMaterial = NatureHd.matiere(preload("res://game/hd2d/vol.gdshader"))
		matiere.set_shader_parameter("planche", image)
		matiere.set_shader_parameter("poses", float(poses))
		matiere.set_shader_parameter("battements", float(vol.get("battements", 0.0)))
		panneau.material = matiere
		var groupe: Dictionary = vol.duplicate()
		groupe["lot"] = _poser_lot(panneau, int(vol["nombre"]), vol.get("couleurs", [Color.WHITE]))
		groupe["fleurs"] = fleurs
		_groupes.append(groupe)
	_deplacer()


func _poser_lot(panneau: QuadMesh, nombre: int, couleurs: Array) -> MultiMesh:
	var lot: MultiMesh = MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.use_custom_data = true
	lot.use_colors = true
	lot.mesh = panneau
	lot.instance_count = nombre
	for i: int in nombre:
		lot.set_instance_custom_data(i, Color(fposmod(i * 0.37, 1.0), 0.35, 0, 0))
		lot.set_instance_color(i, couleurs[i % couleurs.size()])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = lot
	# Le lot se déplace : sans boîte fixe, il serait parfois jugé hors champ.
	instance.custom_aabb = AABB(Vector3(-10, -2, -10), Vector3(44, 10, 40))
	add_child(instance)
	return lot


func _process(delta: float) -> void:
	if MouvementReduit.actif:
		return
	_temps += delta
	_deplacer()


func _deplacer() -> void:
	for groupe: Dictionary in _groupes:
		var lot: MultiMesh = groupe["lot"]
		for i: int in lot.instance_count:
			var lieu: Vector3 = _situer(groupe, i, _temps)
			var vers_la_gauche: bool = _situer(groupe, i, _temps + 0.05).x < lieu.x
			var base: Basis = Basis.from_scale(Vector3(-1.0 if vers_la_gauche else 1.0, CadreHd.REDRESSEMENT, 1))
			if groupe["allure"] == "tourbillon":
				base = base.rotated(Vector3.BACK, _temps * 5 + i)
			lot.set_instance_transform(i, Transform3D(base, lieu))


func _situer(groupe: Dictionary, i: int, temps: float) -> Vector3:
	match str(groupe["allure"]):
		"ronde":
			return _en_ronde(i, temps)
		"papillon":
			return _pres_des_fleurs(groupe["fleurs"], i, temps)
		"tourbillon":
			return _dans_le_tourbillon(i, int(groupe["nombre"]), temps, float(groupe["periode"]))
	return _de_passage(i, temps, float(groupe["periode"]))


## Une formation en V traverse le ciel, puis revient dans l'autre sens.
func _de_passage(i: int, temps: float, periode: float) -> Vector3:
	var trajet: int = floori(temps / periode)
	var retour: bool = trajet % 2 == 1
	var avance: float = fposmod(temps, periode) * 2.6
	var rang: int = (i + 1) >> 1
	var aile: float = -1.0 if i % 2 == 0 else 1.0
	var x: float = -DEBORD + avance - rang * 0.85
	if retour:
		x = _largeur - x
	return Vector3(x, HAUTEUR_DE_VOL + 0.18 * sin(temps * 1.3 + i), LIGNE_DE_PASSAGE + aile * rang * 0.5 + (trajet % 3) * 0.8)


func _en_ronde(i: int, temps: float) -> Vector3:
	var angle: float = temps * (0.34 + 0.05 * i) + i * 2.4
	var rayon: float = 2.4 + i * 0.9
	return CENTRE_RONDE + Vector3(cos(angle) * rayon * 1.5, i * 0.35 + 0.2 * sin(temps * 0.7 + i), sin(angle) * rayon * 0.6)


func _pres_des_fleurs(fleurs: Array[Vector3], i: int, temps: float) -> Vector3:
	if fleurs.is_empty():
		return Vector3.DOWN * 10
	var fleur: Vector3 = fleurs[i * 7 % fleurs.size()]
	var phase: float = temps * 0.8 + i * 1.9
	return fleur + Vector3(sin(phase) * 0.7 + sin(phase * 2.3) * 0.2,
		0.5 + 0.22 * sin(phase * 3.1), cos(phase * 0.7) * 0.4)


## Le tourbillon longe le fond du plateau, se défait, puis repart.
func _dans_le_tourbillon(i: int, nombre: int, temps: float, periode: float) -> Vector3:
	var avance: float = fposmod(temps, periode) * 1.7
	var part: float = float(i) / nombre
	var montee: float = fposmod(part + temps * 0.28, 1.0)
	var angle: float = temps * 4.2 + part * TAU * 3
	var rayon: float = (0.1 + montee * 0.55) * (0.6 + 0.4 * sin(i * 5.3))
	return Vector3(-3.0 + avance + cos(angle) * rayon + sin(temps * 0.9) * 0.3,
		CadreHd.HAUTEUR_TERRASSE + 0.1 + montee * 1.7, 0.45 + sin(angle) * rayon * 0.6)
