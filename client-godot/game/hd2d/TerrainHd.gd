class_name TerrainHd
extends RefCounted
## Forme du terrain : des couches empilées, du lit de la rivière aux crêtes, chacune
## bornée par un contour naturel. Les cases viennent du serveur et gardent leur hauteur
## exacte ; seul le tracé des talus s'assouplit, toujours du côté de la voie.

## Échantillons par case. Une puissance de deux tombe juste en virgule flottante.
const FINESSE: int = 8
const BRUT: int = 2
## Paysage autour du plateau, en cases : gauche, fond, droite, devant.
const MARGES: Vector4i = Vector4i(8, 12, 8, 7)
const LIT: float = -2.2
const RIVIERE: float = -1.72
const ETAGES: Array[float] = [-1.5, 0.0, CadreHd.HAUTEUR_TERRASSE, 1.7, 2.95, 4.3]
enum { RIVE, VOIE, TERRASSE, CRETE }
## Sous la moitié : le talus déborde un peu sur la voie et couvre toujours ses cases.
const SEUIL: float = 0.34
const FRUIT: float = 0.08
const HALTE: float = 4.3
const PROFONDEUR_ALCOVE: int = 4
const LARGEUR_BASSIN: float = 1.15

## Un champ par étage : positif là où le terrain atteint sa hauteur.
var champs: Array[PackedFloat32Array] = []
var origine: Vector2i
var cotes: Vector2i
## Pied de la chute d'eau, hors de la grille, ou infini sans chute.
var chute: Vector2 = Vector2.INF

var _disposition: MapLayoutDto
var _haltes: Dictionary
var _relief: FastNoiseLite = FastNoiseLite.new()


func _init(disposition: MapLayoutDto, haltes: Dictionary, lieu_de_chute: Vector2 = Vector2.INF) -> void:
	_disposition = disposition
	_haltes = haltes
	chute = lieu_de_chute
	origine = -Vector2i(MARGES.x, MARGES.y)
	var cases: Vector2i = disposition.size() + Vector2i(MARGES.x + MARGES.z, MARGES.y + MARGES.w)
	cotes = cases * FINESSE + Vector2i.ONE
	_relief.seed = 7
	_relief.frequency = 0.13
	_relief.fractal_octaves = 2
	var dentelle: PackedFloat32Array = _dentelle()
	for etage: int in ETAGES.size():
		champs.append(_champ(etage, cases, dentelle))


## Hauteur du sol en ce point du monde.
func hauteur_en(lieu: Vector2) -> float:
	var case := Vector2i(lieu.floor())
	if _disposition.contains(case):
		return CadreHd.hauteur_de(case, _disposition)
	var point: Vector2i = Vector2i(((lieu - Vector2(origine)) * FINESSE).round()).clamp(Vector2i.ZERO, cotes - Vector2i.ONE)
	return _hauteur_du_point(point.y * cotes.x + point.x)


func _hauteur_du_point(numero: int, sous: int = 99) -> float:
	for etage: int in range(mini(ETAGES.size(), sous) - 1, -1, -1):
		if champs[etage][numero] > 0.0:
			return ETAGES[etage]
	return LIT


func alcove(x: int, z: int) -> bool:
	var bord: int = 0 if x < 0 else _disposition.width - 1
	if absi(x - bord) >= PROFONDEUR_ALCOVE:
		return false
	for entree: Vector2i in _disposition.spawns:
		if entree.x == bord and absi(entree.y - z) <= 1:
			return true
	return _disposition.castle.x == bord and absi(_disposition.castle.y - z) <= 2 and _disposition.is_corridor(Vector2i(bord, z))


## Le bruit du contour, commun à tous les étages : deux talus superposés restent d'aplomb.
func _dentelle() -> PackedFloat32Array:
	var bruit: FastNoiseLite = FastNoiseLite.new()
	bruit.seed = 19
	bruit.frequency = 0.085
	bruit.fractal_octaves = 3
	return _en_reels(bruit.get_image(cotes.x, cotes.y, false, false, false))


