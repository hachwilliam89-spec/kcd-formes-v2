class_name OrnementsHd
extends RefCounted
## Petites silhouettes de bord de plateau. Les coordonnées sont des repères de
## composition sur les cartes d’origine, toujours filtrés par la grille reçue.

const LANTERNE: Array[String] = [
	".......a.......",
	"......aba......",
	"......aca......",
	".....abbca.....",
	"...aabbbccaa...",
	".aabbbbbcccca..",
	"abddddddbbbccca",
	".aaaaaaaaaaaaa.",
	"....aeeeeea....",
	"....aefgfea....",
	"....aegggfa....",
	"....aefgfea....",
	"...adddbbbca...",
	"...aaaaaaaac...",
	"......dba......",
	".....adbca.....",
	".....adcca.....",
	"....addbcca....",
	"..aabdbbbccaa..",
	".abbbcccccccca.",
]
const ROSES: Array[String] = [
	".......d.......",
	"......ded......",
	".......b.......",
	".....ddbdd.....",
	"....dfedffd....",
	".....ddbgd.....",
	"...ab..b....d..",
	"....cadfd..ded.",
	"..dd.bfed...b..",
	".dfed.bdb..bc..",
	"..dg..b...ded..",
	"...b.cbc..ffd..",
	".cab..a.dd.b.c.",
	"..bc..adfeb.bc.",
	"ca.abcb.dg.ab..",
	".bc.a.a.bcab.ca",
	"...abaaab.abb..",
	"....aaaaaaa....",
]
const ETENDARD: Array[String] = [
	"...e.............",
	"..efe............",
	"...d.............",
	".deeeeeeedddeeea.",
	"...b.ccccccccca..",
	"...b.cdcccccba...",
	"...b.ccecccba....",
	"...b.cceecgba....",
	"...b.cefeccgba...",
	"...b.cceecccgba..",
	"...b.cceccccccba.",
	"...b.cecccbbbaaa.",
	"...b.cbbba.......",
	"...b.ba..........",
	"...b.............",
	"...d.............",
	"...b.............",
	"...b.............",
	"..ada............",
	"..aba............",
	".adecea..........",
	"abbbbaaa.........",
]
const GIVRE: Array[String] = [
	"........e........",
	".......efe.......",
	".......efda......",
	"......eeedba.....",
	"......eedcba.....",
	"..e...eddcba..d..",
	".efd..eddcba.de..",
	".eedb.edccbaeedb.",
	"..edcbedccbeedba.",
	"..edcbddccedcba..",
	"...dcbdccbedcba..",
	".e.bcbcccbccba.e.",
	".debcbcedbcbacdb.",
	"..dcbbdfdcbacba..",
	"...cbbddccbbaa...",
	".feeeeeedddddcba.",
	"eeedddddccccbbbaa",
]
const DECORS: Dictionary = {
	"autumn": {
		"dessin": LANTERNE, "largeur": 0.84, "lueur": 0.85,
		"palette": ["382338", "8e6770", "59394b", "c89274", "ff752e", "ffca57", "fffac1"],
		"lieux": [Vector2(-0.48, 6.32), Vector2(-0.55, 11.6), Vector2(4.5, 0.65),
			Vector2(20.45, 4.7), Vector2(20.55, 9.8), Vector2(0.45, 9.55)]},
	"spring": {
		"dessin": ROSES, "largeur": 0.83, "vent": 0.1,
		"palette": ["24453a", "558942", "95c94a", "ca3578", "ffd467", "ffb6df", "9c2968"],
		"lieux": [Vector2(1.47, 2.6), Vector2(1.55, 10.55), Vector2(0.4, 14.6),
			Vector2(7.5, 0.65), Vector2(11.45, 0.65), Vector2(19.55, 14.65), Vector2(20.55, 6.7)]},
	"desert": {
		"dessin": ETENDARD, "largeur": 1.15, "vent": 0.08,
		"palette": ["502138", "82383a", "be2838", "cc7332", "ffbd3c", "ffed92", "ed4c32"],
		"lieux": [Vector2(-0.42, 7.6), Vector2(-0.45, 12.6), Vector2(3.55, 0.65),
			Vector2(10.55, 0.65), Vector2(20.45, 3.7), Vector2(20.4, 10.7)]},
	"fourche": {
		"dessin": GIVRE, "largeur": 1.04, "lueur": 0.48,
		"palette": ["253b7c", "3454af", "4285da", "5fc9fc", "b6fcff", "ffffff"],
		"lieux": [Vector2(1.45, 4.8), Vector2(0.5, 12.7), Vector2(6.5, 0.72),
			Vector2(14.5, 0.75), Vector2(17.5, 5.75), Vector2(17.5, 12.7), Vector2(9.4, 12.6)]},
}


static func disposer(relief: ReliefHd, disposition: MapLayoutDto, motifs: Array) -> void:
	var decor: Dictionary = DECORS[disposition.id]
	var palette: Dictionary = {}
	for i: int in decor.palette.size():
		palette[String.chr(97 + i)] = Color(decor.palette[i])
	var image: Texture2D = MotifsVie.peindre(decor.dessin, palette)
	var groupe := Node3D.new()
	groupe.name = "Ornements"
	relief.add_child(groupe)
	for lieu: Vector2 in decor.lieux:
		var case := Vector2i(lieu.floor())
		if disposition.is_buildable(case) or disposition.is_corridor(case) or disposition.is_water(case) or disposition.is_bank(case):
			continue
		if motifs.any(func(m: Dictionary) -> bool: return lieu.distance_to(Vector2(m.x, m.y)) < 0.72):
			continue
		var planche := PlancheHd.creer(image, image.get_size(), decor.largeur)
		planche.material_override = PlancheHd.matiere(image, decor.get("lueur", 0.0), decor.get("vent", 0.0))
		planche.position = Vector3(lieu.x, relief.hauteur(case.x, case.y), lieu.y)
		groupe.add_child(planche)


