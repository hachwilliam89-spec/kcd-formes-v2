class_name SoukHd
extends RefCounted
## Comptoirs de Solkar. Les toits en terrasse se superposent derrière le palais.

const OMBRE := Color("472036")
const TERRE := Color("aa4b34")
const SABLE := Color("e98b46")
const CHAUX := Color("ffce79")
const IVOIRE := Color("fff0ad")
const BOIS := Color("743041")
const PAON := Color("12607a")
const MER := Color("18b6b0")
const ECARLATE := Color("d92f39")
static var _images: Dictionary = {}


static func batir(genre: String) -> Texture2D:
	if _images.has(genre):
		return _images[genre]
	var image := Image.create_empty(36, 40, false, Image.FORMAT_RGBA8)
	_facade(image, 2, 19, 32, 20)
	if genre == "Dome":
		_facade(image, 8, 12, 21, 10)
		_coupole(image)
	elif genre == "Terrasse":
		_facade(image, 4, 8, 18, 12)
		image.fill_rect(Rect2i(23, 12, 8, 5), PAON)
		image.fill_rect(Rect2i(24, 13, 6, 3), MER)
		image.fill_rect(Rect2i(21, 10, 1, 10), OMBRE)
	else:
		_auvent(image, ECARLATE if genre == "Echoppe" else PAON)
	var texture := ImageTexture.create_from_image(image)
	_images[genre] = texture
	return texture


static func _facade(image: Image, x: int, y: int, largeur: int, hauteur: int) -> void:
	image.fill_rect(Rect2i(x, y, largeur, hauteur), OMBRE)
	image.fill_rect(Rect2i(x + 1, y + 1, largeur - 2, hauteur - 2), TERRE)
	image.fill_rect(Rect2i(x + 1, y + 2, largeur - 7, hauteur - 4), SABLE)
	image.fill_rect(Rect2i(x, y, largeur - 4, 2), CHAUX)
	for i: int in range(x + 1, x + largeur - 3, 5):
		image.fill_rect(Rect2i(i, y - 2, 3, 3), CHAUX)
		image.set_pixel(i + 2, y - 1, TERRE)
	for i: int in range(x + 3, x + largeur - 8, 7):
		image.fill_rect(Rect2i(i, y + 4, 4, mini(7, hauteur - 5)), OMBRE)
		if hauteur > 14:
			image.fill_rect(Rect2i(i, y + 14, 4, 5), BOIS)
			image.fill_rect(Rect2i(i + 1, y + 13, 2, 4), OMBRE)
			image.fill_rect(Rect2i(i - 1, y + 11, 6, 1), PAON)
			image.fill_rect(Rect2i(i - 1, y + 12, 6, 1), CHAUX)
		image.fill_rect(Rect2i(i + 1, y + 3, 2, 4), OMBRE)
		image.fill_rect(Rect2i(i + 1, y + 5, 2, 2), IVOIRE)


static func _coupole(image: Image) -> void:
	image.fill_rect(Rect2i(17, 0, 2, 6), CHAUX)
	for y: int in range(3, 12):
		var rayon := roundi(sqrt(81 - (12 - y) * (12 - y)))
		for x: int in range(-rayon, rayon + 1):
			var teinte: Color = MER if x < 2 else PAON
			if x == -rayon + 2:
				teinte = IVOIRE
			if absi(x) == rayon:
				teinte = OMBRE
			image.set_pixel(x + 18, y, teinte)


static func _auvent(image: Image, tissu: Color) -> void:
	for x: int in 34:
		var couleur: Color = tissu if x % 8 < 4 else IVOIRE
		image.fill_rect(Rect2i(x + 1, 21, 1, 7), couleur)
		image.fill_rect(Rect2i(x + 1, 28, 1, 1 + int(x % 4 in [1, 2])), couleur.darkened(0.35))
	image.fill_rect(Rect2i(3, 35, 29, 4), OMBRE)
	for i: int in 7:
		var fruits: Color = [CHAUX, ECARLATE, MER][i % 3]
		image.fill_rect(Rect2i(4 + i * 4, 33 + i % 2, 3, 3), fruits)
		image.set_pixel(4 + i * 4, 33 + i % 2, IVOIRE)
