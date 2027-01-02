class_name CouchesTerrain
extends RefCounted
## Terrain en couches empilées, chacune bornée par un contour naturel. Commun aux plateaux
## de jeu (TerrainHd) et à l’écran de choix du duché (ReliefDuche), qui disent seulement où
## chaque couche est présente.

## Échantillons par case. Une puissance de deux tombe juste en virgule flottante.
const FINESSE: int = 8
const BRUT: int = 2
## Sous la moitié : le talus déborde un peu sur la voie et couvre toujours ses cases.
const SEUIL: float = 0.34
const FRUIT: float = 0.08

## Hauteur de chaque couche, de la plus basse à la plus haute, puis celle du vide.
var etages: Array[float] = []
var lit: float = 0.0
## Un champ par étage : positif là où le terrain atteint sa hauteur.
var champs: Array[PackedFloat32Array] = []
var origine: Vector2i
var cotes: Vector2i


## Présence d’une couche en un point, de 0 à 1.
func _presence(_etage: int, _lieu: Vector2) -> float:
	return 0.0


## Force du bruit sur le contour d’une couche.
func _ampleur(_etage: int) -> float:
	return 0.34


func _hauteur_du_point(numero: int, sous: int = 99) -> float:
	for etage: int in range(mini(etages.size(), sous) - 1, -1, -1):
		if champs[etage][numero] > 0.0:
			return etages[etage]
	return lit


## Le bruit du contour, commun à tous les étages : deux talus superposés restent d'aplomb.
func _dentelle(decalage: Vector2 = Vector2.ZERO) -> PackedFloat32Array:
	var bruit: FastNoiseLite = FastNoiseLite.new()
	bruit.seed = 19
	bruit.frequency = 0.085
	bruit.fractal_octaves = 3
	bruit.offset = Vector3(decalage.x, decalage.y, 0) * FINESSE
	return _en_reels(bruit.get_image(cotes.x, cotes.y, false, false, false))


static func _en_reels(image: Image) -> PackedFloat32Array:
	image.convert(Image.FORMAT_RF)
	return image.get_data().to_float32_array()


func _champ(etage: int, cases: Vector2i, dentelle: PackedFloat32Array) -> PackedFloat32Array:
	var brut: Image = Image.create_empty(cases.x * BRUT + 1, cases.y * BRUT + 1, false, Image.FORMAT_RF)
	for y: int in brut.get_height():
		for x: int in brut.get_width():
			brut.set_pixel(x, y, Color(_presence(etage, Vector2(origine) + Vector2(x, y) / BRUT), 0, 0))
	var champ: PackedFloat32Array = _agrandir(brut)
	var ampleur: float = _ampleur(etage)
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


# --- Maillages -------------------------------------------------------------------

## Les replats d'un côté, les parois de l'autre.
func mailler() -> Array[Mesh]:
	var dessus: SurfaceTool = _surface()
	var parois: SurfaceTool = _surface()
	for etage: int in etages.size():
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
				if etage + 1 < etages.size() and champs[etage + 1][rangee + dx] > 0.0:
					couverts += 1
	var total: int = (FINESSE + 1) * (FINESSE + 1)
	if dedans == 0 or couverts == total:
		return
	if dedans == total:
		_polygone(dessus, [Vector2(coin), Vector2(coin + Vector2i(FINESSE, 0)),
			Vector2(coin + Vector2i(FINESSE, FINESSE)), Vector2(coin + Vector2i(0, FINESSE))], etages[etage])
		return
	_mailler_bord(dessus, parois, etage, coin)


## Une case que le contour traverse. Ses mailles pleines sont réunies en rectangles : seules
## celles du contour gardent leurs petits triangles.
func _mailler_bord(dessus: SurfaceTool, parois: SurfaceTool, etage: int, coin: Vector2i) -> void:
	var ouverts: Dictionary[Vector2i, int] = {}
	for dz: int in FINESSE:
		var bandes: Dictionary[Vector2i, int] = {}
		var debut: int = -1
		for dx: int in FINESSE + 1:
			var pleine: bool = false
			if dx < FINESSE:
				var maille: Vector2i = coin + Vector2i(dx, dz)
				var couverte: bool = etage + 1 < etages.size() and _coins_presents(etage + 1, maille) == 4
				pleine = _coins_presents(etage, maille) == 4 and not couverte
				if not pleine and not couverte:
					_mailler_maille(dessus, parois, etage, maille)
			if pleine and debut < 0:
				debut = dx
			elif not pleine and debut >= 0:
				bandes[Vector2i(debut, dx)] = ouverts.get(Vector2i(debut, dx), dz)
				debut = -1
		for bande: Vector2i in ouverts:
			if not bandes.has(bande):
				_rectangle(dessus, etage, coin, bande, ouverts[bande], dz)
		ouverts = bandes
	for bande: Vector2i in ouverts:
		_rectangle(dessus, etage, coin, bande, ouverts[bande], FINESSE)


func _rectangle(dessus: SurfaceTool, etage: int, coin: Vector2i, colonnes: Vector2i, haut: int, bas: int) -> void:
	_polygone(dessus, [Vector2(coin + Vector2i(colonnes.x, haut)), Vector2(coin + Vector2i(colonnes.y, haut)),
		Vector2(coin + Vector2i(colonnes.y, bas)), Vector2(coin + Vector2i(colonnes.x, bas))], etages[etage])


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
		_polygone(dessus, contour, etages[etage])
	if coupes.size() == 4 and _valeur(etage, coins[0]) <= 0.0:
		# Deux coins opposés dehors : chaque paroi relie une sortie à l'entrée suivante.
		coupes.append(coupes.pop_front())
	for i: int in range(0, coupes.size() - 1, 2):
		_paroi(parois, etage, maille, coupes[i], coupes[i + 1])


func _valeur(etage: int, point: Vector2i) -> float:
	return champs[etage][point.y * cotes.x + point.x]


func _paroi(parois: SurfaceTool, etage: int, maille: Vector2i, a: Vector2, b: Vector2) -> void:
	var haut: float = etages[etage]
	# Deux étages qui finissent ensemble ne font qu'une paroi, celle du plus haut.
	if etage + 1 < etages.size() and _coupe(etage + 1, maille):
		return
	var bas: float = lit
	for rang: int in range(etage - 1, -1, -1):
		var plus_bas: float = INF
		for coin: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			plus_bas = minf(plus_bas, _valeur(rang, maille + coin))
		if plus_bas > 0.0:
			bas = etages[rang]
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
	var dedans: int = _coins_presents(etage, maille)
	return dedans > 0 and dedans < 4


func _coins_presents(etage: int, maille: Vector2i) -> int:
	var presents: int = 0
	for coin: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		if _valeur(etage, maille + coin) > 0.0:
			presents += 1
	return presents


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
