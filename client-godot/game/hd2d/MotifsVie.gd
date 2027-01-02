class_name MotifsVie
extends RefCounted
## Petits dessins de la 2D HD faits pour le jeu : herbes, fleurs, oiseaux, fumée.
## Une lettre est une couleur de la palette, un point laisse voir le fond.

const TOUFFE: Array[String] = [
	"...a....a...",
	".a.ab..ba.a.",
	"..ab.b.b.ab.",
	".b.bbabbab.b",
	"..bcbbcbbcb.",
	"...ccbccbc..",
]
const FLEURS: Array[String] = [
	"..d.........",
	".ded....d...",
	"..d.a..ded..",
	"..b.b.a.d.d.",
	"..bab.b.bded",
	".a.bbabb.bd.",
	"..cbbcbbcb..",
]
const CHAMPIGNONS: Array[String] = [
	"...dddd.....",
	"..ddedde....",
	"..dddddd.dd.",
	"....ff..dded",
	".a..ff...ff.",
	"..bcffcb.ffb",
]
const CACTUS: Array[String] = [
	"....d.......",
	"...abb..a...",
	".a.abb.ab...",
	".babbb.bb...",
	"..bbbbbb..d.",
	"...abb...abb",
	"...abc...abc",
]
const BAIES: Array[String] = [
	"..e....e....",
	".aba..aba.d.",
	"..bd.ab.db..",
	".d.bab.db.a.",
	"..ebbbbbe...",
	"...cebec....",
]
const BUISSON: Array[String] = [
	"...aaab.....",
	".aabbabbaa..",
	"aabbbbabbbab",
	"abbcbbbbcbbb",
	"bbcbbcbbbbcb",
	".ccbcccbccc.",
]
## Deux poses côte à côte : ailes levées, ailes baissées.
const OISEAU: Array[String] = [
	".b.......b.............",
	".bb.....bb.............",
	"..bba.abb......aaa.....",
	"...bbabb....bbbbabbbb..",
	"....aaa....bb..aaa..bb.",
	".....a..........a......",
]
const PAPILLON: Array[String] = [
	"aa.aa..a..",
	"aabaa..b..",
	".aba...b..",
]
const FEUILLE: Array[String] = [
	"..aa",
	".aaa",
	"aaa.",
	"a...",
]
const BOUFFEE: Array[String] = [
	"...aaa....",
	".aaaaaaa..",
	".aaaabaaa.",
	"aaaaabbaa.",
	"aaabaabbaa",
	".abbbabba.",
	"..bbbbbb..",
	"....bb....",
]
const ROND: Array[String] = [
	"..aaaa..",
	".aaaaaa.",
	"aaaaaaaa",
	"aaaaaaaa",
	"aaaaaaaa",
	"aaaaaaaa",
	".aaaaaa.",
	"..aaaa..",
]
const ETINCELLE: Array[String] = [
	"...a...",
	"...a...",
	"..aba..",
	"aabbbaa",
	"..aba..",
	"...a...",
	"...a...",
]

static var _images: Dictionary = {}


static func peindre(dessin: Array[String], palette: Dictionary) -> Texture2D:
	var cle: int = hash([dessin, palette])
	if not _images.has(cle):
		var image: Image = Image.create_empty(dessin[0].length(), dessin.size(), false, Image.FORMAT_RGBA8)
		for y: int in dessin.size():
			for x: int in dessin[y].length():
				if dessin[y][x] != ".":
					image.set_pixel(x, y, palette.get(dessin[y][x], Color.WHITE))
		_images[cle] = ImageTexture.create_from_image(image)
	return _images[cle]
