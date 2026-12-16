#!/usr/bin/env python3
"""Recalcule pipeline.md depuis restaurants-cibles.csv + suivi-prospects.csv
et vérifie l'intégrité du suivi (mini-CRM fichier de la prospection Bipcarte).

Usage :
    python3 prospection/scripts/maj_pipeline.py
    python3 prospection/scripts/maj_pipeline.py --today 2026-12-14
    python3 prospection/scripts/maj_pipeline.py --init   # crée les lignes manquantes

Python stdlib uniquement. Sortie : prospection/<commune>/pipeline.md
Code retour 1 si un contrôle d'intégrité échoue (pipeline.md n'est pas modifié).
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path

STATUTS = [
    "a_appeler",
    "appele",
    "contacte_email",
    "relance_1",
    "relance_2",
    "relance_3",
    "rdv",
    "demo",
    "signe",
    "injoignable",
    "refuse",
    "pas_cible",
]
STATUTS_TERMINAUX = {"signe", "refuse", "pas_cible"}
STATUTS_ACTIFS = [s for s in STATUTS if s not in STATUTS_TERMINAUX]
# Statuts de la séquence outbound écrit (e-mail / DM Instagram, protocole Hostinger + approbation Paperclip) :
# J0 contacte_email → J+3 relance_1 → J+7 relance_2 → J+14 relance_3 → injoignable.
STATUTS_ECRIT = ["contacte_email", "relance_1", "relance_2", "relance_3"]
CANAUX_ECRIT = {"email", "instagram_dm"}
# Statuts qui suivent un premier contact : conversions et fins de séquence.
# La cohorte écrite est définie par le canal (email/instagram_dm), pas par le seul statut :
# un prospect passé à `rdv`/`demo`/`signe` reste un contact écrit.
STATUTS_APRES_CONTACT = ["appele", "injoignable", "rdv", "demo", "signe"]
STATUTS_RDV_PLUS = ["rdv", "demo", "signe"]
ETAPES = [
    "prospection",
    "contact",
    "rdv",
    "demo",
    "signe",
    "clos",
    "hors_cible",
]
# Étape macro attendue à la création / lors d'un changement de statut (indicatif,
# l'étape saisie par le board reste libre parmi ETAPES).
ETAPE_PAR_STATUT = {
    "a_appeler": "prospection",
    "appele": "contact",
    "contacte_email": "contact",
    "relance_1": "contact",
    "relance_2": "contact",
    "relance_3": "contact",
    "injoignable": "contact",
    "rdv": "rdv",
    "demo": "demo",
    "signe": "signe",
    "refuse": "clos",
    "pas_cible": "hors_cible",
}
CANAUX = ["appel", "email", "instagram_dm", "visite"]

COLONNES_SUIVI = [
    "nom",
    "telephone",
    "score_priorite",
    "statut",
    "etape",
    "date_dernier_contact",
    "canal",
    "prochaine_action",
    "date_prochaine_action",
    "levier",
    "objections",
    "notes",
    "source_url",
]


def lire_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def ecrire_suivi(path: Path, lignes: list[dict[str, str]]) -> None:
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=COLONNES_SUIVI, lineterminator="\n")
        writer.writeheader()
        for ligne in lignes:
            writer.writerow({c: ligne.get(c, "") for c in COLONNES_SUIVI})


def init_lignes_manquantes(references: list[dict[str, str]], suivi: list[dict[str, str]]) -> int:
    connus = {ligne["nom"] for ligne in suivi}
    ajoutees = 0
    for ref in references:
        if ref["nom"] in connus:
            continue
        score = ref.get("score_priorite", "").strip()
        statut = "pas_cible" if score == "C" else "a_appeler"
        suivi.append(
            {
                "nom": ref["nom"],
                "telephone": ref.get("telephone", ""),
                "score_priorite": score,
                "statut": statut,
                "etape": ETAPE_PAR_STATUT[statut],
                "date_dernier_contact": "",
                "canal": "",
                "prochaine_action": "",
                "date_prochaine_action": "",
                "levier": "",
                "objections": "",
                "notes": "",
                "source_url": ref.get("source_url", ""),
            }
        )
        ajoutees += 1
    return ajoutees


def date_valide(valeur: str) -> bool:
    try:
        dt.date.fromisoformat(valeur)
        return True
    except ValueError:
        return False


def controler_dates(dernier: str, prochaine: str) -> list[str]:
    """Contrôles purs des deux dates d'une ligne de suivi (messages sans le nom)."""
    erreurs: list[str] = []
    for champ, valeur in (("date_dernier_contact", dernier), ("date_prochaine_action", prochaine)):
        valeur = (valeur or "").strip()
        if valeur and not date_valide(valeur):
            erreurs.append(f"{champ} invalide « {valeur} » (format AAAA-MM-JJ)")
    dernier = (dernier or "").strip()
    prochaine = (prochaine or "").strip()
    if date_valide(dernier) and date_valide(prochaine):
        if dt.date.fromisoformat(prochaine) < dt.date.fromisoformat(dernier):
            erreurs.append(
                f"date_prochaine_action ({prochaine}) antérieure à date_dernier_contact ({dernier})"
            )
    return erreurs


