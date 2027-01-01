class_name FinesseImage
extends RefCounted
## Finesse du rendu en relief, de `MINIMUM` à 1. Un appareil trop lent affiche une image un peu
## moins fine plutôt qu’une image saccadée. Elle ne remonte pas : l’image changerait sans cesse.

const IMAGES_MINIMUM: float = 42.0
const SECONDES_LENTES: int = 3
const PAS: float = 0.2
const MINIMUM: float = 0.4

var valeur: float = 1.0
var _secondes_lentes: int = 0
var _prochain_releve: float = 1.0


## À appeler à chaque image. Vrai quand la finesse vient de baisser.
func suivre(delta: float) -> bool:
	_prochain_releve -= delta
	if _prochain_releve > 0.0:
		return false
	_prochain_releve = 1.0
	return relever(Engine.get_frames_per_second())


## Un relevé par seconde. Plusieurs de suite écartent l’à-coup d’un chargement.
func relever(images_par_seconde: float) -> bool:
	_secondes_lentes = _secondes_lentes + 1 if images_par_seconde < IMAGES_MINIMUM else 0
	if _secondes_lentes < SECONDES_LENTES or is_equal_approx(valeur, MINIMUM):
		return false
	_secondes_lentes = 0
	valeur = maxf(MINIMUM, valeur - PAS)
	return true
