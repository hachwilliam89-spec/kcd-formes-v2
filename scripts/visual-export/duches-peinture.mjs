// Palettes et matières des quatre duchés. Chaque rampe va de l'ombre à la lumière,
// avec des ombres tirées vers le violet et des lumières vers la couleur du soleil.

const HERBE = [['..4..', '.3.4.', '.323.', '--2--'], ['.4...4', '..3.3.', '.32.23', '-----.'], ['4..', '.34', '23.', '--.'], ['.4.', '.3.', '323']]
const BRINS = [['4', '3'], ['.4', '3.'], ['4.3', '.3.'], ['3.', '.2']]
const CAILLOUX = [['.43.', '4321', '-11-'], ['43', '21'], ['.4..', '4332', '3221', '----'], ['3']]
const FEUILLES = [['3.', '43'], ['34'], ['.4', '33', '.2'], ['4'], ['3']]
const PETITES_FLEURS = [['.4.', '454', '.3.', '.1.'], ['4.', '54', '1.'], ['4'], ['.4', '4.']]
const TIGES_SECHES = [['4..4', '.34.', '.23.', '.2..', '----'], ['.4', '3.', '23', '--']]
const ECLATS = [['5'], ['5.', '.5'], ['5']]
const CRANTS = [['.3333', '3....', '-----'], ['333.', '...3', '----'], ['..333', '33...']]