def controler(
    references: list[dict[str, str]], suivi: list[dict[str, str]]
) -> list[str]:
    erreurs: list[str] = []
    refs_par_nom = {r["nom"]: r for r in references}

    noms = [ligne.get("nom", "") for ligne in suivi]
    doublons = sorted({n for n in noms if noms.count(n) > 1 and n})
    if doublons:
        erreurs.append(f"Doublons dans suivi-prospects.csv : {', '.join(doublons)}")

    for nom in refs_par_nom:
        if nom not in noms:
            erreurs.append(f"Ligne perdue (présente dans restaurants-cibles.csv, absente du suivi) : {nom}")

    for ligne in suivi:
        nom = ligne.get("nom", "") or "(sans nom)"
        if nom not in refs_par_nom:
            erreurs.append(f"Ligne orpheline (absente de restaurants-cibles.csv) : {nom}")
            continue
        ref = refs_par_nom[nom]

        statut = ligne.get("statut", "").strip()
        if statut not in STATUTS:
            erreurs.append(f"{nom} : statut invalide « {statut} » (attendu : {', '.join(STATUTS)})")

        etape = ligne.get("etape", "").strip()
        if etape not in ETAPES:
            erreurs.append(f"{nom} : étape invalide « {etape} » (attendu : {', '.join(ETAPES)})")

        canal = ligne.get("canal", "").strip()
        if canal and canal not in CANAUX:
            erreurs.append(f"{nom} : canal invalide « {canal} » (attendu : {', '.join(CANAUX)})")

        if statut in STATUTS_ECRIT:
            if canal not in CANAUX_ECRIT:
                erreurs.append(
                    f"{nom} : statut « {statut} » exige un canal parmi {', '.join(sorted(CANAUX_ECRIT))} "
                    f"(canal actuel : {canal or 'vide'})"
                )
            if not ligne.get("date_dernier_contact", "").strip():
                erreurs.append(f"{nom} : statut « {statut} » exige date_dernier_contact")

        score = ligne.get("score_priorite", "").strip()
        if score != ref.get("score_priorite", "").strip():
            erreurs.append(
                f"{nom} : score_priorite modifié ({score!r} vs {ref.get('score_priorite', '').strip()!r})"
            )

        telephone = ligne.get("telephone", "").strip()
        telephone_ref = ref.get("telephone", "").strip()
        if telephone != telephone_ref:
            if not ligne.get("notes", "").strip():
                erreurs.append(
                    f"{nom} : téléphone modifié sans note (source {telephone_ref!r} → suivi {telephone!r})"
                )

        dernier = ligne.get("date_dernier_contact", "").strip()
        prochaine = ligne.get("date_prochaine_action", "").strip()
        for erreur_date in controler_dates(dernier, prochaine):
            erreurs.append(f"{nom} : {erreur_date}")

    return erreurs


def fmt(valeur: str) -> str:
    valeur = (valeur or "").strip()
    return valeur.replace("|", "\\|") if valeur else "—"


def titre_commune(slug: str) -> str:
    """Titre lisible du pipeline : nom du dossier avec la casse d'origine du slug."""
    exceptions = {
        "saint-medard-en-jalles": "Saint-Médard-en-Jalles (33160)",
        "bordeaux-bacalan": "Bordeaux Bacalan (33300)",
        "bordeaux-ginko": "Bordeaux Ginko (33300)",
    }
    if slug in exceptions:
        return exceptions[slug]
    morceaux = []
    for mot in slug.split("-"):
        morceaux.append(exceptions.get(mot, mot.capitalize()))
    return " ".join(morceaux)


