#!/usr/bin/env python3
"""Enrichit restaurants-cibles.csv depuis OpenStreetMap (Overpass) sans rien inventer.

Pour une commune (bbox), interroge Overpass (amenity=restaurant|fast_food|cafe|bakery,
shop=bakery|pastry, amenity=food_truck), apparie chaque POI aux lignes du CSV par
similarité de nom (et indice de rue/adresse), puis remplit UNIQUEMENT les champs vides
(telephone, site_web, instagram) avec la source OpenStreetMap + date de vérification.

Modes :
    python3 prospection/scripts/enrichir_depuis_osm.py --commune bordeaux-ginko --audit
    python3 prospection/scripts/enrichir_depuis_osm.py --commune bordeaux-ginko --apply
    python3 prospection/scripts/enrichir_depuis_osm.py --commune bordeaux-ginko --audit --seuil 0.55

Python stdlib uniquement. --audit n'écrit rien. --apply écrit un rapport
prospection/<commune>/enrichissement-osm.md.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import difflib
import json
import re
import sys
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path

OVERFLOW = "https://overpass-api.de/api/interpreter"
# Miroirs de secours si overpass-api.de renvoie 429/502/504.
MIROIRS = [
    "https://overpass.kumi.systems/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
]

# bboxes utilisées pour le recensement initial des 3 communes (south, west, north, east)
BBOXES = {
    "saint-medard-en-jalles": (44.8470312, -0.8838898, 44.9249543, -0.6805127),
    "bordeaux-bacalan": (44.855, -0.578, 44.882, -0.540),
    "bordeaux-ginko": (44.870, -0.580, 44.890, -0.555),
}

CHAMPS_VIDES = {"", "non vérifié", "n/v", "null", "inconnu"}


def normaliser(texte: str) -> str:
    texte = unicodedata.normalize("NFKD", texte or "")
    texte = "".join(c for c in texte if not unicodedata.combining(c))
    texte = texte.lower()
    texte = re.sub(r"[^a-z0-9]+", " ", texte)
    return " ".join(texte.split())


def requete_overpass(bbox: tuple[float, float, float, float]) -> list[dict]:
    sud, ouest, nord, est = bbox
    bb = f"{sud},{ouest},{nord},{est}"
    q = f"""
