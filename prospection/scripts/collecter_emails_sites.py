#!/usr/bin/env python3
"""Collecte des emails professionnels publics depuis les sites des prospects.

Pour chaque ligne de prospection/<commune>/restaurants-cibles.csv ayant un site_web
vérifié (≠ « non vérifié »), récupère la page d'accueil et les pages contact usuelles
(/contact, /nous-contacter, /mentions-legales, …), extrait les adresses email publiques
(mailto: et texte), filtre les adresses techniques (sentry, wix, exemples, fichiers)
et les adresses grand public (gmail, outlook, etc. — refusées par le protocole d'envoi),
et remplit la colonne `email` (créée si absente) dans restaurants-cibles.csv ET
suivi-prospects.csv. Trace chaque email trouvé avec l'URL d'origine dans
prospection/<commune>/emails-collectes.md.

Usage :
    python3 prospection/scripts/collecter_emails_sites.py --commune saint-medard-en-jalles
    python3 prospection/scripts/collecter_emails_sites.py --toutes
    python3 prospection/scripts/collecter_emails_sites.py --commune bordeaux-ginko --audit

Python stdlib uniquement. N'invente rien : si aucun email n'est trouvé, la colonne reste vide.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

DOSSIER_SCRIPTS = Path(__file__).resolve().parent
if str(DOSSIER_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(DOSSIER_SCRIPTS))

from crm_schema import est_email_professionnel  # noqa: E402  (import après ajustement de sys.path)

AGENT = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36"
TIMEOUT = 15
PAGES_CONTACT = [
    "",
    "/contact",
    "/contact/",
    "/nous-contacter",
    "/nous-contacter/",
    "/contactez-nous",
    "/mentions-legales",
    "/mentions-legales/",
    "/contact.html",
]
RE_EMAIL = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")
JUNK_DOMAINES = (
    "sentry.io",
    "sentry.wixpress.com",
    "sentry-next.wixpress.com",
    "wixpress.com",
    "example.com",
    "example.org",
    "sentry.wix.com",
    "u003e",
    "domain.com",
    "email.com",
)
JUNK_SUFFIXES = (".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".js", ".css", ".woff", ".woff2")
PAGES_MAX = 5  # pages essayées par site


def normaliser_url(site: str) -> str:
    site = (site or "").strip()
    if not site or site in ("non vérifié", "n/v"):
        return ""
    if " " in site:  # ex. « https://www.facebook.com/ (non vérifié) »
        site = site.split()[0]
    if not site.startswith("http"):
        site = "https://" + site
    return site


def telecharger(url: str) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": AGENT, "Accept-Language": "fr-FR,fr;q=0.9"})
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as rep:
            brut = rep.read(250_000)
            charset = rep.headers.get_content_charset() or "utf-8"
            return brut.decode(charset, errors="ignore")
    except Exception:  # noqa: BLE001 — site injoignable : on passe
        return ""


def email_valide(email: str) -> bool:
    e = email.lower().strip(".,;:)(")
    if e.endswith(JUNK_SUFFIXES):
        return False
    if any(d in e for d in JUNK_DOMAINES):
        return False
    if len(e) > 80:
        return False
    # Le protocole d'envoi refuse les adresses grand public : on ne les stocke pas.
    if not est_email_professionnel(e):
        return False
    return True


def collecter_pour_site(site: str) -> list[tuple[str, str]]:
    """Retourne [(email, page_url)] uniques trouvés sur le site."""
    base = normaliser_url(site)
    if not base:
        return []
    trouves: dict[str, str] = {}
    for chemin in PAGES_CONTACT[:PAGES_MAX]:
        if chemin and base.rstrip("/").endswith(chemin.strip("/")):
            continue
        page = base.rstrip("/") + chemin if chemin else base
        html = telecharger(page)
        if not html:
            continue
        for brut in RE_EMAIL.findall(html):
            email = brut.lower().strip(".,;:)(")
            if email_valide(email) and email not in trouves:
                trouves[email] = page
    return list(trouves.items())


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


def traiter_commune(dossier: Path, audit: bool, aujourdhui: str) -> int:
    chemin_ref = dossier / "restaurants-cibles.csv"
    chemin_suivi = dossier / "suivi-prospects.csv"
    if not chemin_ref.exists():
        print(f"Introuvable : {chemin_ref}", file=sys.stderr)
        return 1
    colonnes, lignes = lire_csv(chemin_ref)
    if "email" not in colonnes:
        colonnes.append("email")
    for ligne in lignes:
        ligne.setdefault("email", "")
        ligne.setdefault("_page_email", "")
    a_faire = [(l["nom"], normaliser_url(l.get("site_web", ""))) for l in lignes]
    sites = [(nom, site) for nom, site in a_faire if site]
    resultats: dict[str, list[tuple[str, str]]] = {}
    with ThreadPoolExecutor(max_workers=8) as pool:
        for (nom, site), res in zip(sites, pool.map(lambda t: collecter_pour_site(t[1]), sites)):
            resultats[nom] = res
    rapport = []
    for ligne in lignes:
        nom = ligne["nom"]
        res = resultats.get(nom) or []
        if not res:
            continue
        email, page = res[0]
        autres = [e for e, _ in res[1:4]]
        if not (ligne.get("email") or "").strip():
            ligne["email"] = email
        elif ligne.get("email") != email:
            autres = [email] + autres
        rapport.append(f"| {nom} | {email} | {page} | {', '.join(autres) if autres else '—'} |")
        if audit:
            print(f"{nom} : {email} ({page})" + (f"  autres: {autres}" if autres else ""))
    print(f"{dossier.name} : {len(rapport)} prospect(s) avec email public trouvé", file=sys.stderr)
    if audit:
        return 0
    ecrire_csv(chemin_ref, colonnes, lignes)
    if chemin_suivi.exists():
        colonnes_s, lignes_s = lire_csv(chemin_suivi)
        if "email" not in colonnes_s:
            colonnes_s.append("email")
        par_nom = {l["nom"]: l for l in lignes}
        for ligne_s in lignes_s:
            ref = par_nom.get(ligne_s["nom"])
            if ref is not None:
                ligne_s["email"] = ref.get("email", "")
        ecrire_csv(chemin_suivi, colonnes_s, lignes_s)
    contenu = [
        f"# Emails professionnels collectés — {dossier.name}",
        "",
        f"Collecte du {aujourdhui} par `prospection/scripts/collecter_emails_sites.py` : sites des prospects uniquement "
        "(page d'accueil + pages contact / mentions légales), adresses publiques publiées par l'établissement.",
        "Les adresses techniques (sentry, wix, exemples) sont filtrées. Aucun email inventé : les prospects sans "
        "email public restent vides et doivent être contactés par téléphone, Instagram ou formulaire de contact.",
        "",
        "| Prospect | Email | Page source | Autres adresses trouvées |",
        "|---|---|---|---|",
        *rapport,
        "",
    ]
    (dossier / "emails-collectes.md").write_text("\n".join(contenu), encoding="utf-8")
    print(f"Écrit : {chemin_ref} et {chemin_suivi} + {dossier / 'emails-collectes.md'}", file=sys.stderr)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--commune", help="Slug sous prospection/")
    parser.add_argument("--toutes", action="store_true", help="Toutes les communes sous prospection/")
    parser.add_argument("--audit", action="store_true", help="N'écrit rien, affiche les emails trouvés")
    args = parser.parse_args()
    racine = Path(__file__).resolve().parents[2]
    base = racine / "prospection"
    aujourdhui = dt.date.today().isoformat()
    if args.toutes:
        dossiers = sorted(d for d in base.iterdir() if d.is_dir() and (d / "restaurants-cibles.csv").exists())
    elif args.commune:
        dossiers = [base / args.commune]
    else:
        parser.error("Indiquer --commune <slug> ou --toutes")
        return 2
    code = 0
    for dossier in dossiers:
        code |= traiter_commune(dossier, args.audit, aujourdhui)
    return code


if __name__ == "__main__":
    sys.exit(main())
