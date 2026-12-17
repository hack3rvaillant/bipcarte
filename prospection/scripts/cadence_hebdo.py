#!/usr/bin/env python3
"""Génère le rapport hebdomadaire de prospection et le plan de cadence (25 contacts/semaine).

Lit les 3 communes (restaurants-cibles.csv + suivi-prospects.csv), sélectionne les
prochains prospects à contacter (score A d'abord, puis B joignables), répartit la
semaine sur les jours ouvrés restants, calcule les relances J+3 / J+7 / J+14 et écrit
prospection/rapports/rapport-hebdo-AAAA-Www.md avec le tunnel hebdomadaire
(contacts → RDV → démos → signatures → payants).

Usage :
    python3 prospection/scripts/cadence_hebdo.py --today 2026-12-15
    python3 prospection/scripts/cadence_hebdo.py --today 2026-12-15 --apply
    python3 prospection/scripts/cadence_hebdo.py --objectif 25 --apply

--apply inscrit dans suivi-prospects.csv la prochaine action et sa date pour les
prospects retenus (sans changer leur statut). Relancer ensuite maj_pipeline.py.

Python stdlib uniquement.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import math
import sys
from pathlib import Path

DOSSIER_SCRIPTS = Path(__file__).resolve().parent
if str(DOSSIER_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(DOSSIER_SCRIPTS))

from crm_schema import (  # noqa: E402  (import après ajustement de sys.path)
    STATUTS_CONTACTES,
    STATUTS_TERMINAUX,
)

VIDES = {"", "non vérifié", "n/v", "null", "inconnu"}
CANAL_INITIAL_A = "appel"
CANAL_INITIAL_B = "email"
# Prochaine relance attendue selon le statut courant (séquence J+3 / J+7 / J+14).
RELANCES = {
    "contacte_email": ("J+3", 3),
    "appele": ("J+3", 3),
    "relance_1": ("J+7", 7),
    "relance_2": ("J+14", 14),
}


def relances_dues(communes: list[dict], aujourdhui: dt.date) -> list[tuple[dt.date, str, str, dict[str, str]]]:
    """Relances à faire aujourd'hui ou en retard (statuts écrits et appelés).

    La `date_prochaine_action` du suivi fait foi ; à défaut, on retombe sur
    `date_dernier_contact` + l'échéance du statut (J+3 pour contacte_email/appele,
    J+7 pour relance_1, J+14 pour relance_2). Un `relance_3` est en fin de séquence :
    aucune relance automatique.
    """
    relances: list[tuple[dt.date, str, str, dict[str, str]]] = []
    for c in communes:
        for s in c["suivi"]:
            statut = (s.get("statut") or "").strip()
            if statut in STATUTS_TERMINAUX or statut not in STATUTS_CONTACTES:
                continue
            if statut not in RELANCES:
                continue
            etiquette, decalage = RELANCES[statut]
            d = (s.get("date_dernier_contact") or "").strip()
            if not d:
                continue
            try:
                date_contact = dt.date.fromisoformat(d)
            except ValueError:
                continue
            prochaine = (s.get("date_prochaine_action") or "").strip()
            if prochaine:
                try:
                    jour = dt.date.fromisoformat(prochaine)
                except ValueError:
                    jour = date_contact + dt.timedelta(days=decalage)
            else:
                jour = date_contact + dt.timedelta(days=decalage)
            if jour <= aujourdhui:
                relances.append((jour, etiquette, c["slug"], s))
    return relances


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


def titre_commune(slug: str) -> str:
    exceptions = {
        "saint-medard-en-jalles": "Saint-Médard-en-Jalles",
        "bordeaux-bacalan": "Bordeaux Bacalan",
        "bordeaux-ginko": "Bordeaux Ginko",
    }
    return exceptions.get(slug, slug.replace("-", " ").title())


def joignable(ref: dict[str, str]) -> bool:
    tel = (ref.get("telephone") or "").strip()
    email = (ref.get("email") or "").strip()
    return (tel not in VIDES) or (email not in VIDES)


def canal_pour(ref: dict[str, str], score: str) -> str:
    tel = (ref.get("telephone") or "").strip()
    email = (ref.get("email") or "").strip()
    if score == "A":
        return "appel" if tel not in VIDES else ("email" if email not in VIDES else "instagram_dm")
    if email not in VIDES:
        return "email"
    return "appel" if tel not in VIDES else "instagram_dm"


def charge_communes(racine: Path) -> list[dict]:
    base = racine / "prospection"
    communes = []
    for dossier in sorted(base.iterdir()):
        chemin_ref = dossier / "restaurants-cibles.csv"
        chemin_suivi = dossier / "suivi-prospects.csv"
        if not dossier.is_dir() or not chemin_ref.exists() or not chemin_suivi.exists():
            continue
        _, refs = lire_csv(chemin_ref)
        col_suivi, suivis = lire_csv(chemin_suivi)
        refs_par_nom = {r["nom"]: r for r in refs}
        for s in suivis:
            s.setdefault("email", "")
        communes.append(
            {
                "slug": dossier.name,
                "chemin_suivi": chemin_suivi,
                "colonnes_suivi": col_suivi,
                "refs": refs_par_nom,
                "suivi": suivis,
            }
        )
    return communes


def jours_ouvres_restants(today: dt.date) -> list[dt.date]:
    """Jours ouvrés (lun-ven) de la semaine ISO en cours, à partir d'aujourd'hui ; si
    aujourd'hui est un week-end, renvoie la semaine suivante complète."""
    lundi = today - dt.timedelta(days=today.weekday())
    jours = [lundi + dt.timedelta(days=i) for i in range(5)]
    restants = [j for j in jours if j >= today]
    if not restants:
        lundi_suivant = lundi + dt.timedelta(days=7)
        restants = [lundi_suivant + dt.timedelta(days=i) for i in range(5)]
    return restants


