class_name VitesseCombat
extends RefCounted
## Vitesse du replay solo, choisie par le joueur et gardée d'une vague à l'autre.
## Le serveur a déjà simulé toute la vague : accélérer l'horloge du client ne change que
## l'affichage. La coop et le versus se jouent en direct et n'ont pas ce réglage.

const NORMALE: float = 1.0
const RAPIDE: float = 2.0
## Les coups se suivent deux fois plus vite : les bruitages répétés sont espacés un peu plus
## que l'accélération, pour que la vague ne soit pas plus bruyante qu'à la vitesse normale.
const ESPACEMENT_BRUITAGES: float = 3.0

var rapide: bool = false


func basculer() -> void:
	rapide = not rapide


## L'accélération ne vaut que pendant le combat : les menus et la préparation gardent leur rythme.
func appliquer(combat_en_cours: bool, combat: BattleView) -> void:
	var acceleree: bool = rapide and combat_en_cours
	# L'horloge du moteur entraîne ensemble les ticks, les tirs, la météo et les animations.
	Engine.time_scale = RAPIDE if acceleree else NORMALE
	combat.espacement_bruitages = ESPACEMENT_BRUITAGES if acceleree else 1.0


## L'horloge du moteur est commune à tous les écrans.
static func retablir() -> void:
	Engine.time_scale = NORMALE
