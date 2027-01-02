#!/usr/bin/env python3
"""Prépare la police des descriptions à partir de l'Alegreya d'origine (licence OFL).

À relancer seulement pour changer de version ou de réglage : le résultat est versionné.

    pip install fonttools brotli
    curl -L -o /tmp/Alegreya.ttf \
      "https://raw.githubusercontent.com/google/fonts/main/ofl/alegreya/Alegreya%5Bwght%5D.ttf"
    python3 scripts/polices/preparer-alegreya.py /tmp/Alegreya.ttf
"""
import sys
from pathlib import Path

from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.varLib.instancer import instantiateVariableFont

SORTIE = Path(__file__).resolve().parents[2] / "frontend-web/app/fonts/Alegreya.woff2"
# Les minuscules d'Alegreya sont basses : à corps égal, elles se liraient moins bien en petit.
AGRANDISSEMENT = 1.12
# Hauteur de ligne, en millièmes du corps : celle de l'ancienne police, pour que
# l'agrandissement n'étire ni les panneaux ni les boutons.
MONTANTE, DESCENDANTE = 1005, -295
# 400 est trop maigre en clair sur fond sombre : le texte courant part de 500.
GRAISSES = (500, 500, 900)
# Jeu latin, le même que celui de Grenze (voir scripts/textes-godot.test.mjs).
PLAGES = [(0x00, 0xFF), (0x131, 0x131), (0x152, 0x153), (0x2BB, 0x2DC), (0x2000, 0x206F),
          (0x20AC, 0x20AC), (0x2122, 0x2122), (0x2191, 0x2191), (0x2193, 0x2193),
          (0x2212, 0x2212), (0x2215, 0x2215)]


def aligner_les_chiffres(police: TTFont) -> None:
    """Les chiffres elzéviriens, par défaut, montent et descendent : illisible pour des PV ou de l'or."""
    chiffres = {ord("0") + i: nom + ".lf" for i, nom in enumerate(
        ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"])}
    for table in police["cmap"].tables:
        if table.isUnicode():
            table.cmap.update(chiffres)


def regler_la_hauteur(police: TTFont) -> None:
    for nom, montante, descendante in [("hhea", "ascent", "descent"), ("OS/2", "sTypoAscender", "sTypoDescender")]:
        setattr(police[nom], montante, MONTANTE)
        setattr(police[nom], descendante, DESCENDANTE)
    police["OS/2"].usWinAscent = MONTANTE
    police["OS/2"].usWinDescent = -DESCENDANTE


def preparer(source: str) -> None:
    police = TTFont(source)
    aligner_les_chiffres(police)
    options = Options()
    options.layout_features = ["ccmp", "kern", "liga", "locl", "mark", "mkmk", "tnum", "lnum"]
    selection = Subsetter(options)
    selection.populate(unicodes=[code for debut, fin in PLAGES for code in range(debut, fin + 1)])
    selection.subset(police)
    police = instantiateVariableFont(police, {"wght": GRAISSES})
    scale_upem(police, round(1000 * AGRANDISSEMENT))
    police["head"].unitsPerEm = 1000
    regler_la_hauteur(police)
    police.flavor = "woff2"
    SORTIE.parent.mkdir(parents=True, exist_ok=True)
    police.save(SORTIE)
    print(f"{SORTIE} : {SORTIE.stat().st_size // 1024} Ko")


if __name__ == "__main__":
    preparer(sys.argv[1])