func _champ(etage: int, cases: Vector2i, dentelle: PackedFloat32Array) -> PackedFloat32Array:
	var brut: Image = Image.create_empty(cases.x * BRUT + 1, cases.y * BRUT + 1, false, Image.FORMAT_RF)
	for y: int in brut.get_height():
		for x: int in brut.get_width():
			brut.set_pixel(x, y, Color(_presence(etage, Vector2(origine) + Vector2(x, y) / BRUT), 0, 0))
	var champ: PackedFloat32Array = _agrandir(brut)
	var ampleur: float = 0.34 if etage in [VOIE, TERRASSE] else 0.9
	for i: int in champ.size():
		# Le bruit ne joue que près du contour : jamais d'îlot en pleine voie.
		var bord: float = minf(1.0, 5.0 * champ[i] * (1.0 - champ[i]))
		champ[i] += (dentelle[i] - 0.5) * ampleur * bord - SEUIL
	return champ


## Interpolation douce entre les mesures : les angles des cases s'arrondissent.
func _agrandir(brut: Image) -> PackedFloat32Array:
	var largeur: int = brut.get_width()
	var source: PackedFloat32Array = brut.get_data().to_float32_array()
	var pas: int = FINESSE / BRUT
	var champ: PackedFloat32Array = []
	champ.resize(cotes.x * cotes.y)
	var poids: PackedFloat32Array = []
	for i: int in pas:
		poids.append(smoothstep(0.0, 1.0, float(i) / pas))
	for y: int in cotes.y:
		var haut: int = y / pas * largeur
		var bas: int = mini(y / pas + 1, brut.get_height() - 1) * largeur
		var v: float = poids[y % pas]
		for x: int in cotes.x:
			var gauche: int = x / pas
			var droite: int = mini(gauche + 1, largeur - 1)
			var u: float = poids[x % pas]
			champ[y * cotes.x + x] = lerpf(lerpf(source[haut + gauche], source[haut + droite], u),
				lerpf(source[bas + gauche], source[bas + droite], u), v)
	return champ


## De 0 (dehors) à 1 (dedans), à mi-chemin sur la limite des cases.
func _presence(etage: int, lieu: Vector2) -> float:
	match etage:
		RIVE:
			var milieu: float = _disposition.height + 2.3 + 0.3 * sin(lieu.x * 0.42)
			return clampf(absf(lieu.y - milieu) - 1.05 + 0.5, 0, 1)
		VOIE:
			return minf(_devant(lieu), _part(lieu, func(case: Vector2i) -> bool: return not _disposition.is_water(case)))
		TERRASSE:
			var sec: float = _part(lieu, func(case: Vector2i) -> bool:
				return not _disposition.is_water(case) and not _disposition.is_corridor(case) and not _en_alcove(case))
			if lieu.y >= _disposition.height:
				# Sur la falaise du devant, la terrasse et la voie finissent au même contour.
				sec = 1.0
			return minf(minf(_devant(lieu), sec), clampf((lieu - chute).length() - LARGEUR_BASSIN + 0.5, 0, 1))
	return clampf(_altitude(lieu) - [0.0, 2.0, 3.9][etage - CRETE] + 0.5, 0, 1)


func _en_alcove(case: Vector2i) -> bool:
	return not _disposition.contains(case) and alcove(case.x, case.y)


func _devant(lieu: Vector2) -> float:
	return clampf(_disposition.height + 0.32 - lieu.y + SEUIL, 0, 1)


## Part des quatre cases voisines qui répondent au critère.
func _part(lieu: Vector2, critere: Callable) -> float:
	var somme: float = 0.0
	for ecart: Vector2 in [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]:
		if critere.call(Vector2i((lieu + ecart).floor())):
			somme += 0.25
	return somme


## Élan des hauteurs hors du plateau : négatif sur les replats, croissant vers le fond.
func _altitude(lieu: Vector2) -> float:
	var largeur: int = _disposition.width
	var flanc: float = maxf(-lieu.x, lieu.x - largeur)
	var fond: float = -lieu.y - 2.35
	var bosse: float = _relief.get_noise_2d(lieu.x, lieu.y)
	var elan: float = fond + bosse * 1.5
	if lieu.y > -1.5 and flanc < 0.4:
		return -1.0
	var retrait: float = HALTE
	if not _haltes.has(Vector2i(-1 if lieu.x < 0 else 1, floori(lieu.y))):
		retrait = 2.5
	elan = maxf(elan, minf(flanc - retrait, 2.5) + bosse * 1.2)
	# Les flancs s'abaissent vers la rivière.
	elan -= 4.0 * smoothstep(_disposition.height - 4.5, _disposition.height - 1.0, lieu.y)
	for decalage: int in [-1, 0, 1, 2]:
		if flanc > 0 and alcove(floori(lieu.x), floori(lieu.y) - decalage):
			return minf(elan, -0.6)
	if chute.is_finite() and absf(lieu.x - chute.x) < 1.6:
		# La paroi de la chute est droite et haute, sans rocher devant son bassin.
		elan = lerpf(elan, clampf((chute.y - 0.72 - lieu.y) * 24.0, -1.0, 2.9), smoothstep(1.6, 1.0, absf(lieu.x - chute.x)))
	return elan


