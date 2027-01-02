class_name BoisHd
extends RefCounted
## Arbres et rochers des duchés (`peindre-arbres.mjs`). Chaque duché mêle six essences,
## de la plus grande à la plus petite. L'âge suit la place libre derrière le tronc : une
## cime ne couvre ni emplacement, ni voie, ni vortex.

const DOSSIER: String = "res://visuals/hd2d/%s/"
const ESSENCES: int = 6
const ROCHERS: int = 3
const PIXELS_PAR_CASE: float = 24.0
const VENT: float = 0.013
## Devant une entrée, rien ne dépasse : le gouffre et l'ennemi qui en sort restent visibles.
const ENTREE_DEGAGEE: float = 4.6
const MARGE_CIME: float = 0.42

var _relief: ReliefHd
var _disposition: MapLayoutDto
var _arbres: Array[Texture2D] = []
var _rochers: Array[Texture2D] = []
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()
var _pieds: Array[Vector2] = []


static func planter(relief: ReliefHd, disposition: MapLayoutDto, motifs: Array) -> void:
	var bois: BoisHd = BoisHd.new()
	bois._relief = relief
	bois._disposition = disposition
	bois._hasard.seed = 11
	var dossier: String = DOSSIER % disposition.id
	for numero: int in ESSENCES:
		bois._arbres.append(load(dossier + "essence-%d.png" % numero))
	for numero: int in ROCHERS:
		bois._rochers.append(load(dossier + "rocher-%d.png" % numero))
	bois._du_plateau(motifs)
	bois._des_hauteurs(SaisonHd.fiche(disposition.id)["arbres_au_loin"], motifs)
	bois._des_rives()
	bois._eboulis(motifs)


func _du_plateau(motifs: Array) -> void:
	for motif: Dictionary in motifs:
		if motif["kind"] == "tree":
			var lieu := Vector2(motif["x"], motif["y"])
			if not _devant_la_chute(lieu) and not _disposition.is_buildable(Vector2i(lieu.floor())):
				_pousser(lieu, _ciel_libre(lieu))


## Une forêt serrée sur les crêtes, plus claire en approchant du plateau.
func _des_hauteurs(densite: float, motifs: Array) -> void:
	for z: int in range(-9, _disposition.height - 1):
		for x: int in range(-7, _disposition.width + 7):
			var lieu := Vector2(x + _hasard.randf_range(0.2, 0.8), z + _hasard.randf_range(0.3, 0.95))
			var tirage: float = _hasard.randf()
			if _disposition.contains(Vector2i(x, z)) or _relief.borde_une_issue(x, z) or _devant_la_chute(lieu):
				continue
			var sur_la_crete: bool = _relief.hauteur(x, z) > CadreHd.HAUTEUR_TERRASSE + 0.1
			if tirage > (densite * 1.5 if sur_la_crete else densite * 0.5) or _encombre(lieu, motifs):
				continue
			if _falaise_proche(lieu):
				continue
			_pousser(lieu, _ciel_libre(lieu))


## Buissons, jeunes arbres et rochers au bord de la rivière, sous la falaise du plateau.
func _des_rives() -> void:
	var bord: float = _disposition.height
	for i: int in 12:
		var lieu := Vector2(-4.0 + i * (_disposition.width + 8.0) / 11.0 + _hasard.randf_range(-0.8, 0.8), bord + _hasard.randf_range(0.8, 1.05))
		if _hasard.randf() < 0.45:
			_poser(_arbres[ESSENCES - 1], lieu, VENT)
		else:
			_poser(_rochers[_hasard.randi_range(1, 2)], lieu, 0.0)
	if _relief.terrain.chute.is_finite():
		for ecart: Vector2 in [Vector2(-1.3, -0.25), Vector2(1.28, -0.2), Vector2(-1.5, 0.3)]:
			_poser(_rochers[1 if ecart.y < 0 else 2], _relief.terrain.chute + ecart, 0.0)
	# Deux bosquets encadrent le bas de l'image, loin de la dernière rangée.
	for cote: int in [0, 1]:
		for i: int in 4:
			var x: float = -4.2 + i * 1.5 if cote == 0 else _disposition.width + 4.2 - i * 1.5
			_poser(_arbres[i % 3], Vector2(x + _hasard.randf_range(-0.4, 0.4), bord + 4.0 + _hasard.randf_range(0, 0.7)), VENT)


