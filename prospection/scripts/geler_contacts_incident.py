#!/usr/bin/env python3
"""Met en pause les contacts touchés par un lot d'envois non approuvé.

Lit le journal des envois (prospection/envois/journal-AAAA-MM-JJ.csv), prend les
destinataires dont l'envoi a été accepté (resultat=envoye), et dans chaque
suivi-prospects.csv des communes :

- passe statut à `en_pause`, etape à `prospection` ;
- vide date_dernier_contact, prochaine_action et date_prochaine_action (donc plus
  aucune relance J+3/J+7/J+14 ni comptage dans le tunnel tant que le board n'a pas
  statué) ;
- ajoute une note horodatée dans `notes`.

Idempotent. Utilisé pour l'incident du 2026-12-15 (9 emails partis sans
approbation du board, produit non prêt).

Usage :
    python3 prospection/scripts/geler_contacts_incident.py --date 2026-12-15 --motif "envoi non approuvé"
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path


def lire_csv(path: Path) -> tuple[list[str], list[dict[str, str]]]:
    with path.open(newline="", encoding="utf-8-sig") as f:
        lecteur = csv.DictReader(f)
        return list(lecteur.fieldnames or []), list(lecteur)


def ecrire_csv(path: Path, colonnes: list[str], lignes: list[dict[str, str]]) -> None:
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=colonnes, lineterminator="\n")
        w.writeheader()
        for ligne in lignes:
            w.writerow({c: ligne.get(c, "") for c in colonnes})


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--date", required=True, help="Date du journal des envois (AAAA-MM-JJ)")
    parser.add_argument("--motif", default="envoi non approuvé par le board", help="Motif inscrit dans les notes")
    args = parser.parse_args()

    racine = Path(__file__).resolve().parents[2]
    journal_path = racine / "prospection" / "envois" / f"journal-{args.date}.csv"
    _, journal = lire_csv(journal_path)
    cibles = {
        (l.get("commune", "").strip(), l.get("nom", "").strip())
        for l in journal
        if l.get("resultat") == "envoye"
    }
    if not cibles:
        print("Aucun destinataire en succès dans le journal.", file=sys.stderr)
        return 1

    horodatage = dt.datetime.now().astimezone().isoformat(timespec="seconds")
    pauses = 0
    for dossier in sorted((racine / "prospection").iterdir()):
        chemin = dossier / "suivi-prospects.csv"
        if not dossier.is_dir() or not chemin.exists():
            continue
        colonnes, lignes = lire_csv(chemin)
        modifie = False
        for ligne in lignes:
            if (dossier.name, ligne["nom"].strip()) not in cibles:
                continue
            ligne["statut"] = "en_pause"
            ligne["etape"] = "prospection"
            ligne["date_dernier_contact"] = ""
            ligne["canal"] = ""
            ligne["prochaine_action"] = ""
            ligne["date_prochaine_action"] = ""
            marqueur = f"GEL OUTBOUND ({args.date}, {args.motif}) : ne pas relancer"
            note = (ligne.get("notes") or "").strip()
            if marqueur not in note:
                ligne["notes"] = (note + " ; " if note else "") + f"{marqueur} — mis en pause le {horodatage}."
            modifie = True
            pauses += 1
        if modifie:
            ecrire_csv(chemin, colonnes, lignes)
            print(f"Mis à jour : {chemin.relative_to(racine)}")

    print(f"{pauses} contact(s) mis en pause.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
