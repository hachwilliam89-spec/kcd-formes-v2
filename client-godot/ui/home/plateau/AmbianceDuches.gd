class_name AmbianceDuches
extends RefCounted
## Lumière du plateau des duchés. Le printemps est au matin, l’été à midi, l’automne au
## couchant et l’hiver la nuit. La lumière glisse de l’un à l’autre, jamais d’un coup.

const ACCUEIL: String = "accueil"
const VITESSE: float = 2.4
## `teinte` colore le ciel et l’eau, `nuit` assombrit le ciel, `eclat` allume fenêtres et feux,
## `rais` règle les rayons qui traversent l’image.
const REGLAGES: Dictionary[String, Dictionary] = {
	"accueil": {"teinte": "fff2e2", "nuit": 0.12, "soleil": "ffc78a", "force": 3.1, "direction": Vector3(-0.75, 0.62, 0.55),
		"ciel": "9db4ee", "sol": "8a5a50", "ambiante": 1.25, "brume": "c79ab0", "rais": 0.10, "eclat": 0.25},
	"spring": {"teinte": "fff8ee", "nuit": 0.0, "soleil": "ffe9c4", "force": 3.3, "direction": Vector3(-0.7, 0.8, 0.5),
		"ciel": "b9d4ff", "sol": "6f8a5c", "ambiante": 1.5, "brume": "e3c3cf", "rais": 0.13, "eclat": 0.06},
	"desert": {"teinte": "fff4d6", "nuit": 0.0, "soleil": "fff0c0", "force": 4.0, "direction": Vector3(0.3, 1.0, 0.45),
		"ciel": "bcd6ff", "sol": "c08a52", "ambiante": 1.35, "brume": "f0c692", "rais": 0.07, "eclat": 0.05},
	"autumn": {"teinte": "ffab78", "nuit": 0.42, "soleil": "ff8f4a", "force": 3.4, "direction": Vector3(-0.95, 0.36, 0.35),
		"ciel": "8d7ac0", "sol": "7a3f3a", "ambiante": 1.0, "brume": "b0576a", "rais": 0.17, "eclat": 0.55},
	"fourche": {"teinte": "4a68b8", "nuit": 1.0, "soleil": "8fb4ff", "force": 1.7, "direction": Vector3(0.6, 0.75, 0.35),
		"ciel": "4a68c0", "sol": "26305c", "ambiante": 1.15, "brume": "3a4f96", "rais": 0.05, "eclat": 1.0},
}

var teinte: Color
var nuit: float
var soleil: Color
var force: float
var direction: Vector3
var ciel: Color
var sol: Color
var ambiante: float
var brume: Color
var rais: float
var eclat: float


func _init(nom: String = ACCUEIL) -> void:
	_approcher(nom, 1.0)


## Rapproche la lumière de celle du lieu. Un lieu inconnu garde la lumière de l’accueil.
func glisser(nom: String, delta: float) -> void:
	_approcher(nom, 1.0 - exp(-delta * VITESSE))


func adopter(nom: String) -> void:
	_approcher(nom, 1.0)


func _approcher(nom: String, part: float) -> void:
	var but: Dictionary = REGLAGES.get(nom, REGLAGES[ACCUEIL])
	for cle: String in but:
		if but[cle] is String:
			# Les lumières s’additionnent en valeurs linéaires.
			var couleur: Color = Color(str(but[cle])).srgb_to_linear()
			var actuelle: Color = get(cle)
			set(cle, actuelle.lerp(couleur, part))
		else:
			set(cle, lerp(get(cle), but[cle], part))
