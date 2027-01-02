class_name AmbianceHd
extends Node3D
## Soleil, ciel, brume et grains portés par le vent, réglés par SaisonHd.

const ORIENTATION: float = -38.0

var _soleil: DirectionalLight3D = DirectionalLight3D.new()
var _milieu: WorldEnvironment = WorldEnvironment.new()
var _grains: CPUParticles3D = CPUParticles3D.new()


func _ready() -> void:
	_soleil.shadow_enabled = true
	_soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_soleil.directional_shadow_max_distance = 190
	_soleil.shadow_blur = 0.6
	_soleil.shadow_bias = 0.08
	_soleil.shadow_normal_bias = 1.6
	add_child(_soleil)
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	air.glow_enabled = true
	air.glow_intensity = 0.7
	air.glow_strength = 1.0
	air.glow_bloom = 0.0
	air.glow_hdr_threshold = 0.95
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	air.fog_enabled = true
	air.fog_mode = Environment.FOG_MODE_DEPTH
	air.fog_sky_affect = 1.0
	_milieu.environment = air
	add_child(_milieu)


func installer(carte: String) -> void:
	_lever_grains(SaisonHd.fiche(carte)["grains"])


## Le halo relit toute l’image plusieurs fois : un appareil lent s’en passe.
func garder_halo(actif: bool) -> void:
	_milieu.environment.glow_enabled = actif


## Sans ombre portée, chaque volume n’est dessiné qu’une fois. Les ombres au pied restent.
func garder_ombres(actives: bool) -> void:
	_soleil.shadow_enabled = actives


## Les distances de brume suivent le recul de la caméra : elle ne voile que le fond.
func regler(carte: String, heure: String, recul: float) -> void:
	var fiche: Dictionary = SaisonHd.lumiere(carte, heure)
	_soleil.rotation_degrees = Vector3(fiche["hauteur"], ORIENTATION, 0)
	_soleil.light_color = fiche["soleil"]
	_soleil.light_energy = fiche["force"]
	var air: Environment = _milieu.environment
	air.background_color = fiche["brume"]
	air.ambient_light_color = fiche["ciel"]
	air.ambient_light_energy = fiche["ambiance"]
	air.fog_light_color = fiche["brume"]
	air.fog_depth_begin = recul + 9
	air.fog_depth_end = recul + 30
	air.fog_density = 0.9


func _lever_grains(reglage: Dictionary) -> void:
	var grain: BoxMesh = BoxMesh.new()
	var taille: float = reglage["taille"]
	# Plats : un pétale ou une feuille qui tourne change de silhouette.
	grain.size = Vector3(taille, taille * 0.4, taille)
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.vertex_color_use_as_albedo = true
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grain.material = matiere
	var chute: float = reglage["chute"]
	var derive: float = reglage["derive"]
	var vitesse: Vector3 = Vector3(derive, -chute, derive * 0.2)
	_grains.mesh = grain
	_grains.amount = reglage["nombre"]
	_grains.lifetime = 9
	_grains.preprocess = 9
	_grains.color_initial_ramp = _nuancier(reglage["couleurs"])
	_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_grains.emission_box_extents = Vector3(14, 1.6, 11)
	_grains.position = Vector3(10 - derive * 4, 1.8 + maxf(0, chute) * 4, 8)
	_grains.direction = vitesse.normalized()
	_grains.spread = 20
	_grains.gravity = Vector3.ZERO
	_grains.initial_velocity_min = vitesse.length() * 0.5
	_grains.initial_velocity_max = vitesse.length() * 1.5
	_grains.particle_flag_rotate_y = true
	_grains.angle_max = 360
	_grains.angular_velocity_min = -160
	_grains.angular_velocity_max = 160
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grains)


## Couleurs franches, sans mélange entre deux teintes.
func _nuancier(couleurs: Array) -> Gradient:
	var nuancier: Gradient = Gradient.new()
	nuancier.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	nuancier.offsets = PackedFloat32Array(range(couleurs.size()).map(func(i: int) -> float: return float(i) / couleurs.size()))
	nuancier.colors = PackedColorArray(couleurs)
	return nuancier