export const DUCHES = {
    spring: {
        graine: 3, ton: 2.75,
        sol: ['1b3a3a', '25523f', '336b44', '478649', '66a24f', '96c35f'],
        voie: ['5d4450', '85614f', 'a88163', 'c39d75', 'd9b98a', 'eed5a6'],
        depot: ['2f5a3c', '45763f', '668f47', '8fae57', 'b3c86b', 'd5dd8a'],
        terre: ['5c3f45', '7e5a48', '9f7752', 'bb9562', 'd3b077', 'e8cd95'],
        rive: ['37485a', '5b6768', '85887a', 'aaa58a', 'cbc39f', 'e6dfbd'],
        roche: ['2b2b45', '444563', '626480', '86899a', 'aeb0b0', 'd6d5c6'],
        bois: ['4a2735', '71403a', '985d3f', 'bb7d4b', 'd89e62', 'efc286'],
        mosaique: ['5d4450', '7c6a72', '8f9a8c', 'a9b99a', 'c6d1ae', 'e2e8c6'],
        accent: ['8b3a5b', 'b9557a', 'd97b96', 'ee9fae', 'fbc6c8', 'fff0e6'],
        couleurs: {
            fleur: ['28583d', '3f7a42', 'd97b96', 'f3a4b6', 'ffd3da', 'ffd65c'],
            marguerite: ['28583d', '3f7a42', 'cfd9e6', 'eef2f4', 'ffffff', 'ffcf4a'],
            petale: ['a04e6c', 'c56a86', 'e08ba1', 'f2adba', 'ffd0d5', 'fff0f0'],
            caillou: ['2b2b45', '444563', '7b7c8c', 'a3a4a4', 'cccab9', 'eeead4'],
        },
        pave: { l: 15, h: 10, desordre: .55, contraste: .9, recouvre: .735 },
        falaise: { l: 24, h: 16, desordre: .75, bancs: 0, mousse: .68 },
        matiere: (t, i, j, o) => t + (o.bruit(i / 1.6, j / 3.2, 8) > .74 ? .75 : 0) - (o.bruit(i / 1.5, j / 2.6, 9) > .8 ? .8 : 0),
        foules: ['lodge', 'mill', 'stall', 'well', 'shed', 'Manoir', 'cart', 'hay', 'Porteur', 'marker', 'hen'],
        medaillons: [{ x: 10.5, y: 3.5, r: 27, pointes: 8 }, { x: 10.5, y: 13.5, r: 27, pointes: 8 }],
        semis: [
            { motifs: HERBE, couleur: 'sol', densite: 26, ou: [0], suit: true, nappe: .42, pas: 30, graine: 61 },
            { motifs: BRINS, couleur: 'sol', densite: 22, ou: [0], suit: true, parcelle: .35 },
            { motifs: PETITES_FLEURS, couleur: 'marguerite', densite: 9, ou: [0], nappe: .6, pas: 26, graine: 62, parcelle: .03 },
            { motifs: PETITES_FLEURS, couleur: 'fleur', densite: 9, ou: [0], nappe: .6, pas: 24, graine: 63, parcelle: .03 },
            { motifs: HERBE, couleur: 'depot', densite: 16, ou: [1], pied: 9 },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 5, ou: [1], pied: 14 },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 6, ou: [3] },
            { motifs: FEUILLES, couleur: 'petale', densite: 7, ou: [1, 2, 0], nappe: .53, pas: 34, graine: 64, parcelle: .3 },
        ],
    },
    autumn: {
        graine: 5, ton: 2.6,
        sol: ['41233a', '623240', '854543', 'a66147', 'c48450', 'e2ae66'],
        voie: ['41324f', '5c4a5f', '7b686f', '978482', 'b1a092', 'cdbfa6'],
        depot: ['5f2b3a', '8a3c37', 'b45634', 'd57b38', 'eca14a', 'fac768'],
        terre: ['4b2b3c', '6d4244', '8d5c4c', 'aa7a5b', 'c59a70', 'dfbd8c'],
        rive: ['35304c', '544a5e', '786a70', '9c8a82', 'bfab98', 'decdb2'],
        roche: ['251d3a', '3c2e50', '594560', '7c6272', 'a48886', 'cdb39f'],
        bois: ['3b1c33', '602c38', '8a433a', 'af6142', 'cf8552', 'eab173'],
        mosaique: ['41324f', '6e3c49', '8c4b4a', 'a86453', 'c08664', 'd8ac84'],
        accent: ['6b2433', '983035', 'c4452f', 'e86f35', 'fba64a', 'ffe08a'],
        couleurs: {
            rouge: ['5b1f33', '8a2b35', 'b93a30', 'dc5330', 'f0783b', 'ffa850'],
            or: ['7a3d33', 'a85a33', 'd08334', 'eda83c', 'ffcf5a', 'fff0a0'],
            caillou: ['251d3a', '3c2e50', '6c5468', '927a80', 'bba496', 'e0cbb0'],
        },
        pave: { l: 19, h: 12, desordre: .8, contraste: .85, recouvre: .72 },
        falaise: { l: 24, h: 16, desordre: .8, bancs: 0, mousse: .72 },
        matiere: (t, i, j, o) => t + (o.bruit(i / 2, j / 1.5, 8) > .72 ? .85 : 0) - (o.bruit(i / 2.2, j / 1.6, 9) > .76 ? .85 : 0),
        foules: ['lodge', 'stall', 'camp', 'fire', 'cart', 'rack', 'Maison', 'MaisonBasse', 'Pagode', 'Torii', 'Porteur', 'supplies'],
        medaillons: [{ x: 9.5, y: 3.5, r: 26, pointes: 6 }, { x: 16.5, y: 8.5, r: 24, pointes: 6 }, { x: 3.5, y: 8.5, r: 24, pointes: 6 }, { x: 9.5, y: 13.5, r: 26, pointes: 6 }],
        semis: [
            { motifs: FEUILLES, couleur: 'rouge', densite: 46, ou: [0, 2], nappe: .46, pas: 26, graine: 61, parcelle: .22 },
            { motifs: FEUILLES, couleur: 'or', densite: 44, ou: [0, 2], nappe: .48, pas: 30, graine: 62, parcelle: .22 },
            { motifs: HERBE, couleur: 'sol', densite: 15, ou: [0], suit: true, nappe: .45, pas: 24, graine: 63 },
            { motifs: FEUILLES, couleur: 'rouge', densite: 20, ou: [1], pied: 15 },
            { motifs: FEUILLES, couleur: 'or', densite: 26, ou: [1], pied: 22 },
            { motifs: FEUILLES, couleur: 'or', densite: 3, ou: [1, 3] },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 6, ou: [1], pied: 14 },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 9, ou: [3] },
        ],
    },
    desert: {
        graine: 7, ton: 2.7,
        sol: ['56293c', '7d3f3d', 'a25a40', 'be784a', 'd5985a', 'eabb78'],
        voie: ['75504c', '967059', 'b6926a', 'cbaa7b', 'dcc192', 'eddab2'],
        depot: ['85543f', 'a87450', 'c49260', 'd6ab72', 'e5c48c', 'f3dcae'],
        terre: ['7a4440', 'a2644a', 'c48656', 'dca76a', 'ecc483', 'f9dfa6'],
        rive: ['6a4a45', '8d6c50', 'af9160', 'ccb276', 'e4d094', 'f7e9b8'],
        roche: ['4a2238', '733640', 'a05242', 'c4754a', 'dd9a5c', 'f2c27e'],
        bois: ['4a2735', '71403a', '985d3f', 'bb7d4b', 'd89e62', 'efc286'],
        oasis: ['1e4238', '2b5a3e', '3f7644', '5f954a', '8bb257', 'c0cf72'],
        mosaique: ['2f5f6a', '3b7f80', '559c8f', '7db79b', 'a9d0ab', 'd6e8c4'],
        accent: ['8e3a33', 'bb5532', 'e08236', 'f6ad40', 'ffd764', 'fff3b4'],
        couleurs: {
            caillou: ['4a2238', '733640', 'a8603f', 'c98750', 'e5b06c', 'f9d796'],
            sec: ['64303c', '86503c', 'a77a3f', 'c9a04c', 'e6c56a', 'f8e394'],
        },
        pave: { l: 26, h: 15, desordre: .28, contraste: .8, recouvre: .66 },
        falaise: { l: 32, h: 16, desordre: .7, bancs: 15, mousse: 2 },
        matiere: (t, i, j, o) => {
            // Rides de sable couchées par le vent, interrompues par des plaques de roche.
            const onde = Math.sin(j * .95 + o.nuee(i / 22, j / 15, 8) * 17)
            return t + (onde > .72 ? .7 : onde < -.8 ? -.55 : 0) * (o.nuee(i / 30, j / 24, 9) > .47 ? 1 : .15) - (o.bruit(i / 2.4, j / 1.6, 10) > .82 ? .6 : 0)
        },
        foules: ['stall', 'arch', 'column', 'brazier', 'cart', 'Echoppe', 'EchoppeBleue', 'Terrasse', 'Dome', 'Porteur', 'sphinx', 'pots'],
        medaillons: [{ x: 17.5, y: 3.5, r: 27, pointes: 12 }, { x: 10.7, y: 8.5, r: 29, pointes: 12 }, { x: 2.5, y: 13.5, r: 27, pointes: 12 }],
        semis: [
            { motifs: CAILLOUX, couleur: 'caillou', densite: 8, ou: [0], nappe: .5, pas: 20, graine: 61, parcelle: .05 },
            { motifs: TIGES_SECHES, couleur: 'sec', densite: 7, ou: [0], nappe: .52, pas: 26, graine: 62, parcelle: 0 },
            { motifs: CRANTS, couleur: 'sol', densite: 7, ou: [0], suit: true },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 12, ou: [1], pied: 15 },
            { motifs: TIGES_SECHES, couleur: 'sec', densite: 5, ou: [1, 3], pied: 11 },
            { motifs: HERBE, couleur: 'palme', densite: 26, ou: [3], nappe: .4, pas: 20, graine: 64 },
            { motifs: HERBE, couleur: 'palme', densite: 200, ou: [5] },
            { motifs: PETITES_FLEURS, couleur: 'lotus', densite: 30, ou: [5] },
        ],
    },
    fourche: {
        graine: 9, ton: 3.0,
        sol: ['435a98', '6280b6', '84a2cf', 'a5bfe0', 'c5d8ee', 'e6f1fb'],
        voie: ['2b3054', '3f4567', '575e7c', '737a92', '9297a8', 'b7bcc4'],
        depot: ['6a86b6', '86a2ca', 'a3bbdb', 'bdd2e8', 'd6e5f3', 'f2f8fd'],
        terre: ['565c80', '727a99', '8f98b1', 'abb4c8', 'c4cedc', 'dde6ee'],
        rive: ['53719f', '7794bd', '9cb7d6', 'c0d5e9', 'dfecf6', 'ffffff'],
        roche: ['1f2650', '33407a', '4e62a0', '7189bd', '9db6d8', 'd3e6f4'],
        bois: ['3a2740', '5d3b48', '85574f', 'aa7a5f', 'cba07a', 'e6c69c'],
        mosaique: ['2c4a80', '3b6ea8', '5596c8', '7fbde0', 'aedcf0', 'def4fb'],
        accent: ['2b6aa8', '3f97cf', '5fc4ea', '92e2f8', 'c8f5ff', 'ffffff'],
        couleurs: {
            caillou: ['1f2650', '33407a', '5d6d97', '8495b5', 'b5c5da', 'f8fdff'],
            brindille: ['3a2740', '51405c', '6f6484', '93a0bd', 'c5d9ee', 'ffffff'],
        },
        pave: { l: 13, h: 9, desordre: .6, contraste: .95, recouvre: .71 },
        falaise: { l: 24, h: 24, desordre: .95, bancs: 0, mousse: .66 },
        // Congères : de longues courbes douces, éclairées d'un côté.
        matiere: (t, i, j, o) => t + (o.nuee(i / 30 - .12, j / 15 - .12, 8) - o.nuee(i / 30 + .12, j / 15 + .12, 8)) * 7 + (o.bruit(i / 2.5, j / 1.4, 10) > .86 ? .7 : 0),
        foules: ['chalet', 'snowShed', 'sled', 'brazier', 'wellIce', 'logs', 'snowman'],
        medaillons: [{ x: 10.5, y: 1.6, r: 21, pointes: 6 }, { x: 10.5, y: 14.4, r: 21, pointes: 6 }],
        semis: [
            { motifs: ECLATS, couleur: 'depot', densite: 14, ou: [0] },
            { motifs: TIGES_SECHES, couleur: 'brindille', densite: 5, ou: [0], nappe: .52, pas: 22, graine: 62, parcelle: 0 },
            { motifs: CRANTS, couleur: 'sol', densite: 9, ou: [0], suit: true },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 4, ou: [0], nappe: .58, pas: 20, graine: 65, parcelle: 0 },
            { motifs: CAILLOUX, couleur: 'depot', densite: 22, ou: [1], pied: 9 },
            { motifs: CAILLOUX, couleur: 'caillou', densite: 5, ou: [1, 3], pied: 14 },
        ],
    },
}
DUCHES.desert.couleurs.lotus = ['23403c', '2f5f45', 'c8566f', 'ef8b8c', 'ffc2ae', 'ffe08a']
DUCHES.desert.couleurs.palme = ['23403c', '2f5f45', '4a8048', '74a04e', 'a5c05c', 'd6de80']
for (const duche of Object.values(DUCHES)) duche.rampes = [duche.sol, duche.voie, duche.terre, duche.rive, duche.bois, duche.oasis ?? duche.sol]
