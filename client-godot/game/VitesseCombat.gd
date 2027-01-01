class_name VitesseCombat
extends RefCounted
## Vitesse du replay solo, choisie par le joueur et gardée d'une vague à l'autre.
## Le serveur a déjà simulé toute la vague : accélérer l'horloge du client ne change que
## l'affichage. La coop et le versus se jouent en direct et n'ont pas ce réglage.

const NORMALE: float = 1.0
const RAPIDE: float = 2.0

var rapide: bool = false


func basculer() -> void:
	rapide = not rapide


## L'accélération ne vaut que pendant le combat : les menus et la préparation gardent leur rythme.
func appliquer(combat_en_cours: bool, combat: BattleView) -> void:
	var acceleree: bool = rapide and combat_en_cours
	# L'horloge du moteur entraîne ensemble les ticks, les tirs, la météo et les animations.
	Engine.time_scale = RAPIDE if acceleree else NORMALE
	combat.bruitages_rapides = BruitagesRapides.new() if acceleree else null


## L'horloge du moteur est commune à tous les écrans.
static func retablir() -> void:
	Engine.time_scale = NORMALE
