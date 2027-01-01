class_name DomainesHd
extends RefCounted
## Valfleur, terres céréalières d’Éléonore. La façade, les épis et les porteurs
## partagent le même point d’ancrage, au sol de leur terrasse.

const PORTEUR: Array[String] = [
	"...aaa....",
	"..abbba...",
	".abbbcca..",
	"aeeeeeaaa.",
	"..acdda...",
	"..addda...",
	"..affaa...",
	".afggfaee.",
	".adgfdabbc",
	"..afffabba",
	"..aeeaaaa.",
	"..accca...",
	"..aaaaa...",
	"..aa.aa...",
]
const PALETTE: Dictionary = {
	"a": Color("41263b"), "b": Color("ed982b"), "c": Color("975028"), "d": Color("ffd998"),
	"e": Color("ffec8c"), "f": Color("18604c"), "g": Color("6ac462"),
}
static var _images: Dictionary = {}


static func batir(genre: String) -> Texture2D:
	if genre == "Porteur":
		return MotifsVie.peindre(PORTEUR, PALETTE)
	if not _images.has(genre):
		var image := Image.create_empty(48, 40, false, Image.FORMAT_RGBA8)
		if genre == "Ble":
			_champ(image)
		else:
			_aile(image, 3, 42, 24)
			_aile(image, 5, 14, 15)
			_aile(image, 30, 13, 18)
			# Rosiers le long de la façade.
			for x: int in range(2, 46):
				if x < 20 or x > 28:
					image.fill_rect(Rect2i(x, 36 - x % 3, 1, 3), Color("347440"))
					if x % 3 == 0:
						image.set_pixel(x, 35, Color("ffa2af"))
		_images[genre] = ImageTexture.create_from_image(image)
	return _images[genre]


static func _aile(image: Image, x: int, largeur: int, haut: int) -> void:
	image.fill_rect(Rect2i(x, haut, largeur, 39 - haut), Color("39263d"))
	image.fill_rect(Rect2i(x + 1, haut + 1, largeur - 2, 36 - haut), Color("bd7152"))
	image.fill_rect(Rect2i(x + 1, haut + 2, largeur - 5, 35 - haut), Color("edc793"))
	for y: int in range(haut + 4, 33, 8):
		for i: int in range(x + 3, x + largeur - 5, 6):
			image.fill_rect(Rect2i(i, y, 4, 6), Color("6f3a43"))
			image.fill_rect(Rect2i(i + 1, y + 1, 2, 3), Color("ffbc47"))
		image.fill_rect(Rect2i(x, y + 5, largeur, 1), Color("723a42"))
		for i: int in range(x + 2, x + largeur - 4, 6):
			image.fill_rect(Rect2i(i, y - 2, 1, 7), Color("985444"))
	var milieu: int = x + largeur / 2
	var tour: bool = largeur < 20
	for i: int in range(x - 2, x + largeur + 2):
		var pente: int = absi(i - milieu)
		var sommet: int = haut - 13 + pente * 3 / 2 if tour else haut - 9 + maxi(0, pente - 14)
		sommet = mini(haut - 1, sommet)
		image.fill_rect(Rect2i(i, sommet, 1, haut + 2 - sommet), Color("35253e"))
		for y: int in range(sommet + 1, haut):
			var couleur := Color("21816c") if i < milieu else Color("185359")
			image.set_pixel(i, y, couleur.lightened(0.15) if (i + y * 2) % 5 == 0 else couleur)
		image.set_pixel(i, haut, Color("f6b449"))
	if tour:
		image.fill_rect(Rect2i(milieu, haut - 15, 1, 4), Color("ffd560"))
		image.fill_rect(Rect2i(milieu + 1, haut - 15, 5, 2), Color("c63454"))
	else:
		image.fill_rect(Rect2i(milieu - 3, 30, 7, 9), Color("542c43"))
		image.fill_rect(Rect2i(milieu - 2, 31, 5, 8), Color("955134"))


static func _champ(image: Image) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 187
	for rang: int in 3:
		for x: int in range(2, 46, 2):
			var y: int = 18 + rang * 6 + hasard.randi_range(-2, 2)
			image.fill_rect(Rect2i(x, y, 2, 9), Color("96612a"))
			image.fill_rect(Rect2i(x, y, 1, 7), Color("bf782b"))
			image.fill_rect(Rect2i(x - 1, y, 2, 4), Color("e3ac36"))
			image.set_pixel(x, y - 1, Color("ffe189"))
