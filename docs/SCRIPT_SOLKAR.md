# Solkar · La parole donnée — script de mission

Version de travail, à relire avec [CAMPAIGN.md](CAMPAIGN.md), [LORE.md](LORE.md) et [HEROES_AND_SIEGE.md](HEROES_AND_SIEGE.md).

## Règles de voix

| Personnage | Comment il parle | Ce qu’il ne fait jamais |
|---|---|---|
| **Kaïran** | Il plaisante, surtout quand il a peur. Il vouvoie le Maréchal. | Plaisanter après la phrase du Briseur. |
| **Zahir** | Des ordres courts, des faits. Il vouvoie Kaïran. | Expliquer ce qu’il ressent. |
| **Nayla** | Elle pique, elle coupe. Elle tutoie tout le monde, sauf le Maréchal. | Laisser passer une phrase creuse. |
| **Idriss** | Il pose des questions et doute à voix haute. | Affirmer ce qu’il n’a pas vérifié. |
| **Le Briseur** | Calme, poli, aucune menace inutile. | Crier. |
| **Le Dragon solaire** | Muet pendant le combat. Une phrase, une fois libre. | Expliquer son serment. |

## Règles d’affichage

- Une réplique tient dans une bulle : 140 caractères au maximum.
- Scènes longues au conseil et aux bilans. En vague, une seule réplique à la fois, liée à ce que l’écran montre.
- Une réplique de vague ne se rejoue pas dans la même mission. Une scène déjà vue peut être passée.
- `[recrue]` : le héros concerné par la réplique. Les trois peuvent combattre dès la première vague.
- `[geste]` : jeu de scène, à montrer sans texte quand l’animation existe.
- **Jouable** : utilisable avec la mission actuelle de dix vagues. **Plus tard** : attend la mise en scène complète.

---

## 1. La salle du conseil · Jouable

*La fresque. Le roi seul sur l’île, quatre ducs qui saluent. Dessous, des civières.*

> **L’intendant** — Altesse, les réserves sont prévues pour la garnison.
>
> **Kaïran** — Alors engagez-les. Ils ont déjà fait la route.
>
> **L’intendant** — Ce sont des blessés.
>
> **Kaïran** — Ajoutez leurs noms au registre.

`[geste]` *Kaïran se tourne vers le joueur.*

> **Kaïran** — Maréchal. J’allais demander à nos marchands combien ils paieraient pour une route en flammes.
>
> **Zahir** — La route tient jusqu’au dernier virage. Après, elle est à eux.
>
> **Nayla** — Elle était à eux aussi hier. Tu disais « presque ».
>
> **Idriss** — Ils sont passés devant douze maisons ouvertes. Aucune n’a été pillée. Que cherchent-ils ?
>
> **Kaïran** — La sortie, j’espère.
>
> **Idriss** — Ils creusaient sous le palais.

`[geste]` *Kaïran ne sourit plus tout à fait.*

> **Kaïran** — Dix assauts, Maréchal. Mes éclaireurs n’osent pas compter plus loin. Qui envoyez-vous ?

### Version courte pour l’écran actuel

`ConseilSolkar.gd` ne fait parler que Kaïran, en trois répliques :

```gdscript
const REPLIQUES: Array[String] = [
	"Mes marchands veulent me louer vingt cavaliers. À ce prix-là, j’espère que les chevaux savent tirer à l’arc.",
	"Je les ai payés. Il reste trois chariots sur la route. Le dernier a perdu une roue.",
	"Les tours couvriront les chariots. Vous, remontez la route. Brisez les deux bornes avant la fin du dixième assaut."
]
```

La réplique sur les « mêmes signes » disparaît du conseil. Idriss fait cette découverte après la rupture des bornes.

## 2. Les ordres de départ · Jouable

Jouer les échanges des héros envoyés sur la route, dans l’ordre du tableau. Si tous restent au palais, passer à la préparation.

| Recrue | Réplique | Réponse de Kaïran |
|---|---|---|
| **Zahir** | « Je prends le virage. Couvrez-le. » | « Il a dit deux phrases. Il doit vous apprécier. » |
| **Nayla** | « Je vais voir ce qu’il y a après le virage. » | « Revenez me le raconter. C’est la partie que j’aime. » |
| **Idriss** | « Puis-je m’arrêter si je trouve quelque chose ? » | « Non. Maréchal, dites-lui non. » |

## 3. Avant une vague · Jouable

| Situation | Zahir | Nayla | Idriss |
|---|---|---|---|
| **Déployer** | « En route. » | « Enfin. » | « Jusqu’où, exactement ? » |
| **Rester au palais** | « Je tiens la porte. » | « Je déteste cette porte. » | « Je serai aux fondations. » |
| **PV bas, déployé quand même** | « Ça ira. Une vague. » | « Si je tombe, c’est votre tour qui était mal placée. » | « Êtes-vous sûr de vouloir le savoir ainsi ? » |

