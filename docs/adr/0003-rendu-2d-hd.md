# ADR 0003 — Pixel art en 2.5D pour les combats

- **Statut** : Accepté, sous réserve de la fluidité en export web
- **Date** : 2027-01-01
- **Décideur** : Kim

## Contexte

- Kim fixe le passage au pixel art en 2.5D comme priorité, avant le mode histoire, et vise d'abord le grand écran.
- Le combat Godot est aujourd'hui une vue 2D de dessus, reprise du client web. Elle n'a ni relief, ni ombres portées, ni lumière.
- Le passage au pixel art en 2.5D change la projection et la chaîne de rendu. `AGENTS.md` demande un ADR validé pour ce cas.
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
3. Le serveur reste seul juge. La vue lit les mêmes ticks et les mêmes DTO que la vue actuelle. `CadreHd` est la seule conversion entre case, relief et pointeur pour le rendu pixel art en 2.5D.
4. Le décor part des motifs originaux exportés du client web. Les sprites peuvent être retravaillés si l'ensemble reste cohérent.
5. À Solkar, la survie se joue en plein jour. Le crépuscule est réservé aux scènes du mode histoire (choix de Kim sur la scène témoin).
6. La vue actuelle reste en service jusqu'à ce que le rendu pixel art en 2.5D couvre un mode entier, puis elle est retirée pour ce mode.

## Conséquences

**Positives**
- Les sprites, les animations des héros et les contrats du serveur sont réutilisés.
- Les mêmes lumières serviront aux scènes du mode histoire.

**Négatives**
- Les effets dessinés pour la vue 2D sont à refaire dans la scène en relief.
- Chaque carte demande un décor découpé et un réglage de lumière.

## Mesures

Scène `TemoinHd.tscn` sur le Mac de Kim, en application de bureau, plein écran et sans limite d'images, le 2027-01-01 :

| Plan et lumière | Moyenne | Au pire |
|---|---|---|
| Large, jour | 92 images/s | 66 images/s |
| Large, crépuscule | 92 images/s | 73 images/s |
| Proche, jour | 96 images/s | 78 images/s |

- L'objectif de 60 images/s est tenu sans limite d'images. Le plan proche au crépuscule est à refaire, car la fenêtre avait perdu le focus.
- Avec la synchronisation de l'écran, seul le plan large de jour a été mesuré. Sa pire image dure 24 ms, donc une saccade isolée reste possible.
- L'export web s'affiche comme l'application de bureau dans Chromium, sans erreur. Mesures ci-dessous.

Seconde série le même jour, en plein écran sur un Mac M4, avant l'ajout des attaques propres à chaque ennemi :

| Carte | Application, sans limite | Pire image | Chrome, limité à 60 | Pire image |
|---|---|---|---|---|
| Solkar | 85 à 95 images/s | 16,5 ms | 60 images/s | 117 ms, une seule fois |
| Printemps | 87 images/s | 19 ms | 60 images/s | 19 ms |
| La Fourche | 80 images/s | 21 ms | 60 images/s | 19 ms |

- Chaque mesure est courte et n'a été faite qu'une fois. L'automne et le téléphone n'ont pas été mesurés.
- L'objectif est donc tenu dans le navigateur sur cet ordinateur. La saccade de 117 ms à Solkar reste à expliquer.

Contrôle du 1er janvier 2027 après l’intégration des attaques, en 1920 × 1080 sur Mac M4, vague 10 de jour en plan large. Le témoin ignore les 30 premières images et mesure le temps entre deux mises à jour du jeu.

- Avant la correction des jauges, Chrome sans fenêtre donne 16,67 ms par image en automne et 16,67 puis 16,68 ms à Solkar. La pire image à Solkar dure 20,49 ms. Ces deux passages ne reproduisent pas les 117 ms et ne permettent pas d’en identifier la cause. Le téléphone reste à mesurer.
- Dans l’application sans synchronisation verticale, Solkar donne 7,79 ms en moyenne, 10,61 ms au 95ᵉ centile et un pic à 40,31 ms.
- En automne, deux lectures successives sans synchronisation verticale donnent 9,30 ms puis 9,27 ms en moyenne avant et après correction. Le 95ᵉ centile passe de 12,91 à 12,50 ms et le maximum de 16,14 à 18,07 ms. Une lecture par version ne suffit pas pour attribuer ces écarts au changement.
- Les captures d’automne en 844 × 390 et 1920 × 1080 montrent la jauge du Seigneur écarlate entière en haut du plan proche au crépuscule. La marge de deux pixels logiques reprend celle de `drawEnemyHpBar` du client web. Le portrait et le paysage très large et court restent à contrôler pour ce cas.

Ajout de la météo en relief et de la vie du décor, mesuré le 1er janvier 2027 en rendu logiciel (sans carte graphique), même scène avant et après. Ces durées ne valent que par comparaison, la mesure sur une vraie carte graphique reste à faire.

| Scène | Appels de rendu avant | Après | Durée d’une image avant | Après |
|---|---|---|---|---|
| Printemps, crue | 896 | 337 | 99 ms | 111 ms |
| Automne, boue et brume | 1721 | 167 | 103 ms | 117 ms |
| Solkar, calme | 156 | 164 | 99 ms | 100 ms |
| La Fourche, calme | 186 | 194 | 99 ms | 107 ms |
