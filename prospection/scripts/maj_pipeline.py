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

DOSSIER_SCRIPTS = Path(__file__).resolve().parent
if str(DOSSIER_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(DOSSIER_SCRIPTS))

from crm_schema import (  # noqa: E402  (import après ajustement de sys.path)
    CANAUX,
    CANAUX_ECRIT,
    COLONNES_SUIVI,
    ETAPE_PAR_STATUT,
    ETAPES,
    STATUTS,
    STATUTS_ACTIFS,
    STATUTS_APRES_CONTACT,
    STATUTS_ECRIT,
    STATUTS_RDV_PLUS,
    STATUTS_TERMINAUX,
)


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
                "email": ref.get("email", ""),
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

        email = ligne.get("email", "").strip()
        email_ref = ref.get("email", "").strip()
        if email and email_ref and email != email_ref:
            erreurs.append(f"{nom} : email différent du CSV source ({email!r} vs {email_ref!r})")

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
        "eysines": "Eysines (33320)",
        "le-haillan": "Le Haillan (33185)",
        "saint-aubin-de-medoc": "Saint-Aubin-de-Médoc (33160)",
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
        "aucun doublon, statuts/étapes/canaux valides, scores, téléphones et emails conformes au CSV source "
        "(un téléphone modifié exige une note), statuts écrits (`contacte_email`, `relance_1`..`relance_3`) "
        "avec canal `email`/`instagram_dm` et date de dernier contact, dates cohérentes."
    )
    lignes.append("- Mise à jour : éditer `suivi-prospects.csv` puis relancer `python3 prospection/scripts/maj_pipeline.py`.")
    lignes.append("")
    return "\n".join(lignes)


