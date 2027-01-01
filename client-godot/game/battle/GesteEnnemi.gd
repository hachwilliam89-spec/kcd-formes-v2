class_name GesteEnnemi
extends RefCounted
## Geste d’un ennemi affiché, marche ou attaque, et image de la planche à montrer.
## Partagé par le plateau 2D et la 2D HD, pour que les deux jouent les mêmes coups.

## Écart maximal entre les cycles de marche de deux ennemis, en secondes.
const DECALAGE_MARCHE: float = 2.0
## Dernière pose où la main sert de départ au coup : la faille part de l’endroit où le marteau
## touche le sol, et les gardiens gardent leur geste tendu jusqu’à la fin.
const POSE_MARTEAU: int = 6
const POSE_GARDIEN: int = 8
const FIN_COU_DRESSE: float = 11.0

var attaque: bool = false
## Dernier coup annoncé par le serveur, gardé jusqu’à la fin du geste.
var visee: TraceSiege
## Début du geste, sur l’horloge du plateau.
var debut: float
var _fin: float = -INF
var _tete: DragonSolaire
var _tete_a_gauche: bool


func _init(temps: float) -> void:
	# Cycles décalés : les ennemis d’une file ne lèvent pas le pied ensemble.
	debut = temps - randf() * DECALAGE_MARCHE


## `frappe` signale une attaque sans tracé, celle des anciens rejeux.
func suivre(nouvelle: TraceSiege, frappe: bool, temps: float, duree: float) -> void:
	# Terminer la pose même lorsque le premier coup a détruit la tour.
	if temps < _fin:
		if nouvelle != null:
			visee = nouvelle
		return
	var veut_attaquer: bool = nouvelle != null or frappe
	if nouvelle == null and visee == null and veut_attaquer == attaque:
		return
	attaque = veut_attaquer
	visee = nouvelle
	debut = temps
	_fin = temps + duree if nouvelle != null else -INF
	_tete = null


func ecoule(temps: float) -> float:
	return temps - debut


func pose(temps: float, visuel: EnemyVisual) -> float:
	return ecoule(temps) * visuel.attack_fps if visee != null else AllureEnnemi.SANS_POSE


func image(temps: float, visuel: EnemyVisual, allure: AllureEnnemi) -> int:
	if visee != null and not visuel.origines.is_empty():
		return image_attaque(visuel, allure, pose(temps, visuel))
	if attaque:
		return EnemyVisual.anim_frame(visuel.attack_frames, visuel.attack_fps, ecoule(temps), true)
	return visuel.image_marche(allure.distance, ecoule(temps), allure.arrete)


## Tête du dragon pour le coup en cours. Un demi-tour repart d’un cou au repos.
func tete(a_gauche: bool) -> DragonSolaire:
	if _tete == null or _tete_a_gauche != a_gauche:
		_tete = DragonSolaire.new()
		_tete_a_gauche = a_gauche
	return _tete


static func duree(type: String, carte: String, visuel: EnemyVisual) -> float:
	var secondes: float = float(visuel.attack_frames.y - visuel.attack_frames.x + 1) / visuel.attack_fps
	return secondes + DragonSolaire.PROLONGATION if est_dragon(type, carte) else secondes


## Le coup est porté les pieds plantés, puis les pas reprennent pendant la récupération.
## Un coup terminé garde sa dernière pose jusqu’au tick suivant, sans pas de marche parasite.
static func image_attaque(visuel: EnemyVisual, allure: AllureEnnemi, moment: float) -> int:
	if moment >= AllureEnnemi.DERNIERE_POSE_APPUI and allure.en_mouvement and visuel.foulee > 0:
		return visuel.image_marche(allure.distance, 0, false)
	return mini(visuel.attack_frames.x + floori(moment), visuel.attack_frames.y)


## En marche, le cou du dragon se dresse dès l’élan et le corps garde ses pas.
static func cou_dresse(allure: AllureEnnemi, moment: float) -> bool:
	return moment >= (2.0 if allure.en_mouvement else 3.0) and moment < FIN_COU_DRESSE


static func image_dragon(visuel: EnemyVisual, allure: AllureEnnemi, moment: float) -> int:
	if allure.en_mouvement:
		return visuel.image_marche(allure.distance, 0, false)
	if cou_dresse(allure, moment):
		# Le cou est dessiné séparément. Les poses du jet animent encore l’aile et la queue.
		var pose_visible: int = 7 if MouvementReduit.actif else floori(moment)
		return visuel.attack_frames.x + clampi(pose_visible, 5, 8)
	return mini(visuel.attack_frames.x + floori(moment), visuel.attack_frames.y)


## Départ du coup, depuis le centre de l’image, en pixels du plateau.
static func main(type: String, visuel: EnemyVisual, allure: AllureEnnemi, moment: float) -> Vector2:
	var indice: int = mini(floori(moment), visuel.origines.size() - 1)
	if type == "TROLL":
		indice = mini(POSE_MARTEAU, indice)
	elif type == "BOSS_WARLORD":
		indice = mini(POSE_GARDIEN, indice)
	return visuel.origines[indice] * Vector2(-allure.largeur if allure.a_gauche else allure.largeur, 1)


## Le web ne fait avancer l’effet entre deux poses que pour les gardiens, les trolls et le chevalier.
static func pose_effet(type: String, moment: float) -> float:
	return floorf(moment) if type in ["GOBLIN", "ORC", "SAPEUR"] else moment


static func echelle(visuel: EnemyVisual) -> float:
	return visuel.display_cells * Grid.CELL_SIZE / visuel.frame_size.x


static func est_dragon(type: String, carte: String) -> bool:
	return type == "BOSS_WARLORD" and carte == "desert"


## La Veilleuse des glaces plane au-dessus du chemin.
static func vole(type: String, carte: String) -> bool:
	return type == "BOSS_WARLORD" and carte == "fourche"


## Hauteur au-dessus du sol, en pixels du plateau.
static func hauteur_vol(type: String, id: String, carte: String, temps: float) -> float:
	if type == "DARK_KNIGHT":
		return LevitationChevalier.hauteur(LevitationChevalier.instant(temps, id))
	if vole(type, carte) and not MouvementReduit.actif:
		return 4 + sin(temps / 0.31) * 3
	return 0.0
