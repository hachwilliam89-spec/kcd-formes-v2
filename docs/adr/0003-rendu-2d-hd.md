# ADR 0003 : combat en 2D HD, sprites pixel art dans un décor en relief

- **Statut** : Accepté, sous réserve de la mesure de fluidité
- **Date** : 2027-01-01
- **Décideur** : Kim

## Contexte

- Kim fixe la refonte graphique en 2D HD comme priorité, avant le mode histoire, et vise d'abord le grand écran.
- Le combat Godot est aujourd'hui une vue 2D de dessus, reprise du client web. Elle n'a ni relief, ni ombres portées, ni lumière.
- La 2D HD change la projection et la chaîne de rendu. `AGENTS.md` demande un ADR validé pour ce cas.
- L'export web de Godot impose le rendu Compatibility. Ce rendu n'a [ni flou de profondeur, ni brouillard volumétrique](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html).

## Options étudiées

| Option | Pour | Contre |
|---|---|---|
| A. Garder la vue 2D et y peindre ombres et lumières | Aucun changement de projection | Pas de vrai relief, chaque ombre est à dessiner à la main |
| **B. Décor 3D, sprites debout, rendu Compatibility** | Relief et ombres réels, sprites et données conservés, un seul rendu pour le web et l'ordinateur | Flou et brume à écrire soi-même |
| C. Décor 3D avec le rendu Forward+ | Flou et brume fournis par le moteur | Indisponible sur le web, donc deux rendus à régler et à tester |

## Décision

1. Option B. Le plateau devient un relief 3D, vu par une caméra fixe inclinée à 50°. Les tours, ennemis, héros et châteaux restent des sprites pixel art, posés debout.
2. Le flou de maquette, les rais de lumière et l'étalonnage viennent d'un nuanceur d'écran. Il ne floute que les bords hors du plateau.
3. Le serveur reste seul juge. La vue lit les mêmes ticks et les mêmes DTO que la vue actuelle. `CadreHd` est la seule conversion entre case, relief et pointeur en 2D HD.
4. Le décor part des motifs originaux exportés du client web. Les sprites peuvent être retravaillés si l'ensemble reste cohérent.
5. À Solkar, la survie se joue en plein jour. Le crépuscule est réservé aux scènes du mode histoire (choix de Kim sur la scène témoin).
6. La vue actuelle reste en service jusqu'à ce que la 2D HD couvre un mode entier, puis elle est retirée pour ce mode.

## Conséquences

**Positives**
- Les sprites, les animations des héros et les contrats du serveur sont réutilisés.
- Les mêmes lumières serviront aux scènes du mode histoire.

**Négatives**
- Les effets dessinés pour la vue 2D sont à refaire dans la scène en relief.
- Chaque carte demande un décor découpé et un réglage de lumière.

**À mesurer**
- 60 images par seconde sur le Mac de Kim avec `TemoinHd.tscn`. La scène n'a tourné que sur un rendu logiciel, sans carte graphique.
- Le même essai en export web.