[out:json][timeout:60];
(
  nwr["amenity"~"^(restaurant|fast_food|cafe|bakery|food_truck)$"]({bb});
  nwr["shop"~"^(bakery|pastry)$"]({bb});
);
out center tags;"""
    data = urllib.parse.urlencode({"data": q}).encode()
    charge = None
    derniere_erreur: Exception | None = None
    for endpoint in [OVERFLOW, *MIROIRS]:
        req = urllib.request.Request(endpoint, data=data, headers={"User-Agent": "bipcarte-prospection/1.0"})
        try:
            with urllib.request.urlopen(req, timeout=90) as rep:
                charge = json.load(rep)
            break
        except Exception as erreur:  # noqa: BLE001 — on essaie le miroir suivant
            derniere_erreur = erreur
            print(f"Overpass {endpoint} indisponible : {erreur}", file=sys.stderr)
    if charge is None:
        raise SystemExit(f"Aucun miroir Overpass n'a répondu : {derniere_erreur}")
    poi = []
    for elem in charge.get("elements", []):
        tags = elem.get("tags", {})
        nom = tags.get("name") or tags.get("brand")
        if not nom:
            continue
        poi.append(
            {
                "nom": nom,
                "osm_id": f"{elem.get('type')}/{elem.get('id')}",
                "tags": tags,
            }
        )
    return poi


def valeur_tag(tags: dict, *cles: str) -> str:
    for cle in cles:
        v = (tags.get(cle) or "").strip()
        if v:
            return v
    return ""


def extraire_contact(tags: dict) -> dict:
    reseaux = valeur_tag(tags, "contact:instagram", "instagram")
    if reseaux and not reseaux.startswith("@") and "instagram.com" not in reseaux:
        reseaux = "@" + reseaux
    return {
        "telephone": valeur_tag(tags, "contact:phone", "phone", "contact:mobile"),
        "site_web": valeur_tag(tags, "contact:website", "website", "url"),
        "instagram": reseaux,
        "horaire": valeur_tag(tags, "opening_hours"),
    }


def indice_match(nom_csv: str, nom_osm: str) -> float:
    a, b = normaliser(nom_csv), normaliser(nom_osm)
    if not a or not b:
        return 0.0
    if a == b:
        return 1.0
    # retire les suffixes entre parenthèses / tirets du nom CSV (précision de quartier)
    a_court = re.sub(r"\s*\(.*?\)", "", nom_csv).strip()
    a_court = re.split(r"\s+[—–-]\s+", a_court)[0]
    a_court_n = normaliser(a_court)
    if a_court_n and (a_court_n == b or a_court_n in b or b in a_court_n):
        return 0.95
    if b in a or a in b:
        return 0.85
    # recouvrement de jetons significatifs
    ja = {t for t in a.split() if len(t) > 2}
    jb = {t for t in b.split() if len(t) > 2}
    if ja and jb:
        jaccard = len(ja & jb) / len(ja | jb)
        if jaccard >= 0.6:
            return 0.6 + 0.3 * jaccard
    return difflib.SequenceMatcher(None, a, b).ratio()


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
    parser.add_argument("--commune", required=True)
    parser.add_argument("--audit", action="store_true", help="N'écrit rien, affiche les correspondances")
    parser.add_argument("--apply", action="store_true", help="Écrit les champs vides + rapport md")
    parser.add_argument("--seuil", type=float, default=0.72, help="Seuil de similarité de nom (défaut 0.72)")
    args = parser.parse_args()

    racine = Path(__file__).resolve().parents[2]
    dossier = racine / "prospection" / args.commune
    chemin = dossier / "restaurants-cibles.csv"
    if not chemin.exists():
        print(f"Introuvable : {chemin}", file=sys.stderr)
        return 1

    bbox = BBOXES.get(args.commune)
    if not bbox:
        print(f"Pas de bbox connue pour {args.commune}", file=sys.stderr)
        return 1

    poi = requete_overpass(bbox)
    print(f"{len(poi)} POI OSM nommés dans la bbox {args.commune}", file=sys.stderr)

    colonnes, lignes = lire_csv(chemin)
    aujourdhui = dt.date.today().isoformat()
    rapport: list[str] = []
    remplis = {"telephone": 0, "site_web": 0, "instagram": 0}
    non_matches: list[str] = []

    for ligne in lignes:
        nom = ligne["nom"]
        meilleur, score = None, 0.0
        for p in poi:
            s = indice_match(nom, p["nom"])
            if s > score:
                meilleur, score = p, s
        if not meilleur or score < args.seuil:
            non_matches.append(f"{nom} (meilleur candidat : {meilleur['nom'] if meilleur else '—'}, {score:.2f})")
            continue
        contact = extraire_contact(meilleur["tags"])
        changements = []
        for champ in ("telephone", "site_web", "instagram"):
            actuel = (ligne.get(champ) or "").strip()
            nouveau = contact.get(champ, "").strip()
            if actuel.lower() in CHAMPS_VIDES and nouveau:
                changements.append((champ, actuel, nouveau))
        if args.apply and changements:
            for champ, _, nouveau in changements:
                ligne[champ] = nouveau
                remplis[champ] += 1
            src = ligne.get("source_url", "").strip()
            marque = f"OSM {meilleur['osm_id']} ({meilleur['nom']})"
            if marque not in src:
                ligne["source_url"] = (src + " ; " + marque) if src else marque
            ligne["date_verif"] = aujourdhui
        if changements:
            detail = " ; ".join(f"{c}: {n}" for c, _, n in changements)
            rapport.append(f"| {nom} | {meilleur['nom']} ({meilleur['osm_id']}) | {score:.2f} | {detail} |")
            if args.audit:
                print(f"[{score:.2f}] {nom} ← {meilleur['nom']} :: {detail}")

    print(f"Correspondances avec au moins un champ à remplir : {len(rapport)}", file=sys.stderr)
    print(f"Sans correspondance suffisante ({len(non_matches)}) :", file=sys.stderr)
    for n in non_matches:
        print("  - " + n, file=sys.stderr)

    if args.apply:
        ecrire_csv(chemin, colonnes, lignes)
        contenu = [
            f"# Enrichissement OpenStreetMap — {args.commune}",
            "",
            f"Exécuté le {aujourdhui} par `prospection/scripts/enrichir_depuis_osm.py --apply`.",
            f"Source : Overpass API, bbox {bbox}, `amenity=restaurant|fast_food|cafe|bakery|food_truck` + `shop=bakery|pastry` ({len(poi)} POI nommés).",
            "",
            f"Champs remplis (uniquement s'ils étaient vides ou « non vérifié ») : téléphone = {remplis['telephone']}, site web = {remplis['site_web']}, Instagram = {remplis['instagram']}.",
            "",
            "## Correspondances appliquées",
            "",
            "| Prospect | POI OSM | Similarité | Champs remplis |",
            "|---|---|---:|---|",
            *rapport,
            "",
            f"## Sans correspondance OSM fiable (seuil {args.seuil})",
            "",
            *[f"- {n}" for n in non_matches],
            "",
        ]
        (dossier / "enrichissement-osm.md").write_text("\n".join(contenu), encoding="utf-8")
        print(f"Écrit : {chemin}", file=sys.stderr)
        print(f"Écrit : {dossier / 'enrichissement-osm.md'}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