static func _en_reels(image: Image) -> PackedFloat32Array:
	image.convert(Image.FORMAT_RF)
	return image.get_data().to_float32_array()


# --- Maillages -------------------------------------------------------------------

## Les replats d'un côté, les parois de l'autre.
func mailler() -> Array[Mesh]:
	var dessus: SurfaceTool = _surface()
	var parois: SurfaceTool = _surface()
	for etage: int in ETAGES.size():
		for bloc_z: int in cotes.y / FINESSE:
			for bloc_x: int in cotes.x / FINESSE:
				_mailler_case(dessus, parois, etage, Vector2i(bloc_x, bloc_z) * FINESSE)
	return [dessus.commit(), parois.commit()]


func _mailler_case(dessus: SurfaceTool, parois: SurfaceTool, etage: int, coin: Vector2i) -> void:
	var champ: PackedFloat32Array = champs[etage]
	var dedans: int = 0
	var couverts: int = 0
	for dz: int in FINESSE + 1:
		var rangee: int = (coin.y + dz) * cotes.x + coin.x
		for dx: int in FINESSE + 1:
			if champ[rangee + dx] > 0.0:
				dedans += 1
				if etage + 1 < ETAGES.size() and champs[etage + 1][rangee + dx] > 0.0:
					couverts += 1
	var total: int = (FINESSE + 1) * (FINESSE + 1)
	if dedans == 0 or couverts == total:
		return
	if dedans == total:
		_polygone(dessus, [Vector2(coin), Vector2(coin + Vector2i(FINESSE, 0)),
			Vector2(coin + Vector2i(FINESSE, FINESSE)), Vector2(coin + Vector2i(0, FINESSE))], ETAGES[etage])
		return
	for dz: int in FINESSE:
		for dx: int in FINESSE:
			_mailler_maille(dessus, parois, etage, coin + Vector2i(dx, dz))


## Une maille coupée par le contour : le replat s'arrête dessus, la paroi en descend.
func _mailler_maille(dessus: SurfaceTool, parois: SurfaceTool, etage: int, maille: Vector2i) -> void:
	var coins: Array[Vector2i] = [maille, maille + Vector2i(1, 0), maille + Vector2i(1, 1), maille + Vector2i(0, 1)]
	var contour: Array[Vector2] = []
	var coupes: Array[Vector2] = []
	for i: int in 4:
		var ici: Vector2i = coins[i]
		var suite: Vector2i = coins[(i + 1) % 4]
		var a: float = _valeur(etage, ici)
		var b: float = _valeur(etage, suite)
		if a > 0.0:
			contour.append(Vector2(ici))
		if (a > 0.0) != (b > 0.0):
			var coupe: Vector2 = Vector2(ici).lerp(Vector2(suite), a / (a - b))
			contour.append(coupe)
			coupes.append(coupe)
	if contour.size() >= 3:
		_polygone(dessus, contour, ETAGES[etage])
	if coupes.size() == 4 and _valeur(etage, coins[0]) <= 0.0:
		# Deux coins opposés dehors : chaque paroi relie une sortie à l'entrée suivante.
		coupes.append(coupes.pop_front())
	for i: int in range(0, coupes.size() - 1, 2):
		_paroi(parois, etage, maille, coupes[i], coupes[i + 1])


func _valeur(etage: int, point: Vector2i) -> float:
	return champs[etage][point.y * cotes.x + point.x]


