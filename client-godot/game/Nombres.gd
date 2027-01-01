class_name Nombres
extends RefCounted
## Écriture française des nombres affichés.


## Deux décimales au plus, sans zéro inutile : 4 et 2,5.
static func francais(valeur: float) -> String:
	return str(snappedf(valeur, 0.01)).trim_suffix(".0").replace(".", ",")
