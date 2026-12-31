# War Seasons — Document de game design

> Document vivant : à mettre à jour à chaque décision de gameplay qui change ou affine ce qui suit. Versionné avec le code (git), pas un artefact figé.

Dernière mise à jour : 2026-10-09 (portage mobile : client de jeu unique Godot, voir ADR 0001)

## 1. Vision et piliers

- **Parties courtes** : pas de grind, une session se joue en quelques minutes.
- **Survie** : la difficulté monte sans fin, pas de "victoire" figée — l'objectif est d'aller le plus loin possible.
- **Règles Histoire**. Le mur et la baliste deviennent disponibles dès la préparation des vagues 6 et 10, quel que soit le record du compte. Aucun bonus de palier. Le démon de givre et le boss de Survie sont exclus des vagues de Solkar et de leurs aperçus.
- **Campagne de Solkar**. Dès la première vague, de zéro à trois héros peuvent sortir. Avant chaque vague, chacun peut avancer de dix cases au maximum, tenir sa position acquise ou rentrer au palais. Le rappel abandonne le terrain sans rendre de PV. Une sortie survécue, même en tenant, conserve les PV et rapporte 1 XP au héros. Une chute conserve l’XP acquise, annule le gain de la vague et impose une vague complète au palais en Facile, trois en Normal. Le héros revient ensuite avec tous ses PV. La destruction du palais entraîne la défaite. La victoire exige de fermer la brèche au plus tard à la vague 10. Les anciens clients à recrue unique gardent leur objectif de survie.
- **Marche de l’escouade**. Les héros frappent en avançant. Une attaque déjà engagée peut se terminer jusqu’à une case et demie après le croisement. Les troupes continuent vers le palais, même devant un héros qui tient sa position. Les murs et le séisme de l’Éclipse conservent leurs effets.
- **Duels**. Chaque Chevalier noir et le Briseur peuvent engager une seule fois un héros au contact. Seuls les deux adversaires s’arrêtent, au maximum 25 ticks (3 s) pour le chevalier ou 41 ticks (4,92 s) pour le Briseur. Les autres poursuivent leur route et peuvent frapper le duelliste. Une chute ou la prise en charge d’une borne libère le passage.
- **Or du duché**. Les éliminations de l’escouade, y compris par l’Éclipse, rapportent au bilan la même prime que celles d’une tour. L’XP reste liée à la survie. Le rappel ne donne aucune prime.
- **Dragon solaire**. Le Gardien reste à la brèche. Avancer engage une attaque à portée de la borne, située à 1,5 case de l’entrée sur la route. Tenir seul n’engage rien. Quand un allié avance, un défenseur qui tient au seuil attire le souffle en priorité. À égalité, l’ordre est Zahir, Nayla, Idriss. Le Dragon annonce sa cible, puis frappe 12 ticks plus tard pour 5 PV en Facile ou 10 en Normal. Il garde sa cible même si elle tombe avant le souffle.
- **Trait solaire**. Un tick après le souffle, le Dragon vise le héros vivant le plus éloigné parmi ceux qui se trouvent à plus de 2,15 cases et jusqu’à 6 cases de la brèche, le long de la route. Dix ticks après la visée, le trait frappe cette cible pour 7 PV en Facile ou 14 en Normal. Il ne change pas de cible si elle tombe. La garde ne détourne pas ce tir. Un héros isolé à distance peut subir les deux attaques avant l’ouverture.
- **Cuirasse de sable**. Au bilan d’une sortie en escouade, Zahir vivant récupère la moitié des PV effectivement perdus en ripostes pendant cette vague, arrondie à l’entier inférieur et plafonnée à 8 PV. Les dégâts du Dragon, les pertes antérieures et les coups absorbés par le bouclier sont exclus. Aucune récupération au palais par ce mécanisme.
- **Bornes**. Au 24e tick après l’alerte, un assaillant vivant à portée frappe, en priorité un autre héros que la cible. Un héros seul peut encaisser et frapper. Une seule ouverture par vague. Le héros qui frappe maintient la borne et laisse les renforts aux autres héros et aux tours jusqu’au bilan. Les dégâts sur les deux bornes persistent, à raison de deux frappes par borne.
- **Fermeture**. Au quatrième coup, la pierre du palais rappelle les ennemis présents et interrompt les arrivées. Aucun or ni mort pour les rappelés. Le Dragon est libéré. Une chute du palais au même tick prime. En escouade, la brèche encore ouverte au bilan 10 entraîne une défaite même si le palais tient.
- **Briseur de remparts**. Si la brèche tient, le lieutenant ouvre la vague 10 de Solkar. L’escorte démarre cinq ticks après lui. Après un éventuel duel, il reprend sa charge, s’arrête aux murs et inflige 30 dégâts au palais s’il l’atteint. Il frappe la structure la plus proche à six cases au maximum aux ticks 11 et 22, puis tous les 33 ticks. Chaque tir inflige 70 dégâts. Une tour d’archers neuve conserve 10 PV après deux coups. La fermeture rappelle aussi le Briseur encore en route. Le vaincre ne ferme pas la brèche.
- **Paliers individuels provisoires**. Recrue, Rare, Légendaire et Divin à 0, 3, 6 et 9 XP. Zahir et Idriss infligent respectivement 72, 84, 96 puis 108 dégâts par frappe selon leur grade. Nayla porte deux coups de moitié et esquive une riposte sur deux. Une riposte au contact coûte 4, 3, 2 puis 1 PV à Zahir et un PV de plus aux deux autres. Idriss vise en priorité les armures enchantées à portée (2,8 cases). Sa magie traverse celle du Chevalier noir.
- **Difficulté de Solkar**. Facile conserve les dix vagues originales. Normal, sélectionné par défaut, conserve les mêmes types, positions et délais de départ à tirage égal. Les PV ennemis augmentent de 2 % à la vague 6, 4 % à la 7, 6 % à la 8, 8 % à la 9 et 10 % à la 10 par rapport à Facile. Seul le Briseur reçoit 20 % au lieu de 10 % à la vague 10. Il passe ainsi de 2 054 PV en Facile à 2 465 PV en Normal. Ses dégâts et sa cadence restent identiques. L’XP reste identique.
- **Formation**. Deux héros vivants sont proches jusqu’à trois cases le long de la route. Zahir réduit de 1 PV une riposte contre un allié proche toutes les 16 unités de simulation si la cible est à son contact. Chaque duo utilise le grade le plus bas.
- **Rare, puis Légendaire**. Sur un ennemi retenu par Zahir, Nayla gagne 30 %, puis 45 % de dégâts physiques. Idriss enchante chaque lame de Nayla pour 12, puis 18 dégâts magiques, même contre le Chevalier noir. Il confère à Zahir un bouclier de 3, puis 4 PV, renouvelé sans cumul tous les 80 ticks. La séparation dissipe le bouclier.
- **Divin**. Une fois par vague, les trois héros divins à portée les uns des autres chargent l’Éclipse solaire. Douze ticks avec un ennemi sur la route à trois cases ou moins de Zahir suffisent. La séparation annule la charge. Le séisme immobilise les ennemis présents dans cette zone. Trois ticks plus tard, le soleil d’Idriss inflige 108 dégâts à chaque cible. Après trois autres ticks, Nayla traverse les survivants et inflige 108 dégâts par cible. Les nouveaux arrivants échappent au sort. Une chute ou une séparation interrompt la suite et libère les ennemis. Sur dix vagues, les trois héros doivent avoir survécu à neuf sorties chacun pour lancer l’Éclipse.
- **Compétitif** : comparer ses performances aux autres joueurs (classement, défi, puis duel direct).

