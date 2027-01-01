class_name BruitagesRapides
extends RefCounted
## Bruitages d'une vague jouée deux fois plus vite. Les coups arrivent deux fois plus serrés :
## un bruitage répété est joué une fois sur deux, ce qui garde autant de sons par seconde qu'à
## la vitesse normale. Un coup isolé reste toujours audible.

const ACCELERATION: float = VitesseCombat.RAPIDE
## Silence (ms) après lequel un bruitage n'est plus considéré comme répété.
const REPETITION_MS: int = 600

var _derniers_coups: Dictionary[String, int] = {}
var _derniers_joues: Dictionary[String, bool] = {}


## `delai_ms` : délai minimal du bruitage à la vitesse normale.
func laisser_passer(bruitage: String, delai_ms: int, maintenant_ms: int) -> bool:
	var ecart: int = maintenant_ms - _derniers_coups.get(bruitage, -REPETITION_MS)
	# Ce coup aurait déjà été écarté à la vitesse normale, où l'écart est plus long.
	if ecart * ACCELERATION < delai_ms:
		return false
	_derniers_coups[bruitage] = maintenant_ms
	var joue: bool = ecart >= REPETITION_MS or not _derniers_joues.get(bruitage, false)
	_derniers_joues[bruitage] = joue
	return joue
