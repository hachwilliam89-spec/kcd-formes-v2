class_name AmbianceHd
extends Node3D
## Soleil, ciel, brume et poussière. Deux heures du jour à comparer.

const HEURES: Dictionary = {
	"jour": {"soleil": Color("ffe6bf"), "force": 0.82, "hauteur": -46.0, "ciel": Color("aab6f0"), "ambiance": 0.36,
		"brume": Color("e9b98a"), "rais": 0.06},
	"crepuscule": {"soleil": Color("ff8f5a"), "force": 0.62, "hauteur": -26.0, "ciel": Color("6a70c8"), "ambiance": 0.42,
		"brume": Color("5d4470"), "rais": 0.05},
}
const ORIENTATION: float = -38.0

var _soleil: DirectionalLight3D = DirectionalLight3D.new()
var _milieu: WorldEnvironment = WorldEnvironment.new()
var _poussiere: CPUParticles3D = CPUParticles3D.new()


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
	_lever_poussiere()


## Les distances de brume suivent le recul de la caméra : elle ne voile que le fond.
func regler(heure: String, recul: float) -> void:
	var fiche: Dictionary = HEURES[heure]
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


func _lever_poussiere() -> void:
	var grain: BoxMesh = BoxMesh.new()
	grain.size = Vector3.ONE * 0.035
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.albedo_color = Color(1, 0.88, 0.62, 0.55)
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grain.material = matiere
	_poussiere.mesh = grain
	_poussiere.amount = 140
	_poussiere.lifetime = 9
	_poussiere.preprocess = 9
	_poussiere.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_poussiere.emission_box_extents = Vector3(13, 1.6, 10)
	_poussiere.position = Vector3(8, 1.8, 7)
	_poussiere.direction = Vector3(1, 0.15, 0.1)
	_poussiere.spread = 20
	_poussiere.gravity = Vector3.ZERO
	_poussiere.initial_velocity_min = 0.3
	_poussiere.initial_velocity_max = 0.9
	_poussiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poussiere)