Toute décision de gameplay ci-dessous doit rester cohérente avec ces trois piliers. En cas de doute sur une future fonctionnalité, se demander si elle raccourcit/allonge une partie, renforce/casse la survie infinie, ou ajoute/retire de la comparaison entre joueurs.

## 2. Mode solo

- Boucle infinie : les vagues s'enchaînent sans fin, avec une difficulté croissante (réutilise `WaveFactory` existant).
- Pas de condition de victoire fixe. La partie se termine quand le château tombe (`Castle.isDestroyed()`).
- **Score = numéro de la vague la plus loin atteinte.**
- Économie **par partie** : or de départ fixe identique à chaque run (250), aucun report de l'or restant d'une partie à l'autre (équité, évite le pay-to-win et la dérive de difficulté). Valeur remontée de 100 à 250 après retour d'expérience : 100 ne permettait de poser qu'1-2 tours d'entrée de gamme, ce qui rendait les premières vagues trop punitives.
- **Progression de compte (meta)**, séparée de l'économie de run : déblocages (nouvelles tours, cosmétiques) liés aux meilleurs scores atteints, jamais à l'or accumulé en partie. Ces deux économies (run vs compte) doivent rester des concepts distincts dans le code, pour ne jamais avoir à faire de migration si l'une évolue indépendamment de l'autre.

### 2.1 Roster d'ennemis solo

- **Goblin** : chair à canon, toujours présent dès la vague 1.
- **Orc**, **Troll** : ennemis "élite", débloqués à partir d'un seuil de vague (voir 2.2). Le Troll porte en plus un rayon de démolition d'appoint (`Ray` 1/tick, portée 2,5) : en défilant, il grignote la tour la plus proche — pression diffuse qui s'ajoute aux vecteurs dédiés (Sapeur, Démon de givre, Boss).
Chaque troupe ordinaire a huit variantes visuelles. Quatre armes se combinent avec deux coiffes. Une même unité garde son équipement, y compris en multijoueur. La frappe suit la pointe de l’arme, les pics de roche soulèvent le sol par vagues et trois cristaux de givre décrivent des arcs depuis la paume. Le serveur reste seul à décider des cibles et des dégâts. Les boss gardent leur apparence unique.

