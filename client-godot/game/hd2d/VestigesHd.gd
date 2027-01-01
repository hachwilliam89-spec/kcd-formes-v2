class_name VestigesHd
extends RefCounted
## Sur les anciennes routes des convois, le même losange à quatre pointes
## survit à la chute des ouvrages. Ce sont des traces, sans effet de combat.

const TEMPLE: Array[String] = [
	"......a.................",
	".....ada.........d......",
	".....adc......a..d..a...",
	"....addca......addda....",
	"....dbbca.....adcccda...",
	"....dbbca....adcaaacda..",
	"...addddca....adcccda...",
	"...aaaaaaa.....addda....",
	"....dbbca.....a..d..a...",
	"....dacca........d......",
	"....bbaca.....bbca......",
	"....dbaaa....dcccaa.....",
	"....dbbca....dbabca.....",
	"...addddca...bbabca..bc.",
	".dbcccccca..adbbbcaaaca.",
	"dbbaaaaabccbbbbcccbbcca.",
]
const GUE: Array[String] = [
	"a......................a",
	"aaa..................aaa",
	".dbbbbaaa.......aaabbbd.",
	"..cdddddbba...abbddddc..",
	"....accba......abccac...",
	"....abcaa......acbaa....",
	"..bbdbbbbb....bbbdbbbba.",
	"..aaaaaaaa....aaaaaaaaa.",
	"....abca.......aaca.....",
	"....abaa........bca.....",
	"....abca........aac.....",
	"....abca........bba.....",
	"..bbddbca......bbdba....",
	".abbbccca....abbbbcca...",
	".aaaabbca..abbaaaabbba..",
]
const AQUEDUC: Array[String] = [
	"..ee...............e....",
	".ebbbbddeee........ee...",
	"ebdcccbdbbba.....ebbdba.",
	".eabbbcccccbb...abbaaae.",
	".eeaccccbbbbaa.aaabccbe.",
	"..eabca...abbbcbbca.eea.",
	"...ebca.....abbbca..e...",
	"...abca......abca.......",
	"...aeca......ebca.......",
	"...aecae.....beca.......",
	"..eabcea.....abca.......",
	"..ebdbca....abddba..ee..",
	".eabbccaa..abbbcccaebbe.",
	"ebbbbccba.eaaaaabbbeeeea",
]
const COL: Array[String] = [
	".....dd.................",
	"....dddd................",
	"...addcba.......dd......",
	"...abcbca......ddda.....",
	"...abfcba.....adbcba....",
	"...abcfba.....abfcba....",
	"...abfcba.....abcfba....",
	"...abcfba.....abcbaa....",
	"..adddddda....abbaa.....",
	"..abbbcbaa...adddda.....",
	"..acccbba....abbcca..dd.",
	".dddbbcaa....abbbca.dda.",
	"dddbbccbbaddddbbccabbba.",
]
const BORNE: Array[String] = [
	"....bbba....",
	"...bdbcca...",
	"..abbbcca...",
	"..acafaca...",
	"..acfffca...",
	"..afacafa...",
	"..acfffca...",
	"..acafaca...",
	"..abcbcca...",
	".abbbbbcca..",
	"abbacccbbca.",
	"aaabbbccaaa.",
]
const PAYS: Dictionary = {
	"desert": [TEMPLE, "472038", "bc6334", "783331", "ffce64", "ffbc34", "fff981", Vector2(8.7, -0.27), Vector2(-1.6, 14.2)],
	"autumn": [GUE, "311931", "ad3941", "643047", "e99f51", "c74823", "ffca67", Vector2(7.5, -0.24), Vector2(-1.4, 13.6)],
	"spring": [AQUEDUC, "2b364d", "b6a683", "686081", "ffe4b2", "43834c", "73fff4", Vector2(4.3, -0.16), Vector2(15.7, -0.32)],
	"fourche": [COL, "1b2552", "586991", "35436e", "dbf7ff", "88bfdf", "67faff", Vector2(6.08, -0.2), Vector2(-1.42, 12.35)],
}


static func dresser(relief: ReliefHd, carte: String) -> void:
	var pays: Array = PAYS[carte]
	var palette: Dictionary = {}
	for i: int in 6:
		palette[String.chr(97 + i)] = Color(pays[i + 1])
	var site: Vector2 = pays[7]
	_poser(relief, site, MotifsVie.peindre(pays[0], palette), 2.45)
	var borne: Texture2D = MotifsVie.peindre(BORNE, palette)
	_poser(relief, site + Vector2(1.48, 0.06), borne, 0.72)
	_poser(relief, pays[8], borne, 1.06)


static func _poser(relief: ReliefHd, site: Vector2, image: Texture2D, largeur: float) -> void:
	var planche := PlancheHd.creer(image, image.get_size(), largeur, 0.97, 0.35)
	planche.name = "Vestige"
	planche.position = Vector3(site.x, relief.hauteur(floori(site.x), floori(site.y)), site.y)
	relief.add_child(planche, true)
	if not MouvementReduit.actif:
		var matiere: ShaderMaterial = planche.material_override
		matiere.set_shader_parameter("pulsation", 0.65)