## Chaque ligne est un lieu du récit. Abscisse négative à gauche, positive à
## droite, en cases depuis le bord extérieur. Les deux portes restent libres.
const HALTES: Dictionary = {
	"autumn": [
		["Maison", 0.60, 11.63], ["MaisonBasse", 1.39, 11.49], ["MaisonBasse", 2.67, 11.77],
		["Maison", 0.69, 12.77], ["Pagode", 1.97, 12.67], ["Maison", 2.42, 14.13],
		["MaisonBasse", 2.61, 13.26], ["MaisonBasse", 1.61, 15.62], ["MaisonBasse", 2.60, 15.65],
		["stall", 0.58, 13.76], ["garland", 1.52, 13.22], ["supplies", 2.02, 14.76],
		["Torii", 0.72, 14.63], ["Porteur", 1.31, 13.87], ["beacon", 1.55, 14.63],
		["garland", 1.05, 7.18],
		["Maison", 0.61, 8.15], ["stall", 2.38, 7.99], ["hen", 1.28, 8.4],
		["fire", 1.89, 8.87], ["camp", 2.56, 9.84], ["cart", 0.69, 10.1],
		["supplies", 1.51, 10.65], ["beacon", 0.36, 11.96],
		["camp", -1.32, 8.26], ["cart", -2.35, 8.6], ["logs", -1.28, 9.15]],
	"spring": [
		["Manoir", -1.65, 2.45], ["shed", -3.08, 2.78], ["fence", -0.75, 2.84],
		["Ble", -2.96, 4.12], ["Ble", -2.96, 4.85], ["Ble", -2.96, 5.57],
		["Porteur", -1.54, 3.68], ["stall", -0.63, 4.44], ["Porteur", -0.66, 5.56],
		["cart", -1.49, 5.18], ["blossom", -2.83, 1.63],
		["Manoir", 1.71, 12.52], ["blossom", 3.10, 12.28], ["Porteur", 1.49, 13.42],
		["Ble", 3.02, 13.65], ["Ble", 3.02, 14.41], ["Ble", 3.02, 15.18],
		["stall", 0.63, 13.46], ["Porteur", 0.52, 14.58], ["hay", 1.6, 14.59],
		["fence", 1.61, 15.40], ["sheep", 0.55, 15.36],
		["mill", 1.34, 3.65], ["hay", 2.47, 3.63], ["cart", 0.57, 4.65],
		["fence", 1.85, 5.38], ["sheep", 1.58, 4.55], ["sheep", 2.35, 4.96],
		["lodge", -1.3, 11.75], ["shed", -2.53, 12.35], ["supplies", -0.55, 12.8],
		["stall", -1.54, 13.63], ["hen", -0.55, 13.86], ["fence", -2.42, 14.39]],
	"desert": [
		["Terrasse", 0.68, 11.32], ["Dome", 1.91, 11.55], ["Terrasse", 3.04, 11.42],
		["Echoppe", 0.73, 12.35], ["EchoppeBleue", 1.86, 12.59], ["Terrasse", 3.03, 12.55],
		["Dome", 3.04, 13.72], ["pots", 2.22, 13.68], ["cart", 1.48, 14.19], ["Porteur", 2.06, 14.49],
		["brazier", 2.79, 14.66], ["Echoppe", 1.84, 15.58], ["EchoppeBleue", 3.01, 15.56],
		["column", 0.65, 5.57], ["arch", 1.84, 5.64], ["column", 2.89, 5.78],
		["pots", 0.61, 6.61], ["brazier", 2.65, 6.78], ["sphinx", 2.4, 8.05],
		["cart", 0.76, 8.27], ["supplies", 1.39, 8.81],
		["obelisk", -2.42, 9.35], ["ribs", -1.48, 10.48], ["pots", -2.49, 11.45]],
	"fourche": [
		["chalet", -1.54, 2.48], ["snowShed", -2.56, 3.29], ["sled", -0.8, 3.52],
		["brazier", -1.62, 4.43], ["logs", -2.57, 5.37], ["beacon", -0.83, 6.12],
		["beacon", 0.53, 10.53], ["brazier", 1.83, 11.46], ["sled", 0.68, 11.69],
		["chalet", 2.45, 12.69], ["fir", 1.45, 13.5], ["beacon", 0.55, 13.75]],
}


static func completer(disposition: MapLayoutDto, motifs: Array) -> void:
	for lieu: Array in HALTES[disposition.id]:
		var x: float = lieu[1]
		var z: float = lieu[2]
		var bord: int = 0 if x < 0 else disposition.width - 1
		# La voie se termine au palais. Seules les entrées continuent hors carte.
		if disposition.spawns.any(func(entree: Vector2i) -> bool: return entree.x == bord and absf(entree.y + 0.5 - z) < 1.8):
			continue
		if x > 0:
			x += disposition.width
		motifs.append({"kind": lieu[0], "image": lieu[0], "frames": 16, "flip": x < 0,
			"x": x, "y": z, "halte": true})