- **Chevalier noir (Dark Knight)** : élite lourde et rapide, unité régulière du mix depuis la vague 6 (voir le calendrier en 2.2 — anciennement un burst tous les 5 vagues), toujours absente des vagues à Boss. **Armure enchantée** (`magicArmor`) : parmi les tours, seuls les Mages le blessent. En Histoire, Idriss peut aussi le blesser au contact. Les tours physiques le **ciblent et tirent quand même — tout ricoche** (dégâts 0, éclats de Catapulte compris) : il fait office de **leurre**, aspirant la cadence de la défense pendant que la piétaille défile derrière lui. Double punition pour un build sans Mage : il fuit ET gaspille vos tirs. Seule la priorité perce-blindage de la Baliste l'évite (choisir délibérément une cible invulnérable serait absurde — en ciblage « plus proche » normal, elle se fait leurrer comme les autres). Contre les murs, il frappe **×3 façon Sapeur** (`wallDamage` 12) : un défonceur de portes qu'on ne peut dissoudre qu'à la magie pendant qu'il cogne. Un cercle violet sous ses pieds permet de reconnaître les huit variantes. Le chevalier porte ou non un heaume et manie une épée, une hache, une masse ou une lance. Le client choisit cette apparence à partir de l’identifiant aléatoire du serveur. Elle reste identique pour les deux joueurs et ne change ni les dégâts ni la portée. La commande `node scripts/bestiaire.mjs` régénère les planches et les points d’impact de chaque arme.
- **Sapeur** : dévie du chemin pour foncer sur la tour la plus proche et la détruire à coups de dégâts de siège (la case redevient constructible) ; s'il survit à sa cible, il enchaîne sur la tour suivante la plus proche, et ainsi de suite jusqu'à ce qu'il ne reste plus aucune tour sur la map — ce n'est qu'à ce moment-là qu'il reprend sa route vers le château. Débloqué dans le même mix "élite" qu'Orc/Troll. Dégâts de siège 12 → 8 : premier ajustement piloté par le harnais (voir 2.5) — à 12, le churn de tours détruites/rachetées étouffait l'économie et rendait le boss vague 10 inatteignable (mort médiane vague 7 tous builds confondus).
- **Démon de givre (`CHARIOT`)** : élite « tank » anti-tours (débloqué vague 5, max 4/vague, poids de tirage relevé — retour de partie : trop rare et trop fragile pour peser en première version). Il descend le couloir **sans jamais dévier ni s'arrêter** en **canalisant du givre** (rayon 3/tick, portée 3) sur la tour la plus proche — retarget permanent, il gèle ce qui passe à portée. **450 PV de base** : le blindage est son identité. Décision de design : le Sapeur ne doit pas être l'unique menace sur les tours (son contre une fois construit, plus rien n'usait la défense — partie gagnée d'avance, constaté en jeu). Trois vecteurs anti-tours, trois contres : Sapeur (se snipe avant contact), **Démon de givre** (massif → cible ×2 de la Baliste, ou s'encaisse en réparant), Boss (positionnement). À l'écran : sprite animé de démon, attaque en **dard de glace** (projectile) + **impact givré** à l'arrivée (plus de trait cyan). *(`CHARIOT` = identifiant interne conservé dans l'enum ; « chariot-baliste » était l'ancienne identité de l'unité.)*
- **Boss (`BOSS_WARLORD`, un gardien par saison)** : premier vrai boss du jeu, décliné visuellement selon la carte (voir 2.3).
- `goldReward` de chaque type calibré au fil de plusieurs passes d'équilibrage (dernier ajustement : +20 % sur tous les types, pour rendre la vague 10 atteignable sans la garantir) — c'est cette valeur qui sert aussi de "coût de menace" dans le système de budget décrit ci-dessous.

### 2.2 Génération des vagues : seed par partie + composition aléatoire encadrée

- Chaque partie reçoit un **seed** tiré une seule fois à sa création (`GameEntity.seed`). La composition d'une vague varie d'une partie à l'autre (seed différent), mais reste reproductible au sein d'une même partie (même seed + même numéro de vague => même résultat).
- **Calendrier d'apparition fixe** (décision de design, remplace les seuils jitterés) : une nouveauté par vague en début de partie — **Orc v2, Troll v3, Sapeur v4, Démon de givre v5, Chevalier noir v6**, premier Boss v10. La progression pédagogique (le joueur découvre une menace à la fois) prime sur la variation des premières vagues.
- **Minimums garantis croissants** par type : Sapeur +1 toutes les 2 vagues (la pression de siège monte le plus vite), Orc +1/3, Troll +1/4, Démon de givre +1/5, Chevalier noir +1/6 — croissance sur la vague *effective* (deux pentes, demi-vitesse après la v12), plafonds prioritaires (Sapeurs progressif, Démons de givre 4). Le Chevalier noir est désormais une unité régulière du mix (plus un burst tous les 5 vagues), toujours absent des vagues à Boss.
- Le **budget de menace** = coût des minimums garantis × 1,25 : la marge de 25 % est distribuée aléatoirement entre les types débloqués (poids : Orc courant, Sapeur/Démon de givre modérés, Troll rare, Chevalier noir exceptionnel) — les vagues restent imprévisibles d'une partie à l'autre au-delà des planchers.
- La cadence d'apparition (intervalle entre deux ennemis) est également jitterée plutôt que strictement métronomique.
- **Courbes à deux pentes après la vague 12** (PV *et* budget de menace) : PV ×1,16/vague puis ×1,08 ; budget élite à demi-vitesse au-delà de la cassure. Décision issue du scénario boss du harnais, en deux temps : (1) à 1,16 partout, les PV (×8 à la v15, ×17 à la v20) écrasaient toute défense aux moyens linéaires ; (2) la pente douce des PV seule n'a RIEN changé (mort médiane v15 inchangée) — le vrai tueur était le **nombre de Sapeurs** (+1/vague sans fin, ~9/vague dès la v15, churn de tours inreconstructible). Les deux courbes cassées ensemble rendent les vagues profondes (et le double-boss v20) atteignables au skill, sans toucher au early game validé (v1-12). Le plafond de Sapeurs est **progressif** (5 jusqu'à la v12, puis +1 toutes les 4 vagues : v20 → 7, v30 → 9) : un plafond figé à 5 tuait la tension — une fois abattus, plus rien ne menaçait les tours, victoire quasi assurée (retour de partie réelle).
- **L'ordre de spawn est mélangé globalement** (hors boss, qui ouvre toujours sa vague) : sans ça, les segments sortaient en blocs — tous les Goblins d'abord, morts avant d'avoir servi, puis les élites face à des tours rechargées. Mélangés, les Goblins font écran au milieu des vraies menaces et absorbent des tirs utiles. Reproductible par seed.
- **Implémentation en pattern Composite** (`WaveSegment` et ses implémentations `EnemyBurst`, `SequentialSegments`, `ThreatBudgetMix`, `WeightedChoice`) : permet de faire évoluer la composition des vagues sans toucher à `WaveFactory`. `WeightedChoice` reste disponible mais non branché : le premier boss (2.3) utilise une cadence fixe (`EnemyBurst` toutes les 10 vagues, même logique que le Chevalier noir) plutôt qu'un tirage probabiliste — `WeightedChoice` reste le point d'extension naturel si un futur boss doit apparaître de façon aléatoire plutôt qu'à cadence fixe.

