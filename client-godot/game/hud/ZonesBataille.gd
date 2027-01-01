class_name ZonesBataille
extends RefCounted
## Emplacements des panneaux de combat en pixels CSS, communs au solo, à la coop
## et au versus. Ordre des requêtes média de frontend-web/app/battle.css : le
## format très large est le dernier et remplace les règles du paysage compact.


static func zones(taille: Vector2, versus: bool) -> Dictionary:
	var l: float = taille.x
	var h: float = taille.y
	if l >= 540 and h <= 460 and l >= 2 * h:
		return _panoramique(l, h, versus)
	if l <= 1000 or h <= 570 or l <= h:
		if l >= 1.2 * h:
			return _paysage(l, h, versus)
		return _portrait(l, h, versus)
	return bureau(taille, versus)


## Grand écran : trois colonnes entre le bandeau et le pied.
static func bureau(taille: Vector2, versus: bool) -> Dictionary:
	var l: float = taille.x
	var h: float = taille.y
	var marge: float = roundf(clampf(0.0075 * h, 4, 10))
	var cote: float = roundf(clampf(0.152 * l, 196, 264))
	var haut: float = roundf(clampf(0.082 * h, 60, 88))
	var bord: float = marge
	if l >= 1800 and h >= 900:
		cote = roundf(clampf(0.22 * h, 270, 440))
		haut = roundf(clampf(0.08 * h, 86, 148))
		bord = maxf(marge, roundf((l - 1.1 * h) / 2 - cote))
	var bas: float = 42 if versus else haut
	var envois: float = 78 + marge if versus else 0
	var milieu: float = h - haut - bas - envois - 4 * marge
	var y: float = haut + 2 * marge
	var resultat: Dictionary = {
		"entete": Rect2(bord, marge, l - 2 * bord, haut),
		"gauche": Rect2(bord, y, cote, milieu),
		"plateau": Rect2(cote + bord + marge, y, l - 2 * (cote + bord + marge), milieu),
		"defenses": Rect2(l - cote - bord, y, cote, milieu),
		"pied": Rect2(bord, h - marge - bas - envois, l - 2 * bord, bas),
	}
	if versus:
		resultat.envois = Rect2(bord, h - envois, l - 2 * bord, 78)
	return resultat


static func _portrait(l: float, h: float, versus: bool) -> Dictionary:
	var envois: float = 68 if versus else 0
	var bas: float = h - 194 - envois
	var resultat: Dictionary = {
		"entete": Rect2(4, 4, l - 8, 56),
		"plateau": Rect2(4, 64, l - 8, bas - 68),
		"pied": Rect2(4, bas, l - 8, 42),
		"defenses": Rect2(4, bas + 46, l - 8, 100),
		"plus": Rect2(4, h - 44, l - 8, 40),
	}
	if versus:
		resultat.envois = Rect2(4, h - 112, l - 8, 64)
	return resultat


static func _paysage(l: float, h: float, versus: bool) -> Dictionary:
	var droite: float = roundf(clampf(l * 0.23, 148, 216))
	var gauche: float = roundf(clampf(l * 0.2, 116, 184)) + 4 if versus else 0
	var resultat: Dictionary = {
		"entete": Rect2(4, 4, l - 8, 50),
		"plateau": Rect2(gauche + 4, 58, l - gauche - droite - 12, h - 106),
		"defenses": Rect2(l - droite - 4, 58, droite, h - 106),
		"pied": Rect2(4, h - 44, l - droite - 12, 40),
		"plus": Rect2(l - droite - 4, h - 44, droite, 40),
	}
	if versus:
		resultat.envois = Rect2(4, 58, gauche - 4, h - 106)
	return resultat


static func _panoramique(l: float, h: float, versus: bool) -> Dictionary:
	var cote: float = roundf(clampf((l - 1.25 * h) / 2, 148, 242))
	var droite: float = l - cote - 4
	var resultat: Dictionary = {
		"entete": Rect2(4, 4, cote, 138 if versus else h - 112),
		"plateau": Rect2(cote + 8, 4, l - 2 * cote - 16, h - 8),
		"defenses": Rect2(droite, 4, cote, h - 68 if versus else h - 8),
		"pied": Rect2(droite if versus else 4, h - 60 if versus else h - 104, cote, 56),
		"plus": Rect2(4, h - 44, cote, 40),
	}
	if versus:
		resultat.envois = Rect2(4, 146, cote, h - 194)
	return resultat
