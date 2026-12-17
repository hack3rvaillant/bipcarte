#!/usr/bin/env python3
"""Efface les actions de contact planifiées (gel outbound).

Vide `prochaine_action` et `date_prochaine_action` sur les lignes `a_appeler` de
tous les `suivi-prospects.csv`, pour qu'aucun appel/email planifié ne subsiste
pendant un gel de la prospection. Les statuts, notes et sources ne sont pas
touchés ; les actions se replanifient avec `cadence_hebdo.py --apply` après
levée du gel.

Usage :
    python3 prospection/scripts/effacer_actions_planifiees.py
"""

from __future__ import annotations

import csv
import sys
from pathlib import Path


def main() -> int:
    racine = Path(__file__).resolve().parents[2]
    total = 0
    for chemin in sorted((racine / "prospection").glob("*/suivi-prospects.csv")):
        with chemin.open(newline="", encoding="utf-8-sig") as f:
            lecteur = csv.DictReader(f)
            colonnes = list(lecteur.fieldnames or [])
            lignes = list(lecteur)
        modifie = False
        for ligne in lignes:
            if ligne.get("statut") != "a_appeler":
                continue
            if (ligne.get("prochaine_action") or "").strip() or (ligne.get("date_prochaine_action") or "").strip():
                ligne["prochaine_action"] = ""
                ligne["date_prochaine_action"] = ""
                modifie = True
                total += 1
        if modifie:
            with chemin.open("w", newline="", encoding="utf-8") as f:
                w = csv.DictWriter(f, fieldnames=colonnes, lineterminator="\n")
                w.writeheader()
                for ligne in lignes:
                    w.writerow({c: ligne.get(c, "") for c in colonnes})
            print(f"Actions effacées : {chemin.relative_to(racine)}")
    print(f"{total} action(s) planifiée(s) effacée(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