### 2.3 Boss saisonniers (`BOSS_WARLORD`)

- **Cadence** : apparaît toutes les 10 vagues (`WaveFactory.BOSS_MILESTONE_INTERVAL`), avec l'escorte d'ennemis classiques générée normalement pour cette vague (Goblins + mix Orc/Troll/Sapeur) — jamais dans une vague dédiée au boss seul. Il **ouvre la vague** (premier spawn) : entrée immédiate, et l'escorte spawnée derrière le rattrape et traverse son aura de soin. Le Chevalier noir n'apparaît pas sur ces vagues-là (pas d'empilement de deux mini-boss).
- **Quatre apparences saisonnières (règles identiques)** :
  - **Printemps (`spring`)** — *Titan des Racines* : poing écrasant le sol, racines remontant vers la tour cible.
  - **Été / Désert (`desert`)** — *Dragon solaire* : souffle incandescent en cône depuis la gueule.
  - **Automne (`autumn`)** — *Seigneur écarlate* : hache projetant un croissant de feuilles.
  - **Hiver (`fourche`)** — *Veilleuse des glaces* : en lévitation, flocon de visée sur la tour puis chute d'une lance de glace.
- **PV** : très supérieurs aux autres types (900 de base), encore amplifiés par le scaling multiplicatif par vague déjà en place — à la vague 10, il dépasse largement les PV d'un Troll de la même vague.
- **Mécanique unique** : ne dévie jamais du chemin (contrairement au Sapeur) et avance toujours **pile au centre du couloir** (jamais en file décalée, contrairement aux autres ennemis) — sa zone de menace reste symétrique et prévisible. À la place, toutes les `abilityIntervalTicks` (40 ticks), il déclenche une pulsation sur place qui (1) soigne chaque ennemi proche dans `auraRadius` (3 cases) d'une fraction de ses PV max (`auraHealRatio`, 6 %), et (2) inflige `aoeDamage` (15) à chaque tour dans `aoeRadius` (3 cases — aligné sur l'aura : avec le couloir strict, les tours légales sont à 2 cases du chemin, un rayon de 2 ne touchait en pratique jamais rien depuis le centre) — potentiellement plusieurs tours en une seule pulsation — et l'**étourdit** `stunDurationTicks` (25 ticks) : la tour cesse de tirer (voile gris à l'écran). Entre les pulses, il canalise en marchant un **rayon continu** (`rayDamage`, 2/tick) sur la tour la plus proche dans le même rayon de menace — pression constante qui achève les tours déjà entamées. Vitesse 0.07 → 0.08 pour raccourcir d'autant la fenêtre où on peut le focaliser. Le boss est ainsi une **zone morte mobile** qui neutralise la défense sur son passage, pas un sac de PV : on le gère en l'encadrant à distance, pas en empilant du DPS au contact. L'étourdissement est un état de combat éphémère (simulation uniquement, jamais persisté sur la tour) ; deux boss qui pulsent la même tour rafraîchissent l'effet sans l'empiler.
- **Montée en puissance entre récurrences** : le nombre de boss augmente légèrement à chaque réapparition (1 puis 2 à partir de la 3ᵉ occurrence, vague 30) ; ses PV grimpent surtout via le scaling par vague déjà existant.
- **Implémentation** : `EnemyType.BOSS_WARLORD` porte les paramètres d'aura/AoE ; `WaveSimulationService.handleBossAbilityTick` exécute la pulsation (modélisé sur `handleSapperTick`, le même fichier) ; le frontend choisit la planche (`BOSS_WARLORD*.png`, 144 × 144, 12 colonnes) et la couleur/l'animation d'attaque selon `bossVariant(mapId)` (`boss.ts`, `SiegeFx.ts`). Les planches des boss sont dessinées à part et ne sont pas écrasées par `scripts/bestiaire.mjs` (`scripts/boss.mjs` porte uniquement leurs métadonnées et points de frappe).

