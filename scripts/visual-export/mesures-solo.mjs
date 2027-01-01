// Mesures du HUD solo calculées par Chrome sur un squelette du DOM de
// frontend-web/app/game/page.tsx. Les clés sont les champs de MesuresSolo.gd.

export const SQUELETTE = `
<div class="battle-hud hud-solo">
  <header class="hud-head hud-panel">
    <div class="hud-home"><span class="hud-crest"></span>
      <div class="hud-life"><div><strong>Château</strong><b>100 / 100</b></div><span class="hud-gauge"><span></span></span></div>
      <span class="hud-mode">Solo</span></div>
    <div class="hud-banner"><strong>Vague 1</strong><span>Préparation</span></div>
    <div class="hud-controls"><span class="hud-player">Essai</span><div class="hud-gold"><span>200</span></div>
      <div class="hud-audio"><button class="hud-key"></button><input type="range"></div></div>
  </header>
  <aside class="hud-side">
    <section class="hud-land hud-panel"><div class="hud-panorama"></div><strong>Terre</strong><small>Texte</small></section>
    <section class="hud-book hud-panel"><h3>Bestiaire</h3>
      <div class="hud-roster"><button class="hud-slot"><span></span><span>Gobelin</span></button></div>
      <div class="hud-divider"></div><div class="hud-dais"><span></span></div><strong>Gobelin</strong><p>Texte</p></section>
  </aside>
  <div class="hud-field"><div class="hud-board"></div></div>
  <aside class="hud-defenses hud-panel"><h3>Défenses</h3>
    <div class="hud-list">${'<button class="hud-slot"><img width="72" height="72"><span>Archer<b>50</b><small>Vague 2</small></span></button>'.repeat(5)}</div>
    <div class="hud-divider"></div>
    <div class="hud-spec"><strong>Archer</strong><p>Texte</p><dl><dt>Dégâts</dt><dd>1</dd></dl></div></aside>
  <aside class="hud-workshop"><section class="workshop"><header>
    <div class="workshop-art"><span class="fort-sprite" style="width:80px;height:128px"></span></div><div><h2>Tour</h2></div>
  </header></section></aside>
  <footer class="hud-foot hud-panel"><div class="hud-next"></div><div class="hud-scout"><span></span></div>
    <span class="hud-hint">Texte</span><button class="hud-launch">Lancer</button></footer>
</div>`

/** À exécuter dans la page. */
export function mesurer() {
    const element = selecteur => document.querySelector('.hud-solo ' + selecteur)
    const style = selecteur => getComputedStyle(element(selecteur))
    const arrondi = valeur => Math.round(valeur * 100) / 100
    const px = (selecteur, propriete) => arrondi(parseFloat(style(selecteur)[propriete]))
    const agrandi = (taille, selecteur) => arrondi(taille * style(selecteur).zoom)
    const affiche = selecteur => style(selecteur).display !== 'none'
    const zone = selecteur => {
        const { x, y, width, height } = element(selecteur).getBoundingClientRect()
        return [x, y, width, height].map(arrondi)
    }
    const portrait = element('.hud-list img').getBoundingClientRect()
    const libelle = element('.hud-list .hud-slot > span').getBoundingClientRect()
    return {
        zones: {
            entete: zone('.hud-head'), gauche: zone('.hud-side'), plateau: zone('.hud-field'),
            defenses: zone('.hud-defenses'), pied: zone('.hud-foot'),
        },
        titre: px('.hud-book strong', 'fontSize'),
        vague: px('.hud-banner strong', 'fontSize'),
        phase: px('.hud-banner span', 'fontSize'),
        pv: px('.hud-life b', 'fontSize'),
        or_: px('.hud-gold', 'fontSize'),
        texte: px('.hud-land small', 'fontSize'),
        fiche: px('.hud-book p', 'fontSize'),
        role: px('.hud-spec p', 'fontSize'),
        chiffres: px('.hud-spec dl', 'fontSize'),
        case_defense: px('.hud-list .hud-slot', 'fontSize'),
        case_bestiaire: px('.hud-roster .hud-slot', 'fontSize'),
        prix: px('.hud-list b', 'fontSize'),
        verrou: px('.hud-list small', 'fontSize'),
        lancement: px('.hud-launch', 'fontSize'),
        blason: px('.hud-crest', 'width'),
        vie: px('.hud-life', 'width'),
        jauge: px('.hud-gauge', 'height'),
        marge_vie: px('.hud-life > div', 'marginBottom'),
        banniere: px('.hud-banner', 'width'),
        touche: px('.hud-key', 'width'),
        volume: px('.hud-audio input', 'width'),
        ecart_commandes: px('.hud-controls', 'columnGap'),
        panorama: zone('.hud-panorama')[3],
        rangee_bestiaire: px('.hud-roster .hud-slot', 'height'),
        hauteur_bestiaire: px('.hud-roster', 'maxHeight'),
        socle: px('.hud-dais', 'height'),
        sprite_socle: agrandi(106, '.hud-dais > span'),
        portrait_bestiaire: agrandi(48, '.hud-roster .hud-slot > span'),
        portrait_apercu: agrandi(56, '.hud-scout > span'),
        portrait_defense: agrandi(72, '.hud-list img'),
        retrait_defense: px('.hud-list .hud-slot', 'paddingLeft'),
        ecart_defense: arrondi(libelle.left - portrait.right),
        ecart_panneau: px('.hud-defenses', 'rowGap'),
        rune_defenses: affiche('.hud-defenses .hud-divider') ? px('.hud-defenses .hud-divider', 'height') : null,
        atelier_titre: px('.workshop h2', 'fontSize'),
        atelier_ecart: px('.workshop', 'rowGap'),
        atelier_portrait: zone('.workshop-art')[2],
        mode_visible: affiche('.hud-mode'),
        joueur_visible: affiche('.hud-player'),
        indication_visible: affiche('.hud-hint'),
    }
}