def construire_pipeline_global(
    communes: list[tuple[str, list[dict[str, str]], list[dict[str, str]]]],
    today: dt.date,
) -> str:
    """Vue consolidée de toutes les communes (commune, references, suivi)."""
    lignes_total: list[dict[str, str]] = []
    refs_total: list[dict[str, str]] = []
    for _, references, suivi in communes:
        refs_total.extend(references)
        lignes_total.extend(suivi)

    def pct(num: int, den: int) -> str:
        return "—" if den == 0 else f"{num * 100 / den:.1f} %"

    lignes: list[str] = []
    lignes.append("# Pipeline de prospection — vue consolidée de toutes les communes")
    lignes.append("")
    lignes.append(
        f"Généré le {today.isoformat()} par `prospection/scripts/maj_pipeline.py --global` "
        f"depuis {len(communes)} communes — ne pas éditer à la main."
    )
    lignes.append("")
    lignes.append("## Par commune")
    lignes.append("")
    lignes.append(
        "| Commune | Total | A | B | C | Actifs | a_appeler | en_pause | appele | contacte_email | "
        "relance_1 | relance_2 | relance_3 | injoignable | rdv | demo | signe | refuse | pas_cible |"
    )
    lignes.append(
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|"
    )
    for slug, references, suivi in communes:
        c = {s: 0 for s in STATUTS}
        for l in suivi:
            c[l["statut"].strip()] = c.get(l["statut"].strip(), 0) + 1
        sc = {s: 0 for s in ("A", "B", "C")}
        for r in references:
            cle = r.get("score_priorite", "").strip()
            sc[cle] = sc.get(cle, 0) + 1
        lignes.append(
            f"| {titre_commune(slug)} | {len(suivi)} | {sc['A']} | {sc['B']} | {sc['C']} | "
            f"{len(suivi) - c['pas_cible']} | {c['a_appeler']} | {c['en_pause']} | {c['appele']} | "
            f"{c['contacte_email']} | {c['relance_1']} | {c['relance_2']} | {c['relance_3']} | "
            f"{c['injoignable']} | {c['rdv']} | {c['demo']} | {c['signe']} | {c['refuse']} | {c['pas_cible']} |"
        )
    lignes.append("")

    comptes = {s: 0 for s in STATUTS}
    for l in lignes_total:
        comptes[l["statut"].strip()] = comptes.get(l["statut"].strip(), 0) + 1
    scores = {s: 0 for s in ("A", "B", "C")}
    for r in refs_total:
        k = r.get("score_priorite", "").strip()
        scores[k] = scores.get(k, 0) + 1
    total = len(lignes_total)
    actifs = total - comptes["pas_cible"]

    def est_ecrit(ligne: dict[str, str]) -> bool:
        return (ligne.get("canal") or "").strip() in CANAUX_ECRIT

    cohortes_contact = STATUTS_ECRIT + STATUTS_APRES_CONTACT
    ecrit_lignes = [l for l in lignes_total if est_ecrit(l) and l["statut"].strip() in cohortes_contact]
    appel_lignes = [l for l in lignes_total if not est_ecrit(l) and l["statut"].strip() in STATUTS_APRES_CONTACT]
    ecrits = len(ecrit_lignes)
    appeles = len(appel_lignes)
    contactes = appeles + ecrits
    rdv_plus = comptes["rdv"] + comptes["demo"] + comptes["signe"]
    rdv_ecrit = sum(1 for l in ecrit_lignes if l["statut"].strip() in STATUTS_RDV_PLUS)
    rdv_appel = sum(1 for l in appel_lignes if l["statut"].strip() in STATUTS_RDV_PLUS)
    demo_plus = comptes["demo"] + comptes["signe"]

    def joignable(ref: dict[str, str]) -> bool:
        tel = (ref.get("telephone") or "").strip()
        email = (ref.get("email") or "").strip()
        return (tel and tel not in ("non vérifié", "n/v")) or bool(email)

    refs_par_cle = {(slug, r["nom"]): r for slug, references, _ in communes for r in references}
    a_b_joignables = sum(
        1
        for slug, references, _ in communes
        for r in references
        if r.get("score_priorite", "").strip() in ("A", "B") and joignable(r)
    )

    lignes.append("## Vue d'ensemble")
    lignes.append("")
    lignes.append(f"- Établissements recensés : **{total}** — A : {scores['A']} · B : {scores['B']} · C : {scores['C']}")
    lignes.append(f"- Prospects actifs (hors `pas_cible`) : **{actifs}**")
    lignes.append(
        f"- Actionnables A+B joignables (téléphone vérifié ou email public) : **{a_b_joignables}**"
    )
    lignes.append("")
    lignes.append("| Statut | Nombre | Part des actifs |")
    lignes.append("|---|---:|---:|")
    for statut in STATUTS:
        part = pct(comptes[statut], actifs) if statut != "pas_cible" else "—"
        lignes.append(f"| {statut} | {comptes[statut]} | {part} |")
    lignes.append("")
    lignes.append("### Tunnel cumulé (sur les prospects actifs)")
    lignes.append("")
    lignes.append("| Étape | Nombre | Taux |")
    lignes.append("|---|---:|---:|")
    lignes.append(f"| Appelés | {appeles} | {pct(appeles, actifs)} |")
    lignes.append(f"| Contactés par écrit | {ecrits} | {pct(ecrits, actifs)} |")
    lignes.append(f"| Contactés (appel ou écrit) | {contactes} | {pct(contactes, actifs)} |")
    lignes.append(f"| RDV obtenus | {rdv_plus} | {pct(rdv_plus, actifs)} |")
    lignes.append(f"| Démos faites | {demo_plus} | {pct(demo_plus, actifs)} |")
    lignes.append(f"| Signés | {comptes['signe']} | {pct(comptes['signe'], actifs)} |")
    lignes.append("")
    lignes.append(
        f"Taux appel → RDV : {pct(rdv_appel, appeles)} · écrit → RDV : {pct(rdv_ecrit, ecrits)} · "
        f"RDV → démo : {pct(demo_plus, rdv_plus)} · démo → signé : {pct(comptes['signe'], demo_plus)}"
    )
    lignes.append("")

    # Semaine ISO en cours
    lundi = today - dt.timedelta(days=today.weekday())
    dimanche = lundi + dt.timedelta(days=6)
    annee_iso, semaine_iso, _ = today.isocalendar()
    contacts_semaine = []
    for l in lignes_total:
        d = (l.get("date_dernier_contact") or "").strip()
        if d and date_valide(d) and l["statut"].strip() in STATUTS_ECRIT + STATUTS_APRES_CONTACT:
            jour = dt.date.fromisoformat(d)
            if lundi <= jour <= dimanche:
                contacts_semaine.append(l)
    par_canal: dict[str, int] = {}
    for l in contacts_semaine:
        canal = (l.get("canal") or "non renseigné").strip() or "non renseigné"
        par_canal[canal] = par_canal.get(canal, 0) + 1
    en_attente = 0
    for l in lignes_total:
        if l["statut"] in STATUTS_TERMINAUX:
            continue
        d = (l.get("date_prochaine_action") or "").strip()
        if d and date_valide(d) and dt.date.fromisoformat(d) <= today:
            en_attente += 1

    lignes.append(
        f"## Cadence de la semaine — {annee_iso}-W{semaine_iso:02d} (du {lundi.isoformat()} au {dimanche.isoformat()})"
    )
    lignes.append("")
    lignes.append(f"- Contacts initiaux réalisés cette semaine : **{len(contacts_semaine)} / 25** (objectif COM-137)")
    if par_canal:
        detail = ", ".join(f"{canal}={n}" for canal, n in sorted(par_canal.items(), key=lambda t: -t[1]))
        lignes.append(f"- Détail par canal : {detail}")
    lignes.append(f"- Actions datées à échéance ou en retard : **{en_attente}**")
    lignes.append("")

    # Top 15 priorités A à contacter
    top = []
    for slug, _, suivi in communes:
        for l in suivi:
            if l["statut"] != "a_appeler" or l.get("score_priorite", "").strip() != "A":
                continue
            ref = refs_par_cle.get((slug, l["nom"]), {})
            top.append((slug, l, ref))
    lignes.append("## Top 15 priorités A à contacter")
    lignes.append("")
    lignes.append("| # | Commune | Nom | Type | Téléphone | Email | Note / avis |")
    lignes.append("|---:|---|---|---|---|---|---|")
    for i, (slug, l, ref) in enumerate(top[:15], start=1):
        lignes.append(
            "| {i} | {commune} | {nom} | {type} | {tel} | {email} | {note} / {nb} |".format(
                i=i,
                commune=fmt(titre_commune(slug)),
                nom=fmt(l["nom"]),
                type=fmt(ref.get("type_cuisine", "")),
                tel=fmt(l["telephone"]),
                email=fmt(ref.get("email", "")),
                note=fmt(ref.get("note_avis", "") or "n/v"),
                nb=fmt(ref.get("nb_avis", "") or "n/v"),
            )
        )
    lignes.append("")
    lignes.append(
        "Mise à jour : éditer `suivi-prospects.csv` de la commune puis relancer "
        "`python3 prospection/scripts/maj_pipeline.py --global`."
    )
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
    parser.add_argument(
        "--global",
        dest="global_",
        action="store_true",
        help="Vue consolidée de toutes les communes sous prospection/ → prospection/pipeline-global.md",
    )
    args = parser.parse_args()

    racine = Path(__file__).resolve().parents[2]

    if args.global_:
        today = dt.date.fromisoformat(args.today) if args.today else dt.date.today()
        communes: list[tuple[str, list[dict[str, str]], list[dict[str, str]]]] = []
        erreurs_total: list[str] = []
        for sous in sorted((racine / "prospection").iterdir()):
            chemin_ref = sous / "restaurants-cibles.csv"
            chemin_suiv = sous / "suivi-prospects.csv"
            if not sous.is_dir() or not chemin_ref.exists() or not chemin_suiv.exists():
                continue
            refs = lire_csv(chemin_ref)
            suivis = lire_csv(chemin_suiv)
            for ligne in suivis:
                for colonne in COLONNES_SUIVI:
                    ligne.setdefault(colonne, "")
            erreurs_total.extend(f"{sous.name} : {e}" for e in controler(refs, suivis))
            communes.append((sous.name, refs, suivis))
        if erreurs_total:
            print(f"ÉCHEC des contrôles d'intégrité ({len(erreurs_total)} erreur(s)) :", file=sys.stderr)
            for erreur in erreurs_total:
                print(f"  - {erreur}", file=sys.stderr)
            return 1
        contenu = construire_pipeline_global(communes, today)
        cible = racine / "prospection" / "pipeline-global.md"
        cible.write_text(contenu, encoding="utf-8")
        print(f"OK : {len(communes)} communes, {sum(len(s) for _, _, s in communes)} prospects — {cible}")
        return 0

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