## 4. Pendant une vague · Jouable

| Déclencheur | Qui | Réplique |
|---|---|---|
| Premier Sapeur | Zahir | « Celui-là ne regarde que les tours. Abattez-le d’abord. » |
| Premier Chevalier noir | Idriss | « Flèches, carreaux, boulets, tout rebondit. Et la magie, quelqu’un a essayé ? » |
| Première tour perdue | Zahir | « Virage découvert. On recule d’un poste. » |
| Palais touché pour la première fois | Kaïran | « Cette façade avait quatre cents ans. Elle ne les faisait pas. » |
| Palais sous un tiers de ses PV | Kaïran | « Fermez les volets. Cela ne sert à rien, mais fermez-les. » |
| Nayla, déployée, passe le dernier virage | Nayla | « Plus de tour derrière. Maintenant, c’est intéressant. » |

## 5. La recrue tombe · Jouable

`[geste]` *Deux porteurs, une civière. Le terrain gagné est perdu.*

| Recrue | Au bilan | À son retour |
|---|---|---|
| **Zahir** | **Nayla** — Il a demandé si le virage tenait. Je lui ai menti. | « Le virage n’a pas tenu. » |
| **Nayla** | **Zahir** — Elle est vivante. Elle se plaint du brancard. | « Trois vagues allongée. Qui a rangé mes sabres ? » |
| **Idriss** | **Kaïran** — Il prend des notes. Quelqu’un lui a donné de quoi écrire. | « J’ai manqué quelque chose ? » |

« Trois vagues » vaut pour Normal. Le texte doit suivre la durée réelle.

---

## 6. Les bilans · Jouable

### Après la vague 1

> **Kaïran** — Le chariot sans roue ?
>
> **Zahir** — On l’a laissé. Les cavaliers ont fait monter les familles en selle.
>
> **Kaïran** — Ils sont rentrés à pied ?
>
> **Zahir** — Le dernier vient de passer la porte.

### Après la vague 3 — Les fondations

> **Idriss** — Il y a une pierre sous la salle du trône. Vous le saviez ?
>
> **Kaïran** — C’est un palais. Il y a des pierres partout.
>
> **Idriss** — Celle-ci est gravée. Et c’est vers elle qu’ils creusent.
>
> **Kaïran** — À six ans, j’y ai posé la main. Mon père m’a fait jurer de la défendre.
>
> **Idriss** — Il vous a dit ce qu’elle gardait ?
>
> **Kaïran** — Il m’a dit où poser la main.

### Après la vague 5 — Le prisonnier

*Près des fondations. Un orc blessé, assis contre le mur.*

> **Zahir** — Gardez-le en vie. Il cherchait à entrer sous le palais. Je veux savoir qui l’envoie.

`[geste]` *Un garde lui lie les poignets. Sous la corde, une marque sombre.*

> **Le garde** — Une brûlure. Il saigne sous le nœud.
>
> **Zahir** — Serre moins.
>
> **Nayla** — Regarde ses yeux. Il ne nous surveille pas.
>
> **Zahir** — Il compte les issues.
>
> **Nayla** — Non. Il regarde les maisons.

Cette scène a lieu au plus tard au bilan qui précède la fermeture de la brèche, même si la mission finit plus tôt.

### Après la vague 7

> **Kaïran** — Il a parlé, votre prisonnier ?
>
> **Zahir** — Il a demandé si le dernier chariot était rentré.
>
> **Kaïran** — Dans notre langue ?
>
> **Zahir** — Oui. Je lui ai demandé comment il savait pour la roue.
>
> **Kaïran** — Et ?
>
> **Zahir** — Il ne savait rien pour la roue.

### Après la vague 9 — Le chevalier

> **Nayla** — Tiens. Ceux-là marchent au pas. Depuis quand les monstres savent-ils défiler ?
>
> **Zahir** — Où ?
>
> **Nayla** — Derrière la brèche.
>
> **Zahir** — Combien ?
>
> **Nayla** — Je regardais celui de devant. Il porte les armes de la vieille garde. Celle de la fresque.
>
> **Kaïran** — La garde du roi est morte depuis des siècles.
>
> **Nayla** — Va le lui dire.

---

## 7. Vague 10 — Le Briseur de remparts · Jouable en version courte