### 2.35 Modes de ciblage des tours

- Chaque tour a un **mode de ciblage** choisi par le joueur (`TargetingMode`, persisté avec la map) : **Proche** (`CLOSEST`, défaut — maximise l'uptime), **Avancé** (`FIRST`, le plus près du château — arrête les fuyards), **Costaud** (`STRONGEST`, le plus de PV — focalise les élites qui traversent sous les tirs éparpillés). Gratuit et réversible à volonté hors combat : c'est un réglage tactique, pas un investissement.
- La **priorité perce-blindage de la Baliste** (voir 2.7) reste une surcouche : elle applique le mode choisi *parmi* les cibles massives d'abord, puis en repli sur le reste.
- UX : cliquer une tour la **sélectionne** (carte d'info : amélioration + choix du mode) au lieu de l'améliorer directement — un clic ne dépense plus d'or par surprise. Endpoint `POST /{gameId}/towers/{towerId}/targeting`.

### 2.4 Palier de bonus (toutes les 5 vagues)

- Tous les 5 paliers de vague (`Game.BONUS_MILESTONE_INTERVAL`), le lancement de la vague suivante est bloqué jusqu'à ce que le joueur choisisse un bonus parmi plusieurs options (`BonusType`) : injection d'or proportionnelle à la vague atteinte, réparation complète du château, ou réparation de toutes les tours endommagées.
- Choix unique par palier, sans effet automatique — le joueur garde la main sur la stratégie (or immédiat vs résilience défensive).
- Implémentation : `ChooseBonusUseCase` / `Game.chooseBonus`, drapeau `awaitingBonusChoice` persisté, modale de choix bloquante côté frontend.

### 2.5 Outillage d'équilibrage : harnais de simulation

- **`BalanceHarnessTest`** (`backend/src/test/.../balance/`) : joue des parties complètes (jusqu'à 40 vagues × 20 seeds) contre des setups de tours de référence pilotés par un bot d'achat simple, et imprime un rapport agrégé — vague de mort médiane/min/max, taux de survie aux vagues 10/20/30, tours perdues (dont sur vagues à boss), or final.
- **Règle de travail** : toute passe d'équilibrage (PV, goldReward, cadences, paramètres du boss...) se valide en lançant le harnais avant/après (`./mvnw test -Dtest=BalanceHarnessTest`) et en comparant les rapports — plus de tuning au ressenti seul.
- **Scénario boss dédié** (`bossImpactReport`) : le rapport général mesure mal le Warlord (trop peu de runs l'atteignent défendus). Ce scénario démarre avec un or enrichi (2000) et une défense "forteresse" installée d'emblée, puis mesure PAR VAGUE autour des paliers 10/20/30 les dégâts au château et les tours perdues — une vague à boss se compare à ses voisines directes. C'est le tableau de référence pour tout ajustement du boss.
- Ses assertions sont volontairement lâches (invariants insensibles au tuning, ex. « tout setup fait mieux que ne rien poser ») : les tests de comportement restent dans `WaveSimulationServiceTest` / `WaveFactoryTest`, découplés des constantes d'équilibrage (voir le test d'enchaînement du Sapeur, PV surdimensionnés via l'override).

### 2.6 Terrain : couloir strict (décision)

- **Décision** : le jeu est un tower defense à **couloir strict** en **tracé serpentin** (un « S » sur trois voies horizontales), pas un labyrinthe. Le chemin des ennemis est **fixe** pour toute la partie, défini par une liste de **waypoints** alignés deux à deux (le tracé réel = concaténation des segments droits qui les relient), calculé en ignorant les tours ; le couloir — chemin élargi d'une case de part et d'autre, là où circulent les files d'ennemis (`laneOffset` ±0.8) — est **inconstructible** (`CellOnPathException`). Le serpentin **allonge le temps d'exposition** des ennemis à la défense : un simple couloir horizontal sous-exploitait la carte.
- **Pourquoi** : l'ancien modèle implicite (A* qui contournait les tours, seul le blocage complet étant interdit) était un labyrinthe qui s'ignorait — on pouvait poser des tours dans le couloir dessiné et dévier les mobs hors de celui-ci, incohérence visuelle et stratégique. Le couloir strict colle au rendu existant, au style Bloons TD visé, et garde l'équilibrage maîtrisable (le harnais 2.5 suppose un chemin stable).
- **Exception assumée** : le Sapeur reste le seul ennemi autorisé à sortir du couloir (c'est sa mécanique, voir 2.1) — une exception lisible plutôt qu'une règle molle.
- **Implémentation** : les **waypoints** vivent dans `MapCatalog` côté backend, seule source de vérité ; les clients les reçoivent par `GET /api/v1/maps/{mapId}` (tracé, couloir, cases constructibles) et ne les recopient pas. `PathfindingService.findCorridorPath` relie les waypoints par des segments (A* ignorant les tours) et `corridorCells` = bande chemin ±1 ; rejet dans `PlaceTowerService` ; la simulation suit le chemin de couloir ; le frontend oriente murs / armes rotatives / effets selon le sens du flux (`pathDirectionAt`), et rend une **vraie route** (tuiles + virages arrondis) sur le tracé. `findPath`/`hasPath` (tours = murs) restent conservés comme point de réentrée si un mode labyrinthe voit le jour.

### 2.7 Mur-barrage (`WALL`) et identité de la Baliste

- **Mur-barrage** : structure passive posée **sur le couloir** (seule exception au couloir strict — règle inverse des tours : jamais en dehors). Il ne dévie jamais le chemin : les ennemis s'arrêtent devant (`WALL_STANDOFF`) et l'attaquent au contact jusqu'à destruction, puis reprennent leur route. Chaque type frappe à sa **propre valeur** (`EnemyType.wallDamage` : Goblin 1, Sapeur bloqué 2, Orc 3, Chevalier noir 4, Troll 8, Boss 10 — écarts volontairement marqués, la composition de la vague détermine la durée de vie du barrage : un mur qui tient trois vagues de piétaille tombe en une vague de Trolls). Tous les bloqués frappent simultanément : aucun blocage infini possible. Le Sapeur frappe **×3** contre les murs (son métier). Coût à la case (35 or — barrer le couloir complet = 3 cases ≈ une Mage) ; PV découplés du coût (`structureHp` 450, sinon 35 or ≈ 105 PV, cassés en 2 pulses de boss). **Plafond de 6 murs simultanés** (`PlaceTowerService.MAX_WALLS`) : constaté en partie réelle, paver le couloir en donjon (~40 murs) entassait toute la vague sous le feu de la défense entière — victoire garantie, or jamais dépensé (les tours protégées ne meurent plus), boucle dégénérée. Six murs = deux barrages complets : le chokepoint reste, le donjon disparaît, et le churn de tours (le vrai puits d'or du jeu) reprend son rôle. Débloqué **vague 6** : l'outil défensif de la crise des vagues 6-9, avant la Baliste (récompense du boss, vague 10). Réparable par le bonus TOWER_REPAIR, ciblable par le rayon/pulse du boss et les Sapeurs.
- **Baliste perce-blindage** : dégâts **×2 contre les cibles massives** (seuil sur les PV de *base* du type — Troll, Chevalier noir, Sapeur, Boss — pas sur les PV scalés, sinon tout deviendrait "massif" passé la vague 5), inchangés contre la piétaille. Profil **sniper de siège** : 110 dégâts par carreau, cadence lente (0.12 — DPS soutenu quasi égal à l'ancien 64/0.22, mais chaque tir est un événement : un Sapeur de base tombe d'un carreau, un Troll en deux). Sa faiblesse assumée est la cadence : noyée sous la piétaille, elle perd. **Ciblage prioritaire** : elle vise d'abord la cible massive la plus proche à portée, et ne se replie sur la piétaille qu'en l'absence de massif (priorité plutôt que ciblage exclusif : une tour à 200 or inerte devant une vague de Goblins serait un investissement mort vécu comme un bug — l'exclusivité pourra devenir un mode de ciblage sélectionnable plus tard). Trait de tir épais à l'écran pour la démarquer de l'Archer.

### 2.8 Château et sa défense

- Le château (arrivée du couloir) encaisse `castleDamage` de chaque ennemi parvenu au bout (mécanique existante, PV du château). Il a en plus une **défense intégrée** (archers des remparts, `WaveSimulationService.CASTLE_DEFENSE_*`) : à cadence fixe, il tire sur l'ennemi vivant le plus proche de l'arrivée dans un rayon donné — dernière ligne contre les fuyards, volontairement modeste (aide à finir les stragglers, ne remplace pas la défense du joueur). Un ennemi achevé par le château ne rapporte pas d'or, en solo comme en multijoueur. Signalé au frontend par `castleAttacks` (flèche de feu depuis les remparts).
- **Visuel** : château du joueur à l'arrivée (à défendre), château ennemi décoratif au spawn (immersion) — sprites CraftPix, le tien retourné pour faire face aux assaillants.

### 2.9 Interface du jeu web

Ces éléments sont **purement de présentation** : la simulation reste autoritaire côté serveur (le frontend ne fait que rejouer les ticks). Ils ne changent pas les règles, mais font l'essentiel de l'effet « jeu fini » / portfolio.

- **Moteur de rendu** : **Phaser** (canvas/WebGL) monté dans Next.js (import dynamique `ssr:false`), `Scale.FIT` + `pixelArt`.
- Les panneaux de bataille, les récompenses et les salons partagent un cadre en bronze, des surfaces ardoise et deux polices, Grenze pour les titres et Geist pour les commandes. Les portraits du bestiaire utilisent les sprites du combat.
- Les quatre terrains et les aperçus de l’atlas utilisent le tracé du serveur et les mêmes dessins en pixel art. La parallaxe déplace uniquement les cimes, les fanions et l’ambiance. Les cases, les unités et les portées restent dans le repère du plateau. En automne, la brume passe au sol. Trois traits cyan sur le socle indiquent une portée réduite.
- Les décors racontent la vie du royaume. Le désert abrite un temple effondré, la forêt un camp de voyageurs, le lac un moulin et des barques, le col enneigé un hameau et un sanctuaire gardé. Chaque élément vérifie son emprise sur le terrain du serveur. Les bâtiments, animaux et accessoires sont dessinés au pixel près à la résolution des tours, sur un sol à grain plus large. Les ornières et les mosaïques sont intégrées au pavage. L’atlas et le mode de mouvement réduit affichent la première image des animations.
- L’Arsenal permet de feuilleter les trois niveaux des quatre tours offensives selon la saison et de consulter la palissade. L’atelier compare le niveau actuel au suivant et trace la portée après amélioration en pointillés. Examiner un portrait ne dépense rien.
- Les portraits, la prévisualisation de pose et les tours en jeu partagent les mêmes planches en vue de trois quarts. Les bâtiments conservent leur orientation pendant que les armes pivotent. La génération vérifie que leur rotation, recul compris, tient dans la largeur d’une case. La commande `node scripts/fortifications.mjs` régénère les quatre planches, la palissade et les coordonnées des pivots. Le rendu des attaques et des impacts est commun au solo et au multijoueur.
- **Tutoriel (bulle BD)** : à la **1ʳᵉ apparition** de chaque ennemi (met la vague en pause) et à la **1ʳᵉ pose** de chaque tour — **par compte** (localStorage par pseudo), avec un bouton « Revoir le tuto ».
- **Armes rotatives** : Archer, Baliste et Catapulte ont une base + une arme animée qui **vise la cible** ; les projectiles (flèche/carreau, dard de givre) volent vers la cible et l'**impact s'oriente sur la trajectoire**.
- **Effets distincts** : destruction de tour ≠ explosion de catapulte ≠ chute du château ; troll des glaces = salve de cristaux + impact givré (voir §2.1).
- **Système de son** : bruitages (certains générés, d'autres assets médiévaux) + musiques de fond (menu / combat), **bus SFX et musique séparés**, réglage **mute + volume** persisté (localStorage), accessible en jeu solo et dès la page de connexion, déblocage du contexte audio au 1er geste, pause quand la page est cachée.
- Sur l’accueil, le ciel, les montagnes, le royaume et le premier plan défilent à des vitesses distinctes. Les troupes suivent les routes. Une version fixe prend le relais quand le joueur limite les animations.
- Après connexion, le menu propose Survie solo, Coopération et Versus. L’atlas solo affiche les voies du catalogue serveur. La reprise d’une sauvegarde reste prioritaire.
- En solo, la fiche du terrain et le bestiaire occupent la marge gauche sur écran large. Les défenses sont à droite ou sous le plateau. Le portrait et les conditions restent associés à la vague en cours pendant le rejeu.
- En multijoueur, les joueurs peuvent copier le code du salon. Le chat se place à côté ou sous le plateau suivant l’espace disponible et reste accessible par un bouton en format compact.
- **Responsive** : `Scale.FIT` + layout adaptatif — jouable sur mobile/tablette (cible tactile préservée dès le solo, cf. §5).

## 3. Couche compétitive légère (avant le multi temps réel)

- **Leaderboard** : classement global par meilleure vague atteinte. *Implémenté* : top N (borné à 50) + rang du joueur demandeur même hors du top (rang de compétition : 1 + nombre de joueurs strictement meilleurs), tri stable par username entre ex æquo. `GET /api/v1/leaderboard` (`LeaderboardService`), carte dans le panneau de jeu, rafraîchie à chaque fin de vague. L'elo de `PlayerEntity` reste réservé au futur PvP — ce classement n'en dépend pas.
- **Défi "ghost"** : un joueur peut affronter la même vague (même seed) qu'une partie déjà enregistrée d'un autre joueur, en asynchrone — première étape vers le PvP avant d'investir dans le temps réel.

## 4. Mode multijoueur temps réel → voir `docs/MULTIPLAYER.md`

> La conception détaillée du multijoueur vit maintenant dans **`docs/MULTIPLAYER.md`** (document dédié).

**Décision v2** : on part sur du **temps réel via WebSocket/STOMP**, avec une **boucle de jeu autoritaire live** côté serveur (réutilisant les règles de domaine), dans cet ordre :

1. **Coop** (2 joueurs défendent la même carte) — pose toute la tuyauterie réseau proprement.
2. **Versus rush** (deux voies, on s'envoie des ennemis) — réutilise la base coop.
3. **Asymétrique live** (un défend, l'autre spawne) — le plus original.

> L'ancien plan « **château contre château** » (siège mutuel, tier WebSocket « simple » diffusant seulement des snapshots par-dessus la simulation par lot) qui figurait ici est **remplacé** par cette approche temps réel autoritaire. On garde l'idée d'économie partagée et de synchronisation par horloge serveur si elles servent le Versus. Détails, modèle de données, canaux STOMP et jalons : `docs/MULTIPLAYER.md`.

## 5. Portage mobile

> Décision : [ADR 0001](adr/0001-client-de-jeu-godot.md) — remplace l'ancien plan « web responsive puis Capacitor ».

- **Client de jeu unique en Godot 4 (GDScript)**, exporté vers Android, iOS, web et desktop. Il remplace à terme le jeu Phaser du web : un seul code de rendu et d'UI de jeu pour toutes les plateformes.
- **Next.js reste le site vitrine** (accueil, SEO, classement, compte) et sert l'export web Godot sur `/jouer`.
- **Backend inchangé** : la simulation reste autoritaire côté serveur, le client ne fait que rejouer l'état reçu. Seul ajout : exposer les règles de pose pour qu'aucun client ne les duplique.
- Contraintes UI conservées : cibles tactiles assez grandes, aucune interaction dépendant du survol.
- Architecture et règles du client : `docs/CLIENT_GODOT.md`.

## 6. Séquencement de développement

1. Boucle solo (vagues infinies, score, économie de run).
2. Progression de compte (déblocages liés au meilleur score).
3. Leaderboard + défi ghost asynchrone.
4. Multi **temps réel** : coop → versus rush → asymétrique (WebSocket/STOMP, boucle autoritaire) — voir `docs/MULTIPLAYER.md`.
5. Matchmaking + ELO (partagé avec le défi async).
6. Portage mobile : client de jeu unique Godot (voir §5 et ADR 0001).

## 7. Principes de maintenabilité et d'évolutivité

- **Architecture hexagonale inchangée** (domain / application / infrastructure) : toute nouvelle règle de jeu passe par le domaine, jamais directement par un contrôleur ou un mapper.
- **Réutilisation avant duplication** : `WaveSimulationService`, `WaveFactory`, `Castle`, `GameMap`, le pathfinding — étendus pour le multi, jamais dupliqués en une version "PvP" parallèle.
- **Réseau : nouveau chemin, domaine réutilisé** : le multi temps réel introduit une **boucle de jeu autoritaire live** (nouveau code) qui **réutilise les règles de domaine** ; la simulation par lot du solo reste intacte et continue de servir le solo et l'async (défi seed / ghost). On n'ajoute donc pas de logique de jeu en double — on fait avancer le même domaine tick par tick en direct. Détails : `docs/MULTIPLAYER.md`.
- **Séparation stricte des économies** : or de compte (meta-progression) et or de partie (run) sont deux concepts distincts dans le modèle de données, pour pouvoir faire évoluer l'un sans migration ni risque de casser l'autre.
- **Tests** : suivre la convention existante (JUnit 5 + AssertJ, `@DisplayName` en français) pour toute nouvelle logique de simulation ou d'économie — voir `WaveSimulationServiceTest`, `GameMapMapperTest`, `WaveFactoryTest` comme modèles.
- **Workflow git** : une branche par fonctionnalité, commit à chaque étape logique testable, merge sur `main` en terminal une fois les tests verts et le jeu essayé (voir `AGENTS.md`).
- **Déploiement / prod** : le jeu tourne en ligne sur **https://kcd-formes.fr** (VPS OVH). Stack conteneurisée (Docker Compose : PostgreSQL + backend + frontend, derrière le proxy **Traefik** mutualisé du VPS, voir ADR 0002), déploiement **automatique via GitHub Actions** à chaque push sur `main`. Détails : `DEPLOY.md`. Les assets sous licence (sprites CraftPix, musiques) restent hors git et sont transférés par `scripts/pack-assets.sh` / `unpack-assets.sh`.

### Forteresses des duchés

Le château conserve sa case et ses capacités. Son aspect dépend de la carte. Le printemps a un beffroi aux toits verts, le désert des coupoles turquoise, l’automne un palais à toits relevés et lanternes, et l’hiver des flèches de cristal au-dessus des pignons enneigés. Les bannières, les fenêtres, les braises et la fumée utilisent douze poses par état. La commande `node scripts/duches.mjs` produit les quatre planches du client web.

Les PV transmis par le serveur déterminent cinq états visuels. Le premier dégât fissure les murs. Une brèche apparaît à deux tiers des PV et le donjon s’effondre en partie au tiers restant. À zéro, seules les ruines subsistent. Les réparations restaurent le décor aux mêmes seuils. En solo le rendu suit les PV du tick affiché, en multijoueur ceux du dernier instantané.

### Interface de bataille

Les trois modes partagent la bannière de vague, les jauges, les défenses et les portraits des boss. La barre de boss additionne les PV des gardiens présents sur le plateau du joueur. Elle suit le tick affiché en solo et le dernier état reçu en ligne. Seule la lecture du combat solo peut être mise en pause. Le serveur a déjà calculé la vague.

Sur petit écran, le bestiaire ou le panneau multijoueur s’ouvre sous forme de volet. En duel, la barre des envois défile horizontalement. La carte adverse et le chat restent accessibles pendant le combat.

Dans le désert, le palais est dessiné une case plus bas pour dégager les emplacements du dessus. Le chemin, la case d’arrivée et les règles de siège restent identiques.

### Commandes de bataille

Les flèches ou ZQSD (WASD sur clavier QWERTY) déplacent le viseur. Les touches 1 à 5 sélectionnent une défense. Entrée valide la case. Sans viseur, la première validation affiche la cible sans acheter. Tab parcourt les commandes et ? affiche l’aide. En solo, Espace lance la vague et P suspend la lecture du combat.

Sur une manette reconnue avec la disposition standard, le stick gauche ou la croix déplace le viseur, LB et RB changent de défense, A valide et B revient en arrière. Y permet de parcourir le HUD avec la croix. X lance la vague solo ou rejoint les envois en versus. Start suspend le combat solo et Select ouvre l’aide.

M, la gâchette gauche ou le haut-parleur coupent et réactivent le son. La réglette du HUD agit sur le volume général. Sur les écrans étroits, le menu audio permet aussi de régler ce volume. La musique et les bruitages restent réglables séparément. Les préférences sont locales au navigateur.
