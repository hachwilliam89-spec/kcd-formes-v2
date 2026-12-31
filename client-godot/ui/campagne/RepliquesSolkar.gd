extends RefCounted
## Chaque entrée correspond à une scène de SCRIPT_SOLKAR.md. Le serveur fixe les déclencheurs.

const SCENES: Dictionary = {
	"choix_zahir": [
		["Zahir", "Je prends le virage. Couvrez-le."],
		["Kaïran", "Il a dit deux phrases. Il doit vous apprécier."],
	],
	"choix_nayla": [
		["Nayla", "Je vais voir ce qu’il y a après le virage."],
		["Kaïran", "Revenez me le raconter. C’est la partie que j’aime."],
	],
	"choix_idriss": [
		["Idriss", "Puis-je m’arrêter si je trouve quelque chose ?"],
		["Kaïran", "Non. Maréchal, dites-lui non."],
	],
	"sortie_zahir": [
		["Zahir", "En route."],
	],
	"sortie_nayla": [
		["Nayla", "Enfin."],
	],
	"sortie_idriss": [
		["Idriss", "Jusqu’où, exactement ?"],
	],
	"palais_zahir": [
		["Zahir", "Je tiens la porte."],
	],
	"palais_nayla": [
		["Nayla", "Je déteste cette porte."],
	],
	"palais_idriss": [
		["Idriss", "Je serai aux fondations."],
	],
	"risque_zahir": [
		["Zahir", "Ça ira. Une vague."],
	],
	"risque_nayla": [
		["Nayla", "Si je tombe, c’est votre tour qui était mal placée."],
	],
	"risque_idriss": [
		["Idriss", "Êtes-vous sûr de vouloir le savoir ainsi ?"],
	],
	"sapeur": [
		["Zahir", "Celui-là ne regarde que les tours. Abattez-le d’abord."],
	],
	"chevalier": [
		["Idriss", "Flèches, carreaux, boulets, tout rebondit. Et la magie, quelqu’un a essayé ?"],
	],
	"tour_perdue": [
		["Zahir", "Virage découvert. On recule d’un poste."],
	],
	"palais_touche": [
		["Kaïran", "Cette façade avait quatre cents ans. Elle ne les faisait pas."],
	],
	"palais_critique": [
		["Kaïran", "Fermez les volets. Cela ne sert à rien, mais fermez-les."],
	],
	"virage": [
		["Nayla", "Plus de tour derrière. Maintenant, c’est intéressant."],
	],
	"chute_zahir": [
		["Nayla", "Il a demandé si le virage tenait. Je lui ai menti."],
	],
	"retour_zahir": [
		["Zahir", "Le virage n’a pas tenu."],
	],
	"chute_nayla": [
		["Zahir", "Elle est vivante. Elle se plaint du brancard."],
	],
	"retour_nayla": [
		["Nayla", "Trois vagues allongée. Qui a rangé mes sabres ?"],
	],
	"chute_idriss": [
		["Kaïran", "Il prend des notes. Quelqu’un lui a donné de quoi écrire."],
	],
	"retour_idriss": [
		["Idriss", "J’ai manqué quelque chose ?"],
	],
	"bilan_1": [
		["Kaïran", "C’est donc ça, une victoire. J’imaginais moins de poussière."],
		["Zahir", "Ils ont testé nos tours. Demain, ils en viseront une."],
	],
	"infirmerie_idriss": [
		["À l’infirmerie", "Idriss a étalé les plans du palais sur sa couverture."],
	],
	"civiere_zahir": [
		["Sur une civière", "Zahir a refusé qu’on l’emmène plus loin."],
	],
	"bilan_3": [
		["Idriss", "Il y a une pierre sous la salle du trône. Vous le saviez ?"],
		["Kaïran", "C’est un palais. Il y a des pierres partout."],
		["Idriss", "Celle-ci est gravée. Et c’est vers elle qu’ils creusent."],
		["Kaïran", "On m’a toujours dit que c’était une bénédiction."],
		["Idriss", "Qui vous l’a dit ?"],
	],
	"bilan_5": [
		["Zahir", "Gardez-le en vie. Il cherchait à entrer sous le palais. Je veux savoir qui l’envoie."],
		["Aux fondations", "Un garde lie les poignets du prisonnier. Sous la corde, une marque sombre."],
		["Le garde", "Il s’est brûlé."],
		["Zahir", "Serre moins."],
		["Nayla", "Regarde ses yeux. Il ne nous surveille pas."],
		["Zahir", "Il compte les issues."],
		["Nayla", "Non. Il regarde les maisons."],
	],
	"bilan_5_garde": [
		["Zahir", "Gardez-le en vie. Il cherchait à entrer sous le palais. Je veux savoir qui l’envoie."],
		["Aux fondations", "Un garde lie les poignets du prisonnier. Sous la corde, une marque sombre."],
		["Le garde", "Il s’est brûlé."],
		["Zahir", "Serre moins. Il compte les issues."],
		["Le garde", "Je l’ai changé de côté deux fois, capitaine. Il se retourne toujours vers les maisons."],
	],
	"bilan_7": [
		["Kaïran", "Il a parlé, votre prisonnier ?"],
		["Zahir", "Il a demandé de l’eau."],
		["Kaïran", "Il parle notre langue ?"],
		["Zahir", "Mieux que votre intendant."],
	],
	"bilan_9": [
		["Nayla", "Tiens. Ceux-là marchent au pas. Depuis quand les monstres savent-ils défiler ?"],
		["Zahir", "Où ?"],
		["Nayla", "Derrière la brèche."],
		["Zahir", "Combien ?"],
		["Nayla", "Je regardais celui de devant. Il porte les armes de la vieille garde. Celle de la fresque."],
		["Kaïran", "La garde du roi est morte depuis des siècles."],
		["Nayla", "Va le lui dire."],
	],
	"bilan_9_garde": [
		["Le garde", "Une colonne derrière la brèche. Ils marchent au pas."],
		["Zahir", "Combien ?"],
		["Le garde", "Je n’ai vu que le premier rang. Le chevalier porte les armes de la vieille garde."],
		["Kaïran", "La garde du roi est morte depuis des siècles."],
		["Le garde", "C’est ce que j’ai dit à la relève. Ils m’ont envoyé vous chercher."],
	],
	"dragon": [
		["Kaïran", "Je connais cette silhouette. Elle est gravée au-dessus de ma porte."],
	],
	"borne": [
		["Kaïran", "Une borne à terre. Il essaie de barrer la route à leurs soldats… Vous avez vu les chaînes de lumière ?"],
	],
	"seuil_ouvert": [
		["Le garde", "Une autre colonne sur la route, Monseigneur. Nos portes ne tiendront plus."],
		["Kaïran", "Ouvrez les puits du sud. Faites sortir les familles par les galeries."],
	],
	"briseur": [
		["Le Briseur", "Laissez passer le chariot. Attendez que les blessés soient à couvert."],
	],
	"tour_briseur": [
		["Zahir", "Il connaît nos postes. Tous."],
	],
	"sommation": [
		["Le garde", "J’étais sur le chariot. Avant le premier tir, le duc a parlé au chevalier, par-dessus ma tête."],
		["Le Briseur", "Je viens pour la pierre. Donnez-la, et personne d’autre ne mourra ici ce soir."],
		["Kaïran", "Vous portez l’armure d’une garde disparue. Au nom de qui parlez-vous ?"],
		["Le Briseur", "Demandez à votre maison pourquoi elle a rappelé ses cavaliers.", 2.0],
	],
	"briseur_vaincu": [
		["Le Briseur", "Relevez les miens d’abord."],
	],
	"rappel_briseur": [
		["Le Briseur", "Vous avez encore vos murs. Nous n’avions pas ça."],
	],
	"fermeture_briseur": [
		["Le garde", "La dernière borne a cédé. La pierre du palais s’est éclairée et la brèche s’est refermée."],
		["Kaïran", "J’ai fait ouvrir les archives. Deux ordres. Le même sceau, la même main."],
		["Kaïran", "Le premier envoie nos cavaliers aux derniers chariots. Le second les rappelle à nos puits."],
		["Le garde", "Et le mot pour prévenir les chariots ?"],
		["Kaïran", "Il n’y est pas."],
		["Idriss", "L’empreinte sur cette borne…"],
		["Le garde", "Sur l’écu du chevalier. Je l’ai vue de près."],
	],
	"fermeture": [
		["Le garde", "La pierre sous le palais… Elle s’est éclairée quand la dernière borne a cédé."],
		["Kaïran", "La brèche se referme. Et le Dragon… il nous laisse passer."],
		["L’éclaireur", "Avant de disparaître, un chevalier m’a laissé un message pour votre maison."],
		["L’éclaireur", "« Demandez à votre maison pourquoi elle a rappelé ses cavaliers. »"],
		["Kaïran", "Qu’on m’apporte les ordres de marche. Les originaux."],
		["Idriss", "Sur cet éclat de borne… Cette empreinte, où l’ai-je vue ?"],
		["L’éclaireur", "Sur l’étendard."],
	],
	"apres_fermeture": [
		["Le Dragon solaire", "Il portait ce sceau quand il escortait les chariots."],
		["Le garde", "Le prisonnier… Je tenais encore la corde. La boucle est toujours nouée."],
		["Idriss", "Qu’as-tu vu sur lui ? N’importe quoi."],
		["Le garde", "Rien. Sa brûlure, sous la corde."],
		["Idriss", "J’avais mal lu. Je cherchais « fermer ». C’est écrit « rappeler »."],
		["Kaïran", "Rappeler où ?"],
		["Idriss", "Je ne sais pas encore."],
	],
	"bilan_10": [
		["Zahir", "Ils se replient."],
		["Kaïran", "Dix assauts. Le palais est debout, à quelques fenêtres près."],
		["Idriss", "La brèche est toujours ouverte."],
		["Kaïran", "Laissez-moi une minute, Idriss. Une seule."],
	],
	"defaite": [
		["Kaïran", "Sortez les blessés d’abord. Le registre ensuite. Moi, on verra."],
	],
}


static func lire(id: String) -> Array:
	if not SCENES.has(id):
		push_error("Réplique de Solkar inconnue : " + id)
	if id == "fermeture" or id == "fermeture_briseur":
		return SCENES[id] + SCENES["apres_fermeture"]
	return SCENES.get(id, [])
