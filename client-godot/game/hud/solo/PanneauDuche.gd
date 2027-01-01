class_name PanneauDuche
extends PanelContainer
## Duché défendu et conditions de la prochaine vague (LandPanel).

var _defi: String = ""


func presenter(catalogue: VisualCatalog, carte: String, decor: DecorSet) -> void:
	var fiche: Dictionary = decor.presentation if decor != null else {}
	var indice: int = maxi(0, catalogue.duches.find(carte))
	%Saison.text = Hud.DUCHES[indice]
	%MapTitle.text = fiche.get("nom", MapNames.label(carte))
	_defi = fiche.get("description", "")
	%Description.text = _defi
	%Panorama.presenter(TextureCache.get_texture(catalogue.habillage.path_join("duches.png")), Hud.CADRAGES[indice])


func adapter(mesures: MesuresSolo) -> void:
	%Panorama.custom_minimum_size.y = mesures.panorama


## La prévision du serveur remplace le défi du duché quand elle change la défense.
func prevoir(terrain: TerrainForecastDto) -> void:
	var conditions: String = _defi
	if terrain != null and terrain.flooded:
		conditions = "Crue • Les tours des berges inondées sont hors service."
	elif terrain != null and not terrain.fog_cells.is_empty():
		conditions = "La brume protège tes tours, mais réduit leur portée. La boue ralentit les petites unités."
	if terrain != null and terrain.hail:
		conditions += " Grêle · Ennemis plus vulnérables"
	%Description.text = conditions
