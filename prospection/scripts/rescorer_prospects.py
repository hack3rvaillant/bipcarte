#!/usr/bin/env python3
"""Applique une décision de re-scoring A/B/C aux CSV d'une commune.

Lit un fichier de décisions CSV (commune,nom,ancien_score,nouveau_score,motif),
vérifie chaque ligne (prospect existant, score actuel = ancien_score), met à jour
restaurants-cibles.csv (score_priorite + date_verif) et suivi-prospects.csv
(score_priorite, statut/etape si le prospect n'a jamais été contacté, note tracée),
puis écrit un journal prospection/<commune>/re-scoring-<date>.md.

Usage :
    python3 prospection/scripts/rescorer_prospects.py --decisions prospection/rescoring/2026-12-15.csv
    python3 prospection/scripts/rescorer_prospects.py --decisions ... --audit

Python stdlib uniquement. Refuse d'écrire si une ligne ne correspond à aucun prospect.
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


ETAPE_PAR_SCORE = {"A": "prospection", "B": "prospection", "C": "hors_cible"}
STATUT_PAR_SCORE = {"A": "a_appeler", "B": "a_appeler", "C": "pas_cible"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--decisions", required=True, help="CSV commune,nom,ancien_score,nouveau_score,motif")
    parser.add_argument("--date", default=None, help="Date d'application AAAA-MM-JJ (défaut : aujourd'hui)")
    parser.add_argument("--audit", action="store_true", help="N'écrit rien, vérifie seulement")
    args = parser.parse_args()

    racine = Path(__file__).resolve().parents[2]
    date_app = args.date or dt.date.today().isoformat()
    decision_path = Path(args.decisions)
    if not decision_path.is_absolute():
        decision_path = racine / args.decisions
    if not decision_path.exists():
        print(f"Décisions introuvables : {decision_path}", file=sys.stderr)
        return 1
    _, decisions = lire_csv(decision_path)
    for d in decisions:
        if d.get("nouveau_score") not in ("A", "B", "C") or d.get("ancien_score") not in ("A", "B", "C"):
            print(f"Score invalide dans les décisions : {d}", file=sys.stderr)
            return 1

    par_commune: dict[str, list[dict[str, str]]] = {}
    for d in decisions:
        par_commune.setdefault(d["commune"], []).append(d)

    for slug, items in par_commune.items():
        dossier = racine / "prospection" / slug
        chemin_ref = dossier / "restaurants-cibles.csv"
        chemin_suivi = dossier / "suivi-prospects.csv"
        if not chemin_ref.exists() or not chemin_suivi.exists():
            print(f"Commune inconnue ou incomplète : {slug}", file=sys.stderr)
            return 1
        col_ref, refs = lire_csv(chemin_ref)
        col_suivi, suivis = lire_csv(chemin_suivi)
        refs_par_nom = {r["nom"]: r for r in refs}
        suivis_par_nom = {s["nom"]: s for s in suivis}
        journal = []
        modifie = False
        for d in items:
            nom = d["nom"]
            ref = refs_par_nom.get(nom)
            suivi = suivis_par_nom.get(nom)
            if ref is None or suivi is None:
                print(f"{slug} : prospect introuvable « {nom} »", file=sys.stderr)
                return 1
            if (
                ref["score_priorite"].strip() == d["nouveau_score"].strip()
                and suivi.get("score_priorite", "").strip() == d["nouveau_score"].strip()
            ):
                # Idempotence : une décision déjà appliquée est un no-op, sans doublon de note.
                print(f"[déjà appliqué] {slug} | {nom} : {d['nouveau_score']}")
                continue
            if ref["score_priorite"].strip() != d["ancien_score"].strip():
                print(
                    f"{slug} : {nom} a le score {ref['score_priorite']!r}, pas {d['ancien_score']!r} (décision obsolète)",
                    file=sys.stderr,
                )
                return 1
            journal.append((nom, d["ancien_score"], d["nouveau_score"], d["motif"].strip()))
            if args.audit:
                print(f"[audit] {slug} | {nom} : {d['ancien_score']} → {d['nouveau_score']} — {d['motif']}")
                continue
            modifie = True
            ref["score_priorite"] = d["nouveau_score"]
            ref["date_verif"] = date_app
            suivi["score_priorite"] = d["nouveau_score"]
            # On ne réécrit statut/étape que si le prospect n'a jamais été contacté.
            if (
                suivi["statut"] in ("a_appeler", "pas_cible")
                and not (suivi.get("date_dernier_contact") or "").strip()
            ):
                suivi["statut"] = STATUT_PAR_SCORE[d["nouveau_score"]]
                suivi["etape"] = ETAPE_PAR_SCORE[d["nouveau_score"]]
            marque = f"Re-scoré {d['ancien_score']}→{d['nouveau_score']} le {date_app} : {d['motif'].strip()}"
            note = (suivi.get("notes") or "").strip()
            suivi["notes"] = f"{note} ; {marque}" if note else marque
        if args.audit or not modifie:
            continue
        ecrire_csv(chemin_ref, col_ref, refs)
        ecrire_csv(chemin_suivi, col_suivi, suivis)
        lignes_md = [
            f"# Re-scoring — {slug} ({date_app})",
            "",
            "Appliqué par `prospection/scripts/rescorer_prospects.py` depuis "
            f"`{decision_path.relative_to(racine) if decision_path.is_relative_to(racine) else decision_path.name}`.",
            "Règle : A = indépendant, restauration rapide sur place/à emporter, 20+ avis, pas de commande en ligne/QR, "
            "téléphone et adresse vérifiés ; B = indépendant, cible plausible mais signal manquant ; "
            "C = chaîne/franchise ou hors cible (restaurant assis, buffet, bar, traiteur).",
            "",
            "| Prospect | Avant | Après | Motif |",
            "|---|---|---|---|",
            *[f"| {nom} | {a} | {b} | {m} |" for nom, a, b, m in journal],
            "",
        ]
        (dossier / f"re-scoring-{date_app}.md").write_text("\n".join(lignes_md), encoding="utf-8")
        print(f"{slug} : {len(journal)} prospect(s) re-scoré(s) → {dossier / f're-scoring-{date_app}.md'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
