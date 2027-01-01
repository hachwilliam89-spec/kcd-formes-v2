class_name ApercuPose
extends RefCounted
## Repères de GameScene, partagés entre la préparation solo et les plateaux live.

const OR: Color = Color("f2c94c")
const CREME: Color = Color("f5ecd0")
const OPACITE_CHATEAU_DEGAGE: float = 0.25

var selection: String = ""
var multijoueur: bool = false
var _carte: MapLayoutDto
var _vue: MapView
var _barre: TowerBar
var _saison: SeasonView
var _silhouette: TowerDto = TowerDto.new()


func configurer(carte: MapLayoutDto, vue: MapView, barre: TowerBar, saison: SeasonView) -> void:
	_carte = carte
	_vue = vue
	_barre = barre
	_saison = saison
	selection = ""


## Vrai si le clic est consommé, même quand il referme simplement la fiche.
func inspecter(tour: TowerDto) -> bool:
	if tour == null and selection.is_empty():
		return false
	if tour == null or tour.type == "WALL" or (multijoueur and selection == tour.id):
		selection = ""
	else:
		selection = tour.id
	return true


func teinte(tour: TowerDto) -> Color:
	if _vue == null or tour.type == "WALL":
		return Color.WHITE
	if tour.id == selection:
		return Color(1.35, 1.22, 1.05)
	if tour.cell == _vue.survol:
		return Color(1.23, 1.23, 1.23)
	return Color.WHITE


## Case constructible sous le pointeur, ou MapView.HORS_CARTE.
func emplacement_vise() -> Vector2i:
	if _vue == null or not _carte.is_buildable(_vue.survol):
		return MapView.HORS_CARTE
	return _vue.survol


## Le donjon déborde sur la grille : il s’efface pour laisser voir la case visée derrière ses toits.
func opacite_chateau(chateau: DecorSet.Item) -> float:
	if _vue == null or not _carte.is_buildable(_vue.survol):
		return 1.0
	var coin: Vector2 = chateau.position - Vector2(chateau.size.x * 0.5, chateau.size.y)
	var masque: Rect2 = Rect2(coin, chateau.size)
	return OPACITE_CHATEAU_DEGAGE if masque.intersects(Grid.cell_rect(_vue.survol)) else 1.0


func dessiner(combat: BattleView, tours: Dictionary) -> void:
	if _vue == null:
		return
	var choisie: TowerDto = tours.get(selection)
	if choisie != null:
		_marquer(combat, choisie, true)
	var cellule: Vector2i = _vue.survol
	if not _carte.contains(cellule):
		return
	var tour: TowerDto = combat.tour_affichee(cellule)
	if tour != null:
		if tour != choisie and tour.type != "WALL":
			_marquer(combat, tour, false)
		return
	if _barre.busy or choisie != null:
		return
	var modele: TowerSpecDto = _barre.selected_spec()
	if modele != null:
		_previsualiser(combat, modele, cellule)


func _previsualiser(combat: BattleView, modele: TowerSpecDto, cellule: Vector2i) -> void:
	combat.placer_repere(_vue.repere(cellule))
	var motif: String = _barre.motif_refus(modele, _carte, cellule)
	var possible: bool = motif.is_empty()
	var couleur: Color = Color("5bbd3a") if possible else Color("d64545")
	var cadre: Rect2 = Grid.cell_rect(cellule)
	combat.draw_rect(cadre, Color(couleur, 0.3))
	combat.draw_rect(cadre.grow(-1), Color(couleur, 0.9), false, 2)
	var niveau: TowerSpecDto.Level = modele.level(1)
	if niveau != null:
		_portee(combat, cellule, niveau.range_cells, Color("ffe066"), 0.6 if possible else 0.3)
	_silhouette.cell = cellule
	_silhouette.type = modele.type
	var teinte_pose: Color = Color(Color.WHITE, 0.6) if possible else Color("ff7070", 0.4)
	combat.placer_repere(_vue.repere(cellule, true))
	var haut: float = combat.dessiner_tour(_silhouette, teinte_pose)
	var texte: String = "%d or%s" % [modele.cost, _saison.cell_note(cellule)] if possible else motif
	var police: Font = ThemeDB.fallback_font
	var largeur: float = police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var x: float = clampf(cadre.get_center().x - largeur / 2, 3, _vue.local_size().x - largeur - 3)
	var position: Vector2 = Vector2(x, maxf(18, haut - 6))
	combat.draw_string_outline(police, position, texte,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color("1a1006"))
	combat.draw_string(police, position, texte,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, OR if possible else Color("ffb4a8"))


func _portee(combat: BattleView, cellule: Vector2i, portee: float,
		couleur: Color, opacite: float) -> void:
	var rayon: float = (portee - _saison.fog_penalty_at(cellule)) * Grid.CELL_SIZE
	if rayon <= 0:
		return
	var centre: Vector2 = Grid.cell_center(cellule)
	combat.draw_circle(centre, rayon, Color(couleur, opacite * 0.1))
	combat.draw_arc(centre, rayon, 0, TAU, 96, Color(couleur, opacite), 2, true)


func _marquer(combat: BattleView, tour: TowerDto, choisie: bool) -> void:
	combat.placer_repere(_vue.repere(tour.cell))
	var cadre: Rect2 = Grid.cell_rect(tour.cell).grow(-1)
	_portee(combat, tour.cell, tour.range_cells, OR if choisie else CREME, 0.8 if choisie else 0.5)
	if not choisie:
		combat.draw_rect(cadre, Color(CREME, 0.8), false, 2)
		return
	for direction: Vector2 in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
		var coin: Vector2 = cadre.get_center() - direction * cadre.size * 0.5
		var points: PackedVector2Array = PackedVector2Array([
			coin + Vector2(direction.x * 10, 0), coin, coin + Vector2(0, direction.y * 10)
		])
		combat.draw_polyline(points, Color("2a1a06"), 5)
		combat.draw_polyline(points, OR, 3)
	if multijoueur or _barre.busy:
		return
	var modele: TowerSpecDto = _barre.spec_of(tour.type)
	if modele == null or tour.level >= modele.levels.size():
		return
	var apres: float = modele.level(tour.level + 1).range_cells
	var rayon: float = (apres - _saison.fog_penalty_at(tour.cell)) * Grid.CELL_SIZE
	if apres <= tour.range_cells or rayon <= 0:
		return
	var pas: float = 10.0 / rayon
	for indice: int in range(ceili(TAU / pas)):
		var debut: Vector2 = cadre.get_center() + Vector2.from_angle(indice * pas) * rayon
		var fin: Vector2 = cadre.get_center() + Vector2.from_angle((indice + 0.55) * pas) * rayon
		combat.draw_line(debut, fin, Color("152536", 0.65), 3, true)
		combat.draw_line(debut, fin, Color("7ef8da"), 1.7, true)