def calculer_relances(date_contact: dt.date) -> dict[str, dt.date]:
    return {"J+3": date_contact + dt.timedelta(days=3), "J+7": date_contact + dt.timedelta(days=7), "J+14": date_contact + dt.timedelta(days=14)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--today", default=None, help="Date de référence AAAA-MM-JJ (défaut : aujourd'hui)")
    parser.add_argument("--objectif", type=int, default=25, help="Contacts à planifier sur la semaine (défaut 25)")
    parser.add_argument("--apply", action="store_true", help="Écrit prochaine_action + date_prochaine_action dans suivi-prospects.csv")
    args = parser.parse_args()

    racine = Path(__file__).resolve().parents[2]
    today = dt.date.fromisoformat(args.today) if args.today else dt.date.today()
    annee_iso, semaine_iso, _ = today.isocalendar()
    lundi = today - dt.timedelta(days=today.weekday())
    dimanche = lundi + dt.timedelta(days=6)

    communes = charge_communes(racine)
    if not communes:
        print("Aucune commune trouvée.", file=sys.stderr)
        return 1

    # --- Gel outbound (décision board) : aucun contact planifié tant qu'il est actif ---
    gel_path = racine / "prospection" / "outbound-gel.json"
    gel = None
    if gel_path.exists():
        try:
            gel = json.loads(gel_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            gel = {"gele": True, "motif": "fichier de gel illisible"}
    gele = bool(gel and gel.get("gele", True))

    # --- Sélection des 25 contacts ---
    candidats = []
    for c in communes:
        for s in c["suivi"]:
            if s["statut"] != "a_appeler":
                continue
            ref = c["refs"].get(s["nom"], {})
            score = (s.get("score_priorite") or ref.get("score_priorite") or "").strip()
            if score not in ("A", "B"):
                continue
            if not joignable(ref):
                continue
            try:
                nb = int("".join(ch for ch in (ref.get("nb_avis") or "") if ch.isdigit()) or 0)
            except ValueError:
                nb = 0
            canal = canal_pour(ref, score)
            candidats.append(
                {
                    "commune": c["slug"],
                    "suivi_ligne": s,
                    "ref": ref,
                    "score": score,
                    "canal": canal,
                    "nb_avis": nb,
                }
            )
    # ordre : A d'abord, puis canal (appel avant email), puis volume d'avis décroissant
    candidats.sort(key=lambda x: (0 if x["score"] == "A" else 1, 0 if x["canal"] == "appel" else 1, -x["nb_avis"]))
    # contacts déjà réalisés cette semaine : ne planifier que le reste de l'objectif
    contacts_semaine_avance = 0
    for c in communes:
        for s in c["suivi"]:
            if (s.get("statut") or "").strip() not in STATUTS_CONTACTES:
                continue
            d = (s.get("date_dernier_contact") or "").strip()
            if d:
                try:
                    if lundi <= dt.date.fromisoformat(d) <= dimanche:
                        contacts_semaine_avance += 1
                except ValueError:
                    pass
    reste = max(0, args.objectif - contacts_semaine_avance)
    selection = [] if gele else candidats[:reste]

    jours = jours_ouvres_restants(today)
    par_jour = max(1, math.ceil(len(selection) / len(jours)))
    for i, cand in enumerate(selection):
        cand["jour"] = jours[min(i // par_jour, len(jours) - 1)]

    # --- Tunnel et compteurs ---
    lignes_total = [s for c in communes for s in c["suivi"]]
    comptes: dict[str, int] = {}
    for s in lignes_total:
        comptes[s["statut"]] = comptes.get(s["statut"], 0) + 1
    actifs = len(lignes_total) - comptes.get("pas_cible", 0)
    contactes_cumul = sum(comptes.get(s, 0) for s in STATUTS_CONTACTES)
    rdv_plus = comptes.get("rdv", 0) + comptes.get("demo", 0) + comptes.get("signe", 0)
    demo_plus = comptes.get("demo", 0) + comptes.get("signe", 0)
    signes = comptes.get("signe", 0)

    contacts_semaine = []
    for s in lignes_total:
        if (s.get("statut") or "").strip() not in STATUTS_CONTACTES:
            continue
        d = (s.get("date_dernier_contact") or "").strip()
        if d:
            try:
                jour = dt.date.fromisoformat(d)
            except ValueError:
                continue
            if lundi <= jour <= dimanche:
                contacts_semaine.append(s)

    def pct(num: int, den: int) -> str:
        return "—" if den == 0 else f"{num * 100 / den:.1f} %"

    # --- Relances dues ---
    relances = relances_dues(communes, today)

    # --- Rédaction du rapport ---
    out: list[str] = []
    out.append(f"# Rapport hebdomadaire de prospection — {annee_iso}-W{semaine_iso:02d}")
    out.append("")
    out.append(
        f"Semaine du {lundi.isoformat()} au {dimanche.isoformat()} · date de référence : {today.isoformat()} "
        "(option `--today`, par défaut la date du jour) · écrit par `prospection/scripts/cadence_hebdo.py` "
        "(objectif COM-137 : 25 contacts/semaine, 50 clients au 31/03/2027)."
    )
    out.append("")
    if gele:
        gel_info = gel or {}
        out.append(
            "> **CADENCE GELÉE** — aucun contact ni envoi tant que le board n'a pas levé le gel "
            f"(`prospection/outbound-gel.json`, depuis le {gel_info.get('depuis', '?')}) : "
            f"{gel_info.get('motif', 'motif non précisé')}"
        )
        out.append("")
    out.append("## 1. Tunnel hebdomadaire")
    out.append("")
    out.append(f"- Contacts réalisés cette semaine : **{len(contacts_semaine)} / 25**")
    out.append(f"- Prospects actifs dans la base : **{actifs}** — dont joignables hors pause (téléphone ou email) : "
               f"**{sum(1 for c in communes for s in c['suivi'] if s['statut'] == 'a_appeler' and joignable(c['refs'].get(s['nom'], {})))}**")
    out.append(f"- Prospects en pause (`en_pause`, aucune relance) : **{sum(1 for c in communes for s in c['suivi'] if s['statut'] == 'en_pause')}**")
    out.append("")
    out.append("| Étape | Cumul | Taux |")
    out.append("|---|---:|---:|")
    out.append(f"| Contactés (appelés / email envoyés) | {contactes_cumul} | {pct(contactes_cumul, actifs)} |")
    out.append(f"| RDV obtenus | {rdv_plus} | {pct(rdv_plus, actifs)} |")
    out.append(f"| Démos faites | {demo_plus} | {pct(demo_plus, actifs)} |")
    out.append(f"| Signatures | {signes} | {pct(signes, actifs)} |")
    out.append(f"| Payants (1re facture encaissée) | à renseigner par le board | — |")
    out.append("")
    out.append(
        f"Conversion : contact → RDV {pct(rdv_plus, contactes_cumul)} · RDV → démo {pct(demo_plus, rdv_plus)} · "
        f"démo → signature {pct(signes, demo_plus)}"
    )
    out.append("")
    out.append("## 2. Contacts réalisés cette semaine")
    out.append("")
    if not contacts_semaine:
        out.append("_Aucun contact réalisé cette semaine._")
    else:
        out.append("| Date | Commune | Nom | Score | Canal | Statut | Prochaine action | Date | Email |")
        out.append("|---|---|---|---|---|---|---|---|---|")
        for c in communes:
            for s in c["suivi"]:
                if s in contacts_semaine:
                    ref = c["refs"].get(s["nom"], {})
                    out.append(
                        f"| {s.get('date_dernier_contact') or '—'} | {titre_commune(c['slug'])} | {s['nom']} | "
                        f"{s.get('score_priorite') or ref.get('score_priorite') or '—'} | {s.get('canal') or '—'} | "
                        f"{s['statut']} | {s.get('prochaine_action') or '—'} | {s.get('date_prochaine_action') or '—'} | "
                        f"{ref.get('email') or '—'} |"
                    )
    out.append("")
    en_pause = [(c, s) for c in communes for s in c["suivi"] if s["statut"] == "en_pause"]
    out.append(f"### Prospects en pause — aucune relance ({len(en_pause)})")
    out.append("")
    out.append(
        "Décision board du 2026-12-15 (interaction `eb8128a3-f52b-480a-9bd5-1e660256d291`) : **ne rien renvoyer** "
        "aux établissements contactés le 15/12. Statut `en_pause`, aucune date de relance, aucune action planifiée."
    )
    out.append("")
    if not en_pause:
        out.append("_Aucun prospect en pause._")
    else:
        out.append("| Commune | Nom | Score | Téléphone | Email | Date de pause |")
        out.append("|---|---|---|---|---|---|")
        for c, s in en_pause:
            ref = c["refs"].get(s["nom"], {})
            out.append(
                f"| {titre_commune(c['slug'])} | {s['nom']} | "
                f"{s.get('score_priorite') or ref.get('score_priorite') or '—'} | "
                f"{ref.get('telephone') or '—'} | {ref.get('email') or '—'} | "
                f"{s.get('date_dernier_contact') or '2026-12-15'} |"
            )
    out.append("")
    out.append(f"## 3. Plan des contacts restants de la semaine (objectif {args.objectif} — {len(selection)} restant(s))")
    out.append("")
    out.append(
        f"Ordre : score A d'abord (appel « à chaud »), puis B joignables. Canal : appel pour les A, "
        f"email 1-à-1 depuis `demo@bipcarte.fr` pour les B avec email public ({sum(1 for x in selection if x['canal'] == 'email')} dans ce plan). "
        "Chaque contact initial est suivi de relances à J+3, J+7 et J+14 (même canal, puis appel au J+14)."
    )
    out.append("")
    if not selection:
        if gele:
            out.append("_Cadence gelée par le board : aucun contact planifié. Reprise uniquement après lever explicite du gel (go/no-go COM-31 du 2026-12-28, puis approbation du lot `prospection/envois/2026-12-28-plan-reprise.json`)._")
        else:
            out.append("_Aucun prospect joignable restant : étendre la base (voir §5)._")
        out.append("")
    else:
        out.append("| Jour | Commune | Nom | Score | Canal | Téléphone | Email | Note / avis | Signal clé | Relances J+3 / J+7 / J+14 |")
        out.append("|---|---|---|---|---|---|---|---|---|---|")
        for cand in selection:
            ref = cand["ref"]
            rel = calculer_relances(cand["jour"])
            note = f"{ref.get('note_avis') or 'n/v'} / {ref.get('nb_avis') or 'n/v'}"
            signaux = (ref.get("signaux") or "").replace("|", "\\|")
            if len(signaux) > 120:
                signaux = signaux[:117] + "…"
            out.append(
                f"| {cand['jour'].isoformat()} ({['lun','mar','mer','jeu','ven','sam','dim'][cand['jour'].weekday()]}) | "
                f"{titre_commune(cand['commune'])} | {cand['suivi_ligne']['nom']} | {cand['score']} | {cand['canal']} | "
                f"{ref.get('telephone') or '—'} | {ref.get('email') or '—'} | {note} | {signaux or '—'} | "
                f"{rel['J+3'].strftime('%d/%m')} / {rel['J+7'].strftime('%d/%m')} / {rel['J+14'].strftime('%d/%m')} |"
            )
        out.append("")
    out.append("## 4. Relances dues (J+3 / J+7 / J+14)")
    out.append("")
    if not relances:
        if contactes_cumul == 0:
            out.append("_Aucune relance due : aucun prospect contacté à ce jour (0 contact enregistré)._")
        else:
            out.append(f"_Aucune relance due aujourd'hui : {contactes_cumul} prospect(s) contacté(s), prochaine échéance à J+3 après chaque contact._")
    else:
        out.append("| Échéance | Relance | Commune | Nom | Statut | Téléphone | Email |")
        out.append("|---|---|---|---|---|---|---|")
        for jour, etiquette, slug, s in sorted(relances, key=lambda t: (t[0], t[1], t[2], t[3].get("nom", ""))):
            ref = next((c["refs"].get(s["nom"], {}) for c in communes if c["slug"] == slug), {})
            out.append(
                f"| {jour.isoformat()} | {etiquette} | {titre_commune(slug)} | {s['nom']} | {s['statut']} | "
                f"{ref.get('telephone') or '—'} | {ref.get('email') or '—'} |"
            )
    out.append("")
    out.append("## 5. Comment tenir la cadence")
    out.append("")
    out.append("- Appels A « à chaud » (A = indépendant, 20+ avis, pas de QR) : dans les 15 min/jour dédiées par le board, script dans `prospection/saint-medard-en-jalles/kit-approche.md`.")
    out.append("- Emails 1-à-1 depuis `demo@bipcarte.fr` (jamais d'envoi groupé) : objet court, 1 question, **jamais de lien `staging.bipcarte.fr`** (environnement de test interne) ; la démo se montre en direct ou via une démo publique validée par le board.")
    out.append("- DM Instagram : uniquement si l'établissement a un compte public (colonne `instagram` encore vide → à compléter au fil de l'eau).")
    out.append("- Après chaque contact : renseigner statut, `date_dernier_contact`, canal, levier, objections, `prochaine_action` + `date_prochaine_action` dans `suivi-prospects.csv`, puis relancer `maj_pipeline.py --global`.")
    out.append("")
    out.append("## 6. Limites et manques")
    out.append("")
    out.append(f"- Base : {len(lignes_total)} établissements recensés, {actifs} actifs, dont {sum(1 for c in communes for s in c['suivi'] if s['statut'] == 'a_appeler' and joignable(c['refs'].get(s['nom'], {})))} joignables. Objectif 200 prospects actionnables : volume à étendre (communes voisines à recenser).")
    out.append("- Aucun email public n'a été inventé : la colonne `email` vient des sites officiels des établissements (`emails-collectes.md`).")
    out.append("- Une colonne « payants » (1re facture encaissée) n'existe pas encore dans `suivi-prospects.csv` : à ajouter avec le board pour fermer le tunnel.")
    out.append("")

    cible = racine / "prospection" / "rapports" / f"rapport-hebdo-{annee_iso}-W{semaine_iso:02d}.md"
    cible.parent.mkdir(parents=True, exist_ok=True)
    cible.write_text("\n".join(out), encoding="utf-8")
    print(f"Rapport écrit : {cible} ({len(selection)} contact{'s' if len(selection) > 1 else ''} planifié{'s' if len(selection) > 1 else ''})")

    if args.apply and selection:
        for c in communes:
            modifie = False
            par_nom = {x["suivi_ligne"]["nom"]: x for x in selection if x["commune"] == c["slug"]}
            for s in c["suivi"]:
                cand = par_nom.get(s["nom"])
                if not cand:
                    continue
                action = (
                    "Contact initial — appel (A chaud)"
                    if cand["canal"] == "appel"
                    else "Email 1-à-1 demo@bipcarte.fr"
                )
                s["prochaine_action"] = action
                s["date_prochaine_action"] = cand["jour"].isoformat()
                modifie = True
            if modifie:
                ecrire_csv(c["chemin_suivi"], c["colonnes_suivi"], c["suivi"])
                print(f"Suivi mis à jour : {c['chemin_suivi']}")
        print("Relancer : python3 prospection/scripts/maj_pipeline.py --global")
    return 0


if __name__ == "__main__":
    sys.exit(main())
