class_name JaugesHd
extends Control
## Barres de vie dessinées à plat par-dessus la scène : elles restent nettes et lisibles
## malgré la lumière, la brume et le flou.

const HAUTEUR: float = 4.0
const VERT: Color = Color("3ddc78")
const ROUGE: Color = Color("ef4444")
const BLEU: Color = Color("62c8ff")
const SEUIL_BAS: float = 0.3

var camera: CadreHd
var combat: CombatHd


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if camera == null or combat == null:
		return
	for jauge: Dictionary in combat.jauges():
		var lieu: Vector3 = jauge["lieu"]
		var centre: Vector2 = camera.unproject_position(lieu)
		# En plan proche, ne pas accrocher au bord une unité entièrement hors champ.
		if centre.y < HAUTEUR + 2 and camera.unproject_position(jauge["pied"]).y < 0:
			continue
		var case: float = camera.unproject_position(lieu + Vector3.RIGHT).x - centre.x
		var largeur: float = case * float(jauge["largeur"])
		var part: float = clampf(jauge["part"], 0, 1)
		var cadre: Rect2 = cadre_jauge(centre, largeur)
		var teinte: Color = VERT if part > SEUIL_BAS else ROUGE
		if jauge.get("allie", false):
			teinte = BLEU
		draw_rect(cadre.grow(1), Color(0.08, 0.05, 0.1, 0.8))
		draw_rect(Rect2(cadre.position, Vector2(largeur * part, HAUTEUR)), teinte)


static func cadre_jauge(centre: Vector2, largeur: float) -> Rect2:
	# Même marge haute que drawEnemyHpBar dans GameScene.
	return Rect2(centre.x - largeur * 0.5, maxf(2, centre.y - HAUTEUR), largeur, HAUTEUR)