## Des blocs tombés au pied des falaises, hors des hameaux et des entrées.
func _eboulis(motifs: Array) -> void:
	for z: int in range(-4, _disposition.height - 1):
		for x: int in range(-5, _disposition.width + 5):
			if _disposition.contains(Vector2i(x, z)) or _relief.borde_une_issue(x, z):
				continue
			var ici: float = _relief.hauteur(x, z)
			var adosse: bool = _relief.hauteur(x, z - 1) > ici + 0.1 or _relief.hauteur(x + (1 if x > 0 else -1), z) > ici + 0.1
			var lieu := Vector2(x + _hasard.randf_range(0.25, 0.75), z + _hasard.randf_range(0.55, 0.9))
			if not adosse or _hasard.randf() > 0.4 or _encombre(lieu, motifs) or _devant_la_chute(lieu):
				continue
			_poser(_rochers[_hasard.randi_range(0, 2)], lieu, 0.0)


## Hauteur de cime permise, en cases debout : du tronc à la première case de jeu derrière.
func _ciel_libre(lieu: Vector2) -> float:
	for entree: Vector2i in _disposition.spawns:
		if absf(lieu.x - entree.x - 0.5) < ENTREE_DEGAGEE and lieu.y > entree.y + 1 and lieu.y < entree.y + 4.5:
			return 0.0
	var rang: int = floori(lieu.y)
	while rang >= 0:
		for x: int in [floori(lieu.x - 0.7), floori(lieu.x), floori(lieu.x + 0.7)]:
			var case := Vector2i(x, rang)
			if _disposition.is_buildable(case) or _disposition.is_corridor(case):
				return (lieu.y - rang - 1 + MARGE_CIME) * sin(deg_to_rad(CadreHd.INCLINAISON))
		rang -= 1
	return INF


func _pousser(lieu: Vector2, ciel: float) -> void:
	var possibles: Array[Texture2D] = _arbres.filter(func(arbre: Texture2D) -> bool: return arbre.get_height() / PIXELS_PAR_CASE <= ciel)
	if possibles.is_empty():
		_poser(_rochers[2], lieu, 0.0)
		return
	_poser(possibles[_hasard.randi() % possibles.size()], lieu, VENT)


func _poser(image: Texture2D, lieu: Vector2, vent: float) -> void:
	_pieds.append(lieu)
	var pied := Vector3(lieu.x, _relief.terrain.hauteur_en(lieu - Vector2(0, 0.1)), lieu.y - 0.06)
	_relief.ranger(image, image.get_width() / PIXELS_PAR_CASE, _hasard.randf() < 0.5, pied, vent)


func _encombre(lieu: Vector2, motifs: Array) -> bool:
	for motif: Dictionary in motifs:
		if motif["kind"] != "tree" and lieu.distance_to(Vector2(motif["x"], motif["y"])) < 1.15:
			return true
	return _pieds.any(func(pied: Vector2) -> bool: return pied.distance_to(lieu) < 0.8)


func _falaise_proche(lieu: Vector2) -> bool:
	var ici: float = _relief.terrain.hauteur_en(lieu)
	return not is_equal_approx(ici, _relief.terrain.hauteur_en(lieu + Vector2(0, 0.35)))


func _devant_la_chute(lieu: Vector2) -> bool:
	var chute: Vector2 = _relief.terrain.chute
	return chute.is_finite() and absf(lieu.x - chute.x) < 1.75 and lieu.y > chute.y - 1.2 and lieu.y < 1.5
