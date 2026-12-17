#!/usr/bin/env python3
"""Génère le lot de reprise post-go/no-go (go/no-go COM-31 du 28/12/2026).

Ne lit que les CSV de prospection et n'envoie rien. Écrit :
- prospection/envois/<date>-plan-reprise.json : lot unique soumis à l'approbation
  explicite du board (liste des A à appeler + exclus en pause) ;
- prospection/lot-reprise-<date>.md : version lisible du lot.

Aucun envoi d'email automatique : tout message passerait par le protocole en
vigueur (`prospection/PROTOCOLE_ENVOI_EMAILS.md` + `gestion_brouillons_mail_hostinger.py` :
brouillon Hostinger → carte d'approbation Paperclip → envoi après accord humain).
Aucun A à appeler ne dispose aujourd'hui d'adresse professionnelle conforme : les
adresses grand public sont refusées par le protocole et retirées des CSV.

Le gel outbound (`outbound-gel.json`) reste actif tant que le board ne l'a pas levé.

Usage :
    python3 prospection/scripts/generer_lot_reprise.py --date 2026-12-28

Python stdlib uniquement.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import sys
from pathlib import Path

DOSSIER_SCRIPTS = Path(__file__).resolve().parent
if str(DOSSIER_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(DOSSIER_SCRIPTS))

from crm_schema import est_email_professionnel  # noqa: E402  (import après ajustement de sys.path)

INTERACTION_DECISION = "eb8128a3-f52b-480a-9bd5-1e660256d291"


def lire(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--date", default="2026-12-28", help="Date de reprise visée (AAAA-MM-JJ)")
    args = parser.parse_args()
    date_reprise = dt.date.fromisoformat(args.date)
    annee_iso, semaine_iso, _ = date_reprise.isocalendar()

    racine = Path(__file__).resolve().parents[2]
    base = racine / "prospection"

    appels: list[dict[str, str]] = []
    envois: list[dict[str, str]] = []
    exclus: list[dict[str, str]] = []
    for dossier in sorted(base.iterdir()):
        chemin_ref = dossier / "restaurants-cibles.csv"
        chemin_suivi = dossier / "suivi-prospects.csv"
        if not dossier.is_dir() or not chemin_ref.exists() or not chemin_suivi.exists():
            continue
        refs = {r["nom"]: r for r in lire(chemin_ref)}
        for ligne in lire(chemin_suivi):
            ref = refs.get(ligne["nom"], {})
            score = (ligne.get("score_priorite") or ref.get("score_priorite") or "").strip()
            statut = (ligne.get("statut") or "").strip()
            if statut == "en_pause":
                exclus.append({"commune": dossier.name, "nom": ligne["nom"], "score": score, "motif": "en_pause — décision board 15/12 : ne rien renvoyer"})
                continue
            if statut != "a_appeler" or score != "A":
                continue
            email = (ref.get("email") or "").strip()
            appels.append(
                {
                    "commune": dossier.name,
                    "nom": ligne["nom"],
                    "type_cuisine": ref.get("type_cuisine", ""),
                    "telephone": ref.get("telephone", ""),
                    "note_avis": ref.get("note_avis", ""),
                    "nb_avis": ref.get("nb_avis", ""),
                    # Jamais d'adresse grand public dans le dépôt ni dans le lot.
                    "email": email if est_email_professionnel(email) else "",
                }
            )

    appels.sort(key=lambda x: x["commune"])
    lot = {
        "date": date_reprise.isoformat(),
        "semaine": f"{annee_iso}-W{semaine_iso:02d}",
        "statut": "brouillon — non approuvé — aucun envoi, aucun appel",
        "expediteur": "demo@bipcarte.fr",
        "objet_commun": "Commander à table par QR code, sans app",
        "condition_reprise": (
            "1) go/no-go du board sur COM-31 (staging) le 2026-12-28 ; "
            "2) lever explicite du gel outbound (prospection/outbound-gel.json gele: false + référence de la décision) ; "
            "3) approbation explicite de ce lot unique par le board (commentaire Paperclip). "
            "Aucun envoi, aucun appel, aucune planification dans le CRM avant ces trois points."
        ),
        "references": {
            "go_no_go": "COM-31",
            "decision_board": f"COM-137 interaction {INTERACTION_DECISION} (2026-12-15)",
        },
        "approbation": {
            "statut": "en_attente",
            "par": None,
            "reference": None,
            "date": None,
            "consigne": (
                "Ne passer a statut=approuve qu'après décision explicite du board, avec la référence du "
                "commentaire Paperclip ou de l'interaction approuvée."
            ),
        },
        "envois": envois,
        "appels_a_traiter": appels,
        "exclus": exclus,
        "protocole_envoi": (
            "Aucun envoi direct : tout email passe par gestion_brouillons_mail_hostinger.py "
            "(brouillon Hostinger → carte d'approbation Paperclip human_only → envoi après accord humain) "
            "et par le verrou global (outbound-gel.json + autorisation-envoi.json). "
            "Adresses professionnelles uniquement ; les adresses grand public sont refusées."
        ),
    }

    chemin_json = base / "envois" / f"{date_reprise.isoformat()}-plan-reprise.json"
    chemin_json.parent.mkdir(parents=True, exist_ok=True)
    chemin_json.write_text(json.dumps(lot, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    md: list[str] = []
    md.append("# Lot de reprise post-go/no-go — 2026-12-28")
    md.append("")
    md.append(
        "Brouillon préparé le 2026-12-16 par `prospection/scripts/generer_lot_reprise.py`. **Rien n'est envoyé, "
        "rien n'est planifié dans le CRM** : le gel outbound est actif (`prospection/outbound-gel.json`, "
        "`gele: true`) et le lot attend une **approbation explicite du board**."
    )
    md.append("")
    md.append("## Conditions de départ (les trois sont nécessaires)")
    md.append("")
    md.append("1. **Go du board sur COM-31** (validation du staging) le **2026-12-28**.")
    md.append("2. **Levée explicite du gel** (`gele: false` + référence de la décision du board).")
    md.append("3. **Approbation de ce lot unique** : bloc `approbation` du JSON passé à `statut: approuve` avec `par`, `reference` (commentaire Paperclip) et `date`.")
    md.append("")
    md.append("## Emails — aucun dans ce lot")
    md.append("")
    md.append(
        "Aucun prospect A à appeler n'a d'adresse email **professionnelle** publique : les adresses grand public "
        "sont refusées par le protocole (`gestion_brouillons_mail_hostinger.py`) et retirées du dépôt. "
        "Tout email futur suivra le protocole unique : `gestion_brouillons_mail_hostinger.py` (brouillon "
        "Hostinger → carte d'approbation Paperclip → envoi après accord humain), jamais un envoi direct."
    )
    md.append("")
    md.append(f"## Contacts A à traiter par appel ({len(appels)})")
    md.append("")
    md.append("| # | Commune | Nom | Type | Téléphone | Note / avis |")
    md.append("|---:|---|---|---|---|---|")
    for i, a in enumerate(appels, start=1):
        md.append(f"| {i} | {a['commune']} | {a['nom']} | {a['type_cuisine']} | {a['telephone']} | {a['note_avis']} / {a['nb_avis']} |")
    md.append("")
    md.append("Script d'appel 30 s et objections : `prospection/saint-medard-en-jalles/kit-approche.md`. Rappels : pas de prix improvisé (grille COM-134), pas de lien staging, démo en direct.")
    md.append("")
    md.append(f"## Exclus du lot — en pause, ne rien renvoyer ({len(exclus)})")
    md.append("")
    md.append("Décision board du 15/12 (interaction `eb8128a3-f52b-480a-9bd5-1e660256d291`) : aucune relance, aucun message.")
    md.append("")
    md.append("| Commune | Nom | Score |")
    md.append("|---|---|---|")
    for x in exclus:
        md.append(f"| {x['commune']} | {x['nom']} | {x['score']} |")
    md.append("")

    chemin_md = base / f"lot-reprise-{date_reprise.isoformat()}.md"
    chemin_md.write_text("\n".join(md), encoding="utf-8")
    print(f"Lot écrit : {chemin_json.relative_to(racine)} ({len(envois)} emails, {len(appels)} appels, {len(exclus)} exclus)")
    print(f"Version lisible : {chemin_md.relative_to(racine)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
