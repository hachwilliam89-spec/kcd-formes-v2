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
		var case: float = camera.unproject_position(lieu + Vector3.RIGHT).x - centre.x
		var largeur: float = case * float(jauge["largeur"])
		var part: float = clampf(jauge["part"], 0, 1)
		var cadre: Rect2 = Rect2(centre - Vector2(largeur * 0.5, HAUTEUR), Vector2(largeur, HAUTEUR))
		var teinte: Color = VERT if part > SEUIL_BAS else ROUGE
		if jauge.get("allie", false):
			teinte = BLEU
		draw_rect(cadre.grow(1), Color(0.08, 0.05, 0.1, 0.8))
		draw_rect(Rect2(cadre.position, Vector2(largeur * part, HAUTEUR)), teinte)
