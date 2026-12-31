extends RefCounted
## Textes de présentation repris de frontend-web/components/game/tutorial.ts.
## Les valeurs chiffrées interpolées viennent des DTO de carte et de tour.

const ENNEMIS: Dictionary = {
	"GOBLIN": [
		"Gobelin",
		"Piétaille rapide et fragile. Peu de PV : n'importe quelle tour l'abat. Le vrai danger, c'est le nombre — prévois du dégât de zone.",
	],
	"ORC": [
		"Orc",
		"Plus résistant que le gobelin et avance en groupe. Rien de spécial, mais il encaisse : concentre le feu pour ne pas te faire déborder.",
	],
	"TROLL": [
		"Troll de roche",
		"Il frappe le sol. Des pics de roche jaillissent un à un jusqu’au pied de ta tour. Une baliste perce sa cuirasse.",
	],
	"SAPEUR": [
		"Sapeur",
		"Il ne vise PAS le château : il s'en prend à tes TOURS et les détruit. Barre-lui la route avec des murs et garde des tours de rechange.",
	],
	"CHARIOT": [
		"Troll des glaces",
		"Il lance trois cristaux de glace en cloche. Il avance en visant la tour la plus proche. Abats-le avant qu’il ne longe tes défenses.",
	],
	"DARK_KNIGHT": [
		"Chevalier noir",
		"Quelle que soit son arme, repère le cercle violet sous ses pieds. Les tirs physiques ricochent sur son armure. Place un Mage près du chemin, lui seul peut le blesser.",
	],
}

const TOURS: Dictionary = {
	"ARCHER": [
		"Archer",
		"Tour de base, bon marché et à cadence rapide. Polyvalente contre la piétaille. Dégâts modestes par tir : la quantité fait la force.",
	],
	"MAGE": [
		"Mage",
		"Rayon magique continu. SEULE tour capable de blesser le Chevalier noir. Portée courte : colle-la au chemin pour un maximum de temps de tir.",
	],
	"CATAPULT": [
		"Catapulte",
		"Dégâts de ZONE : un tir touche tous les ennemis autour de l'impact. Lente mais dévastatrice sur les groupes serrés.",
	],
	"BALLISTA": [
		"Baliste",
		"Perce-blindage : dégâts accrus contre les grosses cibles. Chère et lente — ton arme anti-élite.",
	],
	"WALL": [
		"Mur-barrage",
		"Seule structure posée SUR le chemin : les ennemis doivent la détruire pour passer. Crée des bouchons sous tes tours.",
	],
}

const ASTUCES: Dictionary = {
	"build": [
		"Construire",
		"Choisis une défense, puis désigne une case sur le terrain.",
	],
	"inspect": [
		"Tes tours",
		"Touche une tour pour la sélectionner et retrouver sa portée. Sa fiche s’ouvre dans le panneau pour l’améliorer ou choisir sa cible.",
	],
	"upgrade": [
		"Améliorer et cibler",
		"Chaque niveau augmente dégâts, portée et solidité. La priorité de tir choisit l’ennemi visé : le plus proche, le plus avancé ou le plus solide.",
	],
	"spring": [
		"Les Jardins éveillés",
		"Le château est au cœur du lac : tous les ennemis finissent sur ses deux ponts. Terre fertile : chaque ennemi tué rapporte +%s %% d’or. Les berges (roseaux, vaguelette) se construisent mais sont inondables : aux vagues %s, la crue en noie une partie : leurs tours ne tirent plus pendant la vague, mais aucun ennemi ne peut les atteindre. Le côté noyé change à chaque crue.",
	],
	"flood": [
		"Crue annoncée",
		"La bruine annonce la crue : les berges qui clignotent seront sous l’eau à la prochaine vague : leurs tours ne tireront pas, mais Sapeurs, rayons et boss ne pourront pas les toucher. Ne compte pas sur elles pour tirer cette fois-ci.",
	],
	"fertile": [
		"Terre fertile",
		"Le printemps est généreux : chaque ennemi tué ici rapporte +%s %% d’or. De quoi reconstruire après une crue — et poser des tours hors des berges inondables.",
	],
	"hail": [
		"Grêle annoncée",
		"Des grêlons tombent : la prochaine vague sera grêlée. Armures cabossées, les ennemis subiront +%s %% de dégâts. C’est le moment d’être agressif.",
	],
	"fogShield": [
		"Brume protectrice",
		"Une de tes tours sera dans la brume à la prochaine vague : elle perd %s case de portée, mais l’ennemi la voit mal. Sapeurs, rayons et ondes du boss lui feront %s %% de dégâts en moins (pas aux murs). Bonne place pour une tour exposée.",
	],
	"autumn": [
		"Le Val des feuilles",
		"Un raccourci coupe le serpentin. La boue brune ralentit les ennemis (pas les Trolls ni les boss) : couvre-la bien. La brume blanche coûte %s case de portée aux tours qu’elle recouvre, mais les cache : elles encaissent %s %% de dégâts en moins (Sapeurs, rayons, boss). Les deux changent de place à chaque vague — une averse annonce le changement : regarde le plateau avant de lancer la vague.",
	],
	"combat": [
		"Pendant les vagues",
		"Tu peux toucher une tour en plein combat pour consulter sa fiche. Construction, amélioration et ciblage attendent la fin de la vague.",
	],
}

const GARDIENS: Dictionary = {
	"spring": ["Titan des Racines", "Quand son poing frappe le sol, les racines remontent jusqu’à la tour la plus proche."],
	"desert": ["Dragon solaire", "Il renverse la tête avant de concentrer son souffle sur la tour la plus proche."],
	"autumn": ["Seigneur écarlate", "Sa hache projette une lame de feuilles sur la tour la plus proche."],
	"fourche": ["Veilleuse des glaces", "Ses lanternes marquent la tour la plus proche. Une lance de glace s’abat sur le flocon."],
}
const AURA_GARDIEN: String = " Son onde étourdit les tours proches. L’aura verte soigne son escorte."