Au départ, le Briseur ordonne de laisser passer le chariot. Le premier tir sur une structure déclenche la réplique de Zahir s’il est disponible. Au bilan, si le palais tient, le garde qui voyageait sur le chariot raconte la sommation entendue avant les tirs. Le silence dure deux secondes. Le lieutenant vaincu ou rappelé a sa réplique propre. À la fermeture, le garde interroge Kaïran sur les deux ordres et reconnaît le sceau sur l’écu. Le chariot reste hors champ.

**Mise en scène longue à venir**

*Un chariot de blessés barre la route. Le chevalier lève la main. Sa colonne s’arrête.*

> **Le Briseur** — Laissez-les passer.

`[geste]` *La dernière roue quitte la route. Il baisse la main. La tour qui couvrait le chariot s’effondre.*

> **Nayla** — Il a attendu.
>
> **Zahir** — Il a visé la tour. Pas le chariot.

*Sous les murs.*

> **Le Briseur** — Je viens pour la pierre. Donnez-la, et personne d’autre ne mourra ici ce soir.
>
> **Kaïran** — Vous portez l’armure d’une garde disparue. Au nom de qui parlez-vous ?
>
> **Le Briseur** — Demandez à votre maison pourquoi elle a rappelé ses cavaliers.

`[geste]` *Kaïran ouvre la bouche. Il ne répond pas. Laisser deux secondes sans texte ni musique.*

| Déclencheur | Qui | Réplique |
|---|---|---|
| Le Briseur atteint une tour | Zahir | « Il connaît nos postes. Tous. » |
| Il est vaincu | Le Briseur | « Relevez les miens d’abord. » |
| Il est encore debout en fin de vague | Le Briseur | « Vous avez encore vos murs. Nous n’avions pas ça. » |

### Après la vague 10 — Les deux ordres

> **Kaïran** — J’ai fait ouvrir les archives. Deux ordres. Le même sceau, la même main.
>
> **Kaïran** — Le premier envoie nos cavaliers aux derniers chariots. Le second les rappelle à nos puits.
>
> **Nayla** — Et le mot pour prévenir les chariots ?
>
> **Kaïran** — Il n’y est pas.
>
> **Nayla** — Il s’est perdu, ou il n’est pas parti ?
>
> **Kaïran** — Je cherche encore.

### Fin historique du client à recrue unique

À afficher avec `MISSION_ACCOMPLIE` tant que le scellement n’existe pas :

> **Zahir** — Ils se replient.
>
> **Kaïran** — Dix assauts. Le palais est debout, à quelques fenêtres près.
>
> **Idriss** — La brèche est toujours ouverte.
>
> **Kaïran** — Laissez-moi une minute, Idriss. Une seule.

---

## 8. Le seuil — Le Dragon solaire · Jouable en version courte

En escouade, le Dragon annonce le souffle et la première rupture. Avant la vague 10, l’éclaireur rapporte la sommation et reconnaît le sceau sur l’étendard. À la vague 10, il figure sur l’écu du Briseur. Le garde et Kaïran assurent le dialogue si les combattants sont blessés. Les gestes et dialogues ci-dessous décrivent la version longue à venir.

Si la brèche reste ouverte au bilan 10, remplacer la victoire historique par l’évacuation.

> **Le garde** — Une autre colonne sur la route, Monseigneur. Nos portes ne tiendront plus.
>
> **Kaïran** — Ouvrez les puits du sud. Faites sortir les familles par les galeries.

*Il attend devant la brèche. Il ne parle pas.*

> **Kaïran** — Je connais cette silhouette. Elle est gravée au-dessus de ma porte.
>
> **Zahir** — Votre porte nous crache du feu.
>
> **Kaïran** — Il est censé nous garder.

`[geste]` *Des soldats du Briseur sortent de la brèche. Le Dragon se détourne de la recrue et leur barre la route. Les bornes luisent. Il est ramené au seuil d’un coup. Le premier rang passe devant lui.*

| Recrue | Réplique |
|---|---|
| **Zahir** | « Il voulait les arrêter. » |
| **Nayla** | « Il nous a tourné le dos. Pour eux. » |
| **Idriss** | « Qu’est-ce qui vient de le tirer en arrière ? » |

| Déclencheur | Qui | Réplique |
|---|---|---|
| La recrue approche d’une borne | Idriss, du palais ou sur place | « Les bornes. Il ne nous attaque que si on les touche. » |
| Première borne brisée | Zahir | « Une. » |
| Dernière borne brisée | Nayla | « Il ne bouge plus. » |

## 9. La fermeture · Jouable en version courte

*La dernière borne cède. Sous le palais, la pierre gravée s’éclaire et la brèche se referme aussitôt. Le bruit s’arrête d’un coup.*

La fermeture suit la rupture de la dernière borne, sans autre action du joueur. C’est la pierre du palais qui referme le passage : voilà pourquoi l’ennemi la voulait.

