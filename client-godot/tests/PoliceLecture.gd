extends SceneTree
## Les descriptions, les chiffres et les commandes partagent la police accordée aux titres,
## avec tous les caractères français et une hauteur de ligne qui ne pousse pas les panneaux.

const FRANCAIS: String = "ÀÂÇÉÈÊËÎÏÔŒÙÛÜàâçéèêëîïôœùûüÿ’«»·—…×0123456789"
const VARIANTES: Array[StringName] = [&"DetailsBataille", &"TexteInfobulle", &"RepliqueConseil", &"TexteBilan", &"SmallButton"]

var _erreurs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	HabillageBataille.charger()
	var theme: Theme = ThemeDB.get_project_theme()
	for variante: StringName in VARIANTES:
		var police: Font = theme.get_font(&"font", variante)
		_attendre(police.get_font_name().begins_with("Alegreya"), "%s utilise Alegreya" % variante)
	var lecture: Font = theme.get_font(&"font", VARIANTES[0])
	for caractere: String in FRANCAIS:
		_attendre(lecture.has_char(caractere.unicode_at(0)), "La police contient « %s »" % caractere)
	_attendre(lecture.get_height(100) <= 131.0, "Une ligne tient dans 1,3 fois le corps (%s)" % lecture.get_height(100))
	print("OK PoliceLecture" if _erreurs == 0 else "Échec PoliceLecture")
	quit(1 if _erreurs else 0)


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1