def construire_pipeline(
    references: list[dict[str, str]],
    suivi: list[dict[str, str]],
    today: dt.date,
    commune: str = "saint-medard-en-jalles",
) -> str:
    refs_par_nom = {r["nom"]: r for r in references}
    total = len(suivi)
    comptes = {s: 0 for s in STATUTS}
    for ligne in suivi:
        comptes[ligne["statut"].strip()] += 1

    actifs = total - comptes["pas_cible"]

    def est_ecrit(ligne: dict[str, str]) -> bool:
        return ligne.get("canal", "").strip() in CANAUX_ECRIT

    # Cohortes calculées une seule fois : disjointes par le canal.
    # - écrit : canal email/instagram_dm et statut post-contact (séquence ou converti)
    # - appel : tout autre canal (appel, visite ou vide) avec un statut post-contact
    ecrit_lignes = [
        ligne
        for ligne in suivi
        if est_ecrit(ligne) and ligne["statut"].strip() in STATUTS_ECRIT + STATUTS_APRES_CONTACT
    ]
    appel_lignes = [
        ligne
        for ligne in suivi
        if not est_ecrit(ligne) and ligne["statut"].strip() in STATUTS_APRES_CONTACT
    ]
    ecrits = len(ecrit_lignes)
    appeles = len(appel_lignes)
    rdv_plus = comptes["rdv"] + comptes["demo"] + comptes["signe"]
    rdv_ecrit = sum(1 for ligne in ecrit_lignes if ligne["statut"].strip() in STATUTS_RDV_PLUS)
    rdv_appel = sum(1 for ligne in appel_lignes if ligne["statut"].strip() in STATUTS_RDV_PLUS)
    demo_plus = comptes["demo"] + comptes["signe"]

    def pct(num: int, den: int) -> str:
        if den == 0:
            return "—"
        return f"{num * 100 / den:.1f} %"

    lignes = []
    lignes.append(f"# Pipeline de prospection — {titre_commune(commune)}")
    lignes.append("")
    lignes.append(
        f"Généré le {today.isoformat()} par `prospection/scripts/maj_pipeline.py` "
        "depuis `restaurants-cibles.csv` et `suivi-prospects.csv` — ne pas éditer à la main."
    )
    lignes.append("")
    lignes.append("## Vue d'ensemble")
    lignes.append("")
    lignes.append(f"- Prospects au total : **{total}** (dont hors cible `pas_cible` : {comptes['pas_cible']})")
    lignes.append(f"- Prospects actifs (hors `pas_cible`) : **{actifs}**")
    lignes.append("")
    lignes.append("| Statut | Nombre | Part des actifs |")
    lignes.append("|---|---:|---:|")
    for statut in STATUTS:
        part = pct(comptes[statut], actifs) if statut != "pas_cible" else "—"
        lignes.append(f"| {statut} | {comptes[statut]} | {part} |")
    lignes.append("")
    lignes.append("### Taux de conversion (sur les prospects actifs)")
    lignes.append("")
    lignes.append("| Étape | Définition | Nombre | Taux |")
    lignes.append("|---|---|---:|---:|")
    lignes.append(
        f"| Appelés | canal hors `email`/`instagram_dm`, statut `appele`, `rdv`, `demo`, `signe` ou `injoignable` | {appeles} | {pct(appeles, actifs)} |"
    )
    lignes.append(
        f"| Contactés par écrit | canal `email` ou `instagram_dm`, statut de la séquence écrite ou converti (`appele`, `rdv`, `demo`, `signe`, `injoignable`) | {ecrits} | {pct(ecrits, actifs)} |"
    )
    lignes.append(
        f"| Contactés (appel ou écrit) | union des deux lignes ci-dessus | {appeles + ecrits} | {pct(appeles + ecrits, actifs)} |"
    )
    lignes.append(f"| RDV obtenus | statut `rdv`, `demo` ou `signe` | {rdv_plus} | {pct(rdv_plus, actifs)} |")
    lignes.append(f"| Démos faites | statut `demo` ou `signe` | {demo_plus} | {pct(demo_plus, actifs)} |")
    lignes.append(f"| Signés | statut `signe` | {comptes['signe']} | {pct(comptes['signe'], actifs)} |")
    lignes.append("")
    lignes.append(
        f"Taux appel → RDV : {pct(rdv_appel, appeles)} · écrit → RDV : {pct(rdv_ecrit, ecrits)} · "
        f"RDV → démo : {pct(demo_plus, rdv_plus)} · démo → signé : {pct(comptes['signe'], demo_plus)}"
    )
    lignes.append("")

    # Actions datées
    echeances = []
    for ligne in suivi:
        if ligne["statut"] in STATUTS_TERMINAUX:
            continue
        date_action = ligne.get("date_prochaine_action", "").strip()
        if not date_action:
            continue
        jour = dt.date.fromisoformat(date_action)
        if jour <= today:
            echeances.append((jour, ligne))
    echeances.sort(key=lambda t: t[0])

    en_retard = [(j, l) for j, l in echeances if j < today]
    du_jour = [(j, l) for j, l in echeances if j == today]

    lignes.append("## Actions du jour et en retard")
    lignes.append("")
    if not echeances:
        lignes.append("Aucune action datée à échéance aujourd'hui ou en retard.")
        lignes.append("")
    for titre, groupe in (("En retard", en_retard), ("Aujourd'hui", du_jour)):
        lignes.append(f"### {titre} ({len(groupe)})")
        lignes.append("")
        if not groupe:
            lignes.append("_Aucune._")
            lignes.append("")
            continue
        lignes.append("| Échéance | Nom | Statut | Téléphone | Prochaine action | Notes |")
        lignes.append("|---|---|---|---|---|---|")
        for jour, ligne in groupe:
            lignes.append(
                "| {ech} | {nom} | {statut} | {tel} | {action} | {notes} |".format(
                    ech=jour.isoformat(),
                    nom=fmt(ligne["nom"]),
                    statut=fmt(ligne["statut"]),
                    tel=fmt(ligne["telephone"]),
                    action=fmt(ligne["prochaine_action"]),
                    notes=fmt(ligne["notes"]),
                )
            )
        lignes.append("")

    # Top 10 à appeler
    a_appeler = [ligne for ligne in suivi if ligne["statut"] == "a_appeler"]
    top = sorted(
        a_appeler,
        key=lambda ligne: 0 if ligne.get("score_priorite", "").strip() == "A" else 1,
    )[:10]
    lignes.append("## Top 10 à appeler")
    lignes.append("")
    lignes.append(
        "Prospects au statut `a_appeler`, score A prioritaire, dans l'ordre de `restaurants-cibles.csv`."
    )
    lignes.append("")
    if not top:
        lignes.append("_Aucun prospect restant à appeler._")
        lignes.append("")
    else:
        lignes.append("| # | Nom | Score | Type | Téléphone | Note / avis | Signal clé |")
        lignes.append("|---:|---|---|---|---|---|---|")
        for index, ligne in enumerate(top, start=1):
            ref = refs_par_nom.get(ligne["nom"], {})
            note = ref.get("note_avis", "") or "n/v"
            nb = ref.get("nb_avis", "") or "n/v"
            lignes.append(
                "| {i} | {nom} | {score} | {type_cuisine} | {tel} | {note} / {nb} | {signaux} |".format(
                    i=index,
                    nom=fmt(ligne["nom"]),
                    score=fmt(ligne.get("score_priorite", "")),
                    type_cuisine=fmt(ref.get("type_cuisine", "")),
                    tel=fmt(ligne["telephone"]),
                    note=fmt(note),
                    nb=fmt(nb),
                    signaux=fmt(ref.get("signaux", "")),
                )
            )
        lignes.append("")

    # Outbound écrit en cours (séquence J0 / J+3 / J+7 / J+14)
    ecrit_en_cours = [ligne for ligne in suivi if ligne["statut"].strip() in STATUTS_ECRIT]
    ecrit_en_cours.sort(
        key=lambda ligne: (
            ligne.get("date_prochaine_action", "").strip() or "9999-99-99",
            ligne["nom"],
        )
    )
    lignes.append("## Outbound écrit en cours (e-mail / DM Instagram)")
    lignes.append("")
    lignes.append(
        "Prospects dans la séquence `contacte_email` → `relance_1` (J+3) → `relance_2` (J+7) → "
        "`relance_3` (J+14), triés par échéance de la prochaine action."
    )
    lignes.append("")
    if not ecrit_en_cours:
        lignes.append("_Aucun prospect dans la séquence écrite._")
        lignes.append("")
    else:
        lignes.append("| Nom | Score | Statut | Canal | Dernier contact | Prochaine action | Échéance | Téléphone |")
        lignes.append("|---|---|---|---|---|---|---|---|")
        for ligne in ecrit_en_cours:
            lignes.append(
                "| {nom} | {score} | {statut} | {canal} | {dernier} | {action} | {ech} | {tel} |".format(
                    nom=fmt(ligne["nom"]),
                    score=fmt(ligne.get("score_priorite", "")),
                    statut=fmt(ligne["statut"]),
                    canal=fmt(ligne.get("canal", "")),
                    dernier=fmt(ligne.get("date_dernier_contact", "")),
                    action=fmt(ligne.get("prochaine_action", "")),
                    ech=fmt(ligne.get("date_prochaine_action", "")),
                    tel=fmt(ligne["telephone"]),
                )
            )
        lignes.append("")

    # Journal des interactions
    interactions = [ligne for ligne in suivi if ligne.get("date_dernier_contact", "").strip()]
    interactions.sort(key=lambda ligne: ligne["date_dernier_contact"].strip(), reverse=True)
    lignes.append("## Journal des interactions")
    lignes.append("")
    if not interactions:
        lignes.append("Aucune interaction enregistrée à ce jour.")
        lignes.append("")
    else:
        lignes.append("| Date | Nom | Statut | Canal | Levier (ce qui a été dit) | Objections | Prochaine action | Échéance |")
        lignes.append("|---|---|---|---|---|---|---|---|")
        for ligne in interactions:
            lignes.append(
                "| {date} | {nom} | {statut} | {canal} | {levier} | {obj} | {action} | {ech} |".format(
                    date=fmt(ligne.get("date_dernier_contact", "")),
                    nom=fmt(ligne["nom"]),
                    statut=fmt(ligne["statut"]),
                    canal=fmt(ligne.get("canal", "")),
                    levier=fmt(ligne.get("levier", "")),
                    obj=fmt(ligne.get("objections", "")),
                    action=fmt(ligne.get("prochaine_action", "")),
                    ech=fmt(ligne.get("date_prochaine_action", "")),
                )
            )
        lignes.append("")

    lignes.append("## Intégrité")
    lignes.append("")
    lignes.append(
        f"- Contrôles OK : {total}/{len(references)} lignes du CSV source présentes, "
        "aucun doublon, statuts/étapes/canaux valides, scores et téléphones conformes au CSV source "
        "(un téléphone modifié exige une note), statuts écrits (`contacte_email`, `relance_1`..`relance_3`) "
        "avec canal `email`/`instagram_dm` et date de dernier contact, dates cohérentes."
    )
    lignes.append("- Mise à jour : éditer `suivi-prospects.csv` puis relancer `python3 prospection/scripts/maj_pipeline.py`.")
    lignes.append("")
    return "\n".join(lignes)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--commune",
        default="saint-medard-en-jalles",
        help="Dossier sous prospection/ (défaut : saint-medard-en-jalles)",
    )
    parser.add_argument(
        "--today",
        default=None,
        help="Date de référence AAAA-MM-JJ (défaut : aujourd'hui)",
    )
    parser.add_argument(
        "--init",
        action="store_true",
        help="Créer dans suivi-prospects.csv les lignes manquantes (statut a_appeler, ou pas_cible si score C)",
    )
    args = parser.parse_args()

    racine = Path(__file__).resolve().parents[2]
    dossier = racine / "prospection" / args.commune
    chemin_reference = dossier / "restaurants-cibles.csv"
    chemin_suivi = dossier / "suivi-prospects.csv"
    chemin_pipeline = dossier / "pipeline.md"

    if not chemin_reference.exists():
        print(f"Erreur : {chemin_reference} introuvable.", file=sys.stderr)
        return 1

    references = lire_csv(chemin_reference)

    if not chemin_suivi.exists():
        if not args.init:
            print(
                f"Erreur : {chemin_suivi} introuvable. Lancer avec --init pour l'initialiser.",
                file=sys.stderr,
            )
            return 1
        suivi: list[dict[str, str]] = []
    else:
        suivi = lire_csv(chemin_suivi)
        for ligne in suivi:
            for colonne in COLONNES_SUIVI:
                ligne.setdefault(colonne, "")

    if args.init:
        ajoutees = init_lignes_manquantes(references, suivi)
        ecrire_suivi(chemin_suivi, suivi)
        print(f"Initialisation : {ajoutees} ligne(s) ajoutée(s) dans {chemin_suivi}.")

    today = dt.date.fromisoformat(args.today) if args.today else dt.date.today()

    erreurs = controler(references, suivi)
    if erreurs:
        print(f"ÉCHEC des contrôles d'intégrité ({len(erreurs)} erreur(s)) :", file=sys.stderr)
        for erreur in erreurs:
            print(f"  - {erreur}", file=sys.stderr)
        return 1

    contenu = construire_pipeline(references, suivi, today, commune=args.commune)
    chemin_pipeline.write_text(contenu, encoding="utf-8")

    comptes: dict[str, int] = {}
    for ligne in suivi:
        comptes[ligne["statut"]] = comptes.get(ligne["statut"], 0) + 1
    resume = ", ".join(f"{s}={comptes.get(s, 0)}" for s in STATUTS)
    print(f"OK : {len(suivi)} prospects — {resume}")
    print(f"Pipeline écrit : {chemin_pipeline}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