func _paroi(parois: SurfaceTool, etage: int, maille: Vector2i, a: Vector2, b: Vector2) -> void:
	var haut: float = ETAGES[etage]
	# Deux étages qui finissent ensemble ne font qu'une paroi, celle du plus haut.
	if etage + 1 < ETAGES.size() and _coupe(etage + 1, maille):
		return
	var bas: float = LIT
	for rang: int in range(etage - 1, -1, -1):
		var plus_bas: float = INF
		for coin: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			plus_bas = minf(plus_bas, _valeur(rang, maille + coin))
		if plus_bas > 0.0:
			bas = ETAGES[rang]
			break
	var coins: Array[Vector3] = []
	var normales: Array[Vector3] = []
	for point: Vector2 in [a, b]:
		var dehors: Vector2 = _dehors(etage, point)
		var lieu: Vector2 = Vector2(origine) + point / FINESSE
		var pied: Vector2 = lieu + dehors * FRUIT * (haut - bas)
		normales.append(Vector3(dehors.x, 0.12, dehors.y).normalized())
		coins.append(Vector3(lieu.x, haut, lieu.y))
		coins.append(Vector3(pied.x, bas, pied.y))
	var ordre: Array[int] = [0, 2, 3, 0, 3, 1]
	if (coins[2] - coins[0]).cross(coins[3] - coins[0]).dot(normales[0]) > 0:
		ordre = [0, 3, 2, 0, 1, 3]
	for i: int in ordre:
		parois.set_normal(normales[i / 2])
		# Distance au sommet, puis hauteur de la paroi, sur huit cases.
		parois.set_color(Color((haut - bas) / 8.0, 1, 1, 1.0 if i % 2 == 0 else 1.0 - (haut - bas) / 8.0))
		parois.add_vertex(coins[i])


## Vrai si le contour de cet étage traverse la maille.
func _coupe(etage: int, maille: Vector2i) -> bool:
	var dedans: int = 0
	for coin: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		if _valeur(etage, maille + coin) > 0.0:
			dedans += 1
	return dedans > 0 and dedans < 4


func _dehors(etage: int, point: Vector2) -> Vector2:
	var centre: Vector2i = Vector2i(point.round())
	var bornes: Vector2i = cotes - Vector2i.ONE
	var pente := Vector2.ZERO
	for rayon: int in [1, 3]:
		pente.x += _valeur(etage, (centre - Vector2i(rayon, 0)).clamp(Vector2i.ZERO, bornes)) - _valeur(etage, (centre + Vector2i(rayon, 0)).clamp(Vector2i.ZERO, bornes))
		pente.y += _valeur(etage, (centre - Vector2i(0, rayon)).clamp(Vector2i.ZERO, bornes)) - _valeur(etage, (centre + Vector2i(0, rayon)).clamp(Vector2i.ZERO, bornes))
	return pente.normalized() if pente.length_squared() > 0.0 else Vector2.DOWN


func _polygone(surface: SurfaceTool, contour: Array[Vector2], haut: float) -> void:
	for i: int in range(1, contour.size() - 1):
		for point: Vector2 in [contour[0], contour[i], contour[i + 1]]:
			var lieu: Vector2 = Vector2(origine) + point / FINESSE
			surface.set_normal(Vector3.UP)
			surface.set_color(Color.WHITE)
			surface.add_vertex(Vector3(lieu.x, haut, lieu.y))


func _surface() -> SurfaceTool:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


## Masque du lac, d'après le contour réel des berges : un demi sur la rive.
func masque_du_lac() -> ImageTexture:
	var taille: Vector2i = _disposition.size() * FINESSE
	var masque: Image = Image.create_empty(taille.x, taille.y, false, Image.FORMAT_R8)
	var depart: Vector2i = -origine * FINESSE
	for case: Vector2i in _disposition.water_cells:
		for dz: int in range(-FINESSE, 2 * FINESSE):
			for dx: int in range(-FINESSE, 2 * FINESSE):
				var point: Vector2i = case * FINESSE + Vector2i(dx, dz)
				if Rect2i(Vector2i.ZERO, taille).has_point(point):
					var sec: float = maxf(_valeur(TERRASSE, depart + point), _valeur(VOIE, depart + point))
					masque.set_pixelv(point, Color(clampf(0.5 - sec, 0, 1), 0, 0))
	return ImageTexture.create_from_image(masque)


## Contour d'une étendue d'eau bordée par cet étage : un demi sur la rive, un au large.
func rives(etage: int) -> ImageTexture:
	var octets: PackedByteArray = []
	octets.resize(cotes.x * cotes.y)
	for i: int in octets.size():
		octets[i] = clampi(int((0.5 - champs[etage][i]) * 255), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(cotes.x, cotes.y, false, Image.FORMAT_R8, octets))