*Le Dragon est debout. Il n’attaque pas. Idriss examine un éclat de borne.*

> **Idriss** — Cette empreinte. Où l’ai-je vue ?
>
> **Nayla** — Sur l’écu du chevalier.

`[geste]` *Le Dragon tourne la tête vers la route du palais. Il cherche quelqu’un.*

> **Le Dragon solaire** — Il portait ce sceau quand il escortait les chariots.

`[geste]` *Il part vers le vieux temple. Un officier lui fait signe de les suivre. Il ne se retourne pas.*

## 10. La corde vide · Jouable en version courte

*Au palais, au même instant.*

> **Kaïran** — C’est fini ?

`[geste]` *Près des fondations. Le garde tient une corde. La boucle est encore nouée. Il n’y a plus personne dedans.*

> **Le garde** — Je le tenais. Je n’ai pas lâché.
>
> **Zahir** — Fouillez les abords. Les caves aussi.
>
> **Zahir** — Idriss. La fermeture a pu le renvoyer quelque part ?
>
> **Idriss** — Qu’as-tu vu sur lui ? N’importe quoi.
>
> **Le garde** — Rien. Sa brûlure, sous la corde.
>
> **Idriss** — Tu as déjà vu une brûlure aussi nette ?
>
> **Le garde** — Non.

*Plus tard. Idriss est à genoux devant la pierre du palais.*

> **Idriss** — J’avais mal lu. Je cherchais « fermer ». C’est écrit « rappeler ».
>
> **Zahir** — Rappeler où ?
>
> **Idriss** — Je ne sais pas encore.
>
> **Nayla** — Donc on a rendu un prisonnier.
>
> **Kaïran** — À quelqu’un qui l’attendait.

*Relevé des inscriptions obtenu. Bannière de Solkar.*

---

## 11. Variantes

### La brèche est fermée avant la vague 10 · Jouable en version courte

Le Briseur n’est pas sorti. Un éclaireur rapporte sa sommation au dernier bilan :

> **L’éclaireur** — Un chevalier, devant la brèche. Il m’a laissé repartir avec un message pour vous.
>
> **Kaïran** — Un ultimatum. J’en reçois de très beaux.
>
> **L’éclaireur** — « Demandez à votre maison pourquoi elle a rappelé ses cavaliers. »

`[geste]` *Même silence que dans la scène complète.*

Dans la scène 8, un porte-étendard remplace les soldats du Briseur devant le Dragon. Dans la scène 9, Nayla répond : « Sur l’étendard. » La scène des deux ordres se joue avant la fermeture.

### Un héros est blessé ou en route

- Une réplique de bilan attribuée à un héros indisponible passe à un autre, selon sa voix. Ne pas garder le texte de Nayla dans la bouche de Zahir.
- Idriss peut parler depuis l’infirmerie dans les scènes 9 et 10. Un garde lui apporte l’éclat.
- Zahir commande toujours la garde du prisonnier. S’il est blessé, il donne l’ordre depuis sa civière.

### Le palais tombe · Jouable

> **Kaïran** — Sortez les blessés d’abord. Le registre ensuite. Moi, on verra.

---

### Dernier échange des deux fins victorieuses

Le garde tient encore la corde. Après le mot « rappeler », Kaïran revient à la question du prisonnier.

> **Kaïran** — Garde. Quand il a demandé des nouvelles du dernier chariot…
>
> **Le garde** — Oui, Monseigneur ?
>
> **Kaïran** — De quel chariot parlait-il ?

## Ce que cette mission prépare

| Détail à Solkar | Où il revient |
|---|---|
| L’orc regarde les maisons | Sur l’île : « J’ai vu vos maisons en descendant. J’ai continué. » |
| La marque prise pour une brûlure | Conseil de La Fourche, puis premier convoi libéré |
| Le mot absent des archives | Akagane : Solkar a retenu le messager |
| Le Briseur laisse passer le chariot | Il compte les chariots jusqu’au dernier |
| « Ajoutez leurs noms au registre » | Dernière scène : « Vous êtes combien ? » |
| Le silence de Kaïran | Il demandera de différer la publication de la preuve |

## À prévoir côté jeu

- **Portraits.** Seuls les quatre souverains en ont. Zahir, Nayla, Idriss et le Briseur doivent au moins afficher leur nom et leur sprite.
- **Conseil à plusieurs voix.** `ConseilSolkar.gd` passe toujours le nom de Kaïran. Chaque réplique doit porter son locuteur et son portrait.
- **Déclencheurs.** Chaque réplique de vague a besoin d’un identifiant et d’un état « déjà jouée », conservés avec la partie.
