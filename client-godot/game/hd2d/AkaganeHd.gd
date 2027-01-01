class_name AkaganeHd
extends RefCounted
## Village des familles accueillies par Hotaru, sur le replat derrière le palais.
## Les étages réemploient les mêmes tuiles, menuiseries et fenêtres en papier.

const ENCRE := Color("28172f")
const TUILE := Color("3c3154")
const ARDOISE := Color("685675")
const VERMILLON := Color("cb3932")
const BOIS := Color("702538")
const OR := Color("f6ae45")
const PAPIER := Color("ffe7a0")
const TORII: Array[String] = [
	"a...................a",
	"aaaa.............aaaa",
	".aaaaaaaaaaaaaaaaaaa.",
	"..bbbbbbbbbbbbbbbbb..",
	"....bc...dbd...bc....",
	"....bc...ded...bc....",
	"..bbbbbbbdbdbbbbbbb..",
	"..ccccccccccccccccc..",
	"....bc.........bc....",
	"....bc.........bc....",
	"....bc.........bc....",
	"....bc.........bc....",
	"....bc.........bc....",
	"....bc.........bc....",
	"....aa.........aa....",
	"...daaa.......daaa...",
]
static var _images: Dictionary = {}


static func batir(genre: String) -> Texture2D:
	if _images.has(genre):
		return _images[genre]
	var image: Texture2D
	if genre == "Torii":
		image = MotifsVie.peindre(TORII, {"a": ENCRE, "b": VERMILLON, "c": BOIS, "d": OR, "e": TUILE})
	else:
		var pagode: bool = genre == "Pagode"
		var dessin := Image.create_empty(43, 62 if pagode else 26, false, Image.FORMAT_RGBA8)
		var sol: int = dessin.get_height() - 1
		dessin.fill_rect(Rect2i(3, sol - 1, 37, 2), ENCRE)
		dessin.fill_rect(Rect2i(5, sol - 2, 33, 2), ARDOISE)
		for niveau: int in (3 if pagode else 1):
			_etage(dessin, sol - 2 - niveau * 15, 20 - niveau * 3, pagode)
		if genre == "MaisonBasse":
			dessin.fill_rect(Rect2i(12, 14, 19, 4), BOIS)
			for x: int in [13, 18, 23, 28]:
				dessin.fill_rect(Rect2i(x, 14, 3, 5), VERMILLON)
		if pagode:
			dessin.fill_rect(Rect2i(20, 1, 3, 12), ENCRE)
			for y: int in [0, 3, 5, 7, 9]:
				dessin.fill_rect(Rect2i(19, y, 5, 1), OR)
			dessin.fill_rect(Rect2i(21, 0, 1, 11), PAPIER)
		image = ImageTexture.create_from_image(dessin)
	_images[genre] = image
	return image


static func _etage(image: Image, pied: int, rayon: int, pagode: bool) -> void:
	var mur: int = rayon - 5
	image.fill_rect(Rect2i(21 - mur, pied - 11, mur * 2 + 1, 11), ENCRE)
	for x: int in range(-mur + 1, mur):
		var face: int = 21 + x
		if absi(x) % 6 == 2:
			image.fill_rect(Rect2i(face, pied - 9, 1, 9), VERMILLON)
		elif absi(x) > 2:
			image.fill_rect(Rect2i(face, pied - 7, 1, 5), OR if x % 2 == 0 else PAPIER)
			image.set_pixel(face, pied - 5, BOIS)
	image.fill_rect(Rect2i(20 - mur, pied - 1, mur * 2 + 3, 1), VERMILLON)
	# Courbure des avant-toits, rangs d’ardoise et liseré de cuivre.
	for x: int in range(-rayon, rayon + 1):
		var distance: float = absf(float(x) / rayon)
		var bas: int = pied - 9 - roundi(pow(distance, 5) * 3)
		var haut: int = mini(bas - 3, pied - 17 + roundi(pow(distance, 0.6) * 7))
		if not pagode:
			haut = mini(bas - 3, pied - 18 + maxi(0, absi(x) - 12))
		var face: int = 21 + x
		image.fill_rect(Rect2i(face, haut, 1, bas - haut + 1), ENCRE)
		image.fill_rect(Rect2i(face, haut + 1, 1, bas - haut - 2), ARDOISE if x % 3 == 0 else TUILE)
		image.set_pixel(face, bas - 1, OR if x < 0 or x % 2 == 0 else VERMILLON)
		if absi(x) == rayon - 2:
			image.fill_rect(Rect2i(face - 1, bas + 1, 3, 4), VERMILLON)
			image.fill_rect(Rect2i(face, bas + 2, 1, 2), PAPIER)
