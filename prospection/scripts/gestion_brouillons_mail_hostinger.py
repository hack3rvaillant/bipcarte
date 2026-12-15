#!/usr/bin/env python3
"""Brouillons d'email de prospection Bipcarte via l'API Hostinger Mail + approbation Paperclip.

Règle absolue : AUCUN email n'est envoyé directement. Le flux est toujours :

    creer   -> crée le brouillon dans la boîte demo@bipcarte.fr (API Hostinger Mail),
               écrit le suivi JSON dans prospection/<commune>/brouillons/<id>.json.
    notifier-> crée une carte d'approbation `request_confirmation` dans l'inbox
               Paperclip (human_only), statut `en_attente_approbation`.
    envoyer -> vérifie que la carte a été ACCEPTÉE PAR UN HUMAIN, que le contenu
               n'a pas changé depuis l'approbation (sha256) et que le brouillon n'est
               pas déjà envoyé ; alors seulement appelle /send, vérifie le dossier
               Envoyés et met à jour suivi-prospects.csv.

Usage :
    python3 prospection/scripts/gestion_brouillons_mail_hostinger.py creer \
        --commune saint-medard-en-jalles --etablissement "Erkan Kebab" \
        --destinataire contact@exemple.fr --source-email "https://..." \
        --objet "..." --corps-fichier /chemin/corps.txt
    python3 prospection/scripts/gestion_brouillons_mail_hostinger.py notifier <id> \
        --issue-id <uuid-tache-paperclip>
    python3 prospection/scripts/gestion_brouillons_mail_hostinger.py envoyer <id>
    python3 prospection/scripts/gestion_brouillons_mail_hostinger.py verifier <id>
    python3 prospection/scripts/gestion_brouillons_mail_hostinger.py lister --commune <slug>

Variables d'environnement :
    HOSTINGER_EMAIL_API        clé API Hostinger Mail (jamais affichée ni loguée)
    HOSTINGER_MAIL_API_BASE    défaut https://api.mail.hostinger.com (surcharge tests)
    HOSTINGER_MAILBOX_ADDRESS  défaut demo@bipcarte.fr
    PAPERCLIP_API_URL          défaut http://127.0.0.1:3100/api
    PAPERCLIP_API_KEY          facultatif (requête authentifiée)
    PAPERCLIP_RUN_ID           facultatif (en-tête X-Paperclip-Run-Id)
    PAPERCLIP_TASK_ID          tâche Paperclip par défaut pour `notifier`
    PROSPECTION_RACINE         surcharge du dossier prospection/ (tests)

Python stdlib uniquement. Code retour 1 si une vérification échoue.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import os
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

RACINE_DEPOT = Path(__file__).resolve().parents[2]
PROSPECTION = Path(os.environ.get("PROSPECTION_RACINE", str(RACINE_DEPOT / "prospection")))

HOSTINGER_BASE_DEFAUT = "https://api.mail.hostinger.com"
PAPERCLIP_BASE_DEFAUT = "http://127.0.0.1:3100/api"
BOITE_DEFAUT = "demo@bipcarte.fr"
EXPIRATION_JOURS = 7
EXPEDITEUR_AFFICHE = "Bipcarte"

STATUTS_ACTIFS = {"brouillon", "en_attente_approbation", "approuve"}
STATUTS_FINAUX = {"envoye", "refuse", "expire"}

DOMAINES_PERSONNELS = {
    "gmail.com", "googlemail.com", "yahoo.fr", "yahoo.com", "hotmail.fr",
    "hotmail.com", "outlook.fr", "outlook.com", "live.fr", "live.com",
    "orange.fr", "wanadoo.fr", "free.fr", "sfr.fr", "laposte.net", "icloud.com",
    "aol.com", "protonmail.com", "proton.me",
}


class ErreurGestion(Exception):
    """Erreur métier affichable (sans secret)."""


# ---------------------------------------------------------------------------
# Utilitaires
# ---------------------------------------------------------------------------

def maintenant_utc() -> dt.datetime:
    return dt.datetime.now(dt.timezone.utc)


def iso(d: dt.datetime | None = None) -> str:
    return (d or maintenant_utc()).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def slugifier(texte: str) -> str:
    texte = unicodedata.normalize("NFKD", texte).encode("ascii", "ignore").decode("ascii")
    texte = re.sub(r"[^a-zA-Z0-9]+", "-", texte).strip("-").lower()
    return texte or "etablissement"


def sha256_contenu(to: str, subject: str, text: str) -> str:
    canonique = json.dumps(
        {"to": to, "subject": subject, "text": text},
        ensure_ascii=False,
        sort_keys=True,
        separators=(",", ":"),
    )
    return hashlib.sha256(canonique.encode("utf-8")).hexdigest()


def requete_http(methode: str, url: str, corps: dict | None = None, entetes: dict | None = None,
                 timeout: int = 30) -> tuple[int, object]:
    """Appelle une API JSON. Renvoie (code, corps parsé ou texte). Ne logue jamais les en-têtes."""
    donnees = None
    headers = {"Accept": "application/json"}
    if entetes:
        headers.update(entetes)
    if corps is not None:
        donnees = json.dumps(corps, ensure_ascii=False).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=donnees, headers=headers, method=methode)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as rep:
            brut = rep.read()
            if not brut:
                return rep.status, None
            try:
                return rep.status, json.loads(brut.decode("utf-8"))
            except ValueError:
                return rep.status, brut.decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        brut = exc.read()
        try:
            charge = json.loads(brut.decode("utf-8")) if brut else None
        except ValueError:
            charge = brut.decode("utf-8", "replace")
        return exc.code, charge


# ---------------------------------------------------------------------------
# Configuration / secrets
# ---------------------------------------------------------------------------

def charger_cle_hostinger() -> str:
    """Lit HOSTINGER_EMAIL_API depuis l'environnement, sinon via l'API sécurisée Paperclip."""
    cle = (os.environ.get("HOSTINGER_EMAIL_API") or os.environ.get("HOSTINGER_EMAIL_API_KEY") or "").strip()
    if cle:
        return cle
    cle_paperclip = os.environ.get("PAPERCLIP_API_KEY", "").strip()
    if cle_paperclip:
        base = base_paperclip()
        code, charge = requete_http(
            "POST",
            f"{base}/agents/me/secrets/hostinger_email_api/value",
            corps=None,
            entetes={"Authorization": f"Bearer {cle_paperclip}"},
        )
        if code == 200 and isinstance(charge, dict) and charge.get("value"):
            return str(charge["value"]).strip()
        raise ErreurGestion(
            f"Impossible de lire le secret HOSTINGER_EMAIL_API via Paperclip (HTTP {code})."
        )
    raise ErreurGestion(
        "Clé absente : HOSTINGER_EMAIL_API n'est pas dans l'environnement et "
        "PAPERCLIP_API_KEY n'est pas fourni pour la lire depuis Paperclip."
    )


def base_hostinger() -> str:
    return os.environ.get("HOSTINGER_MAIL_API_BASE", HOSTINGER_BASE_DEFAUT).rstrip("/")


def base_paperclip() -> str:
    base = os.environ.get("PAPERCLIP_API_URL", PAPERCLIP_BASE_DEFAUT).rstrip("/")
    if not base.endswith("/api"):
        base += "/api"
    return base


def entetes_paperclip() -> dict:
    entetes = {}
    cle = os.environ.get("PAPERCLIP_API_KEY", "").strip()
    if cle:
        entetes["Authorization"] = f"Bearer {cle}"
    run_id = os.environ.get("PAPERCLIP_RUN_ID", "").strip()
    if run_id:
        entetes["X-Paperclip-Run-Id"] = run_id
    return entetes


def issue_id_par_defaut() -> str | None:
    return os.environ.get("PAPERCLIP_TASK_ID") or None


# ---------------------------------------------------------------------------
# Chemins / stockage JSON
# ---------------------------------------------------------------------------

def dossier_commune(commune: str) -> Path:
    return PROSPECTION / commune


def dossier_brouillons(commune: str) -> Path:
    return dossier_commune(commune) / "brouillons"


def chemin_brouillon(commune: str, brouillon_id: str) -> Path:
    return dossier_brouillons(commune) / f"{brouillon_id}.json"


def charger_brouillon(brouillon_id: str, commune: str | None = None) -> tuple[dict, Path]:
    if commune:
        chemin = chemin_brouillon(commune, brouillon_id)
        if not chemin.exists():
            raise ErreurGestion(f"Brouillon introuvable : {chemin}")
        return json.loads(chemin.read_text(encoding="utf-8")), chemin
    trouves = sorted(PROSPECTION.glob(f"*/brouillons/{brouillon_id}.json"))
    if not trouves:
        raise ErreurGestion(f"Brouillon introuvable : {brouillon_id}")
    if len(trouves) > 1:
        raise ErreurGestion(f"Plusieurs brouillons portent l'id {brouillon_id}; précisez --commune.")
    return json.loads(trouves[0].read_text(encoding="utf-8")), trouves[0]


def enregistrer_brouillon(brouillon: dict, chemin: Path) -> None:
    chemin.parent.mkdir(parents=True, exist_ok=True)
    temporaire = chemin.with_suffix(".json.tmp")
    temporaire.write_text(json.dumps(brouillon, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporaire.replace(chemin)


def journaliser(brouillon: dict, message: str) -> None:
    brouillon.setdefault("journal", []).append({"date": iso(), "evenement": message})


# ---------------------------------------------------------------------------
# Référentiel restaurants-cibles.csv
# ---------------------------------------------------------------------------

def lire_etablissement_reference(commune: str, nom: str) -> dict:
    chemin = dossier_commune(commune) / "restaurants-cibles.csv"
    if not chemin.exists():
        raise ErreurGestion(f"Référentiel introuvable : {chemin}")
    with chemin.open(newline="", encoding="utf-8-sig") as f:
        lignes = list(csv.DictReader(f))
    cle = nom.strip().casefold()
    for ligne in lignes:
        if (ligne.get("nom") or "").strip().casefold() == cle:
            if not (ligne.get("source_url") or "").strip():
                raise ErreurGestion(
                    f"L'établissement « {nom} » n'a pas de source_url dans restaurants-cibles.csv."
                )
            return ligne
    raise ErreurGestion(
        f"Établissement « {nom} » absent de {chemin.name} : impossible d'envoyer une donnée non sourcée."
    )


def valider_destinataire(destinataire: str) -> str:
    destinataire = destinataire.strip()
    if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[A-Za-z]{2,}", destinataire):
        raise ErreurGestion(f"Adresse destinataire invalide : {destinataire!r}")
    domaine = destinataire.rsplit("@", 1)[1].lower()
    if domaine in DOMAINES_PERSONNELS:
        raise ErreurGestion(
            f"Adresse personnelle refusée ({destinataire}) : la prospection utilise une adresse professionnelle."
        )
    return destinataire


def valider_corps(corps: str) -> None:
    if not corps.strip():
        raise ErreurGestion("Le corps du message est vide.")
    if not re.search(r"d[ée]sinscri|ne plus recevoir|\bstop\b", corps, re.IGNORECASE):
        raise ErreurGestion(
            "Le corps doit contenir une mention de désinscription (ex. « répondez STOP pour ne plus recevoir d'email »)."
        )


# ---------------------------------------------------------------------------
# API Hostinger Mail
# ---------------------------------------------------------------------------

def hostinger_requete(cle: str, methode: str, chemin: str, corps: dict | None = None) -> tuple[int, object]:
    url = base_hostinger() + chemin
    return requete_http(methode, url, corps=corps, entetes={"Authorization": f"Bearer {cle}"})


def trouver_mailbox(cle: str, adresse: str) -> str:
    code, charge = hostinger_requete(cle, "GET", "/api/v1/me")
    if code != 200 or not isinstance(charge, dict):
        raise ErreurGestion(f"Vérification de l'accès Hostinger impossible (HTTP {code}).")
    boites = ((charge.get("data") or {}).get("mailboxes")) or []
    for boite in boites:
        if str(boite.get("address", "")).lower() == adresse.lower():
            return str(boite["resourceId"])
    raise ErreurGestion(
        f"La boîte {adresse} n'apparaît pas dans GET /api/v1/me : la clé n'a pas accès à cette boîte."
    )


def corps_message(brouillon: dict) -> dict:
    return {
        "to": [brouillon["to"]],
        "displayName": EXPEDITEUR_AFFICHE,
        "subject": brouillon["subject"],
        "text": brouillon["text"],
    }


def trouver_dossier_envoyes(cle: str, mailbox_id: str) -> str:
    code, charge = hostinger_requete(cle, "GET", f"/api/v1/mailboxes/{mailbox_id}/folders")
    if code != 200 or not isinstance(charge, dict):
        raise ErreurGestion(f"Liste des dossiers Hostinger indisponible (HTTP {code}).")
    dossiers = charge.get("data") or []
    for dossier in dossiers:
        if dossier.get("specialUse") == "\\Sent":
            return str(dossier["path"])
    for dossier in dossiers:
        if str(dossier.get("name", "")).lower() == "sent" or str(dossier.get("path", "")).endswith(".Sent"):
            return str(dossier["path"])
    raise ErreurGestion("Dossier Envoyés introuvable dans la boîte Hostinger.")


def message_dans_envoyes(cle: str, mailbox_id: str, brouillon: dict) -> bool:
    dossier = trouver_dossier_envoyes(cle, mailbox_id)
    chemin_dossier = urllib.parse.quote(dossier, safe="")
    code, charge = hostinger_requete(
        cle, "GET", f"/api/v1/mailboxes/{mailbox_id}/folders/{chemin_dossier}/messages?perPage=25&sort=-uid"
    )
    if code != 200 or not isinstance(charge, dict):
        raise ErreurGestion(f"Lecture du dossier Envoyés impossible (HTTP {code}).")
    destinataire = brouillon["to"].lower()
    for message in charge.get("data") or []:
        if (message.get("subject") or "").strip() != brouillon["subject"].strip():
            continue
        adresses = [str(d.get("address", "")).lower() for d in (message.get("to") or [])]
        if destinataire in adresses:
            return True
    return False


# ---------------------------------------------------------------------------
# API Paperclip (interactions d'approbation)
# ---------------------------------------------------------------------------

def creer_carte_approbation(brouillon: dict, issue_id: str) -> dict:
    base = base_paperclip()
    empreinte = brouillon["sha256_contenu"][:16]
    details = (
        "**Aucun email ne part sans ton accord sur cette carte.**\n\n"
        f"- **Établissement** : {brouillon['nom_etablissement']} ({brouillon['commune']})\n"
        f"- **Destinataire** : {brouillon['to']}\n"
        f"- **Source de l'adresse** : {brouillon['source_url']}\n"
        f"- **Objet** : {brouillon['subject']}\n"
        f"- **Brouillon Hostinger** : uid `{brouillon.get('hostinger_uid')}` dans `{brouillon.get('hostinger_folder')}` "
        f"(boîte {brouillon.get('mailbox')})\n"
        f"- **Empreinte du contenu** : `{brouillon['sha256_contenu']}`\n\n"
        "**Corps complet :**\n\n"
        f"```text\n{brouillon['text']}\n```\n\n"
        "Accepter = j'envoie ce message exact via l'API Hostinger et je le retrouve dans le dossier Envoyés. "
        "Refuser = rien n'est envoyé. Toute modification du texte après accord nécessite une nouvelle carte. "
        "Sans réponse sous 7 jours, le brouillon expire sans être envoyé."
    )
    charge = {
        "kind": "request_confirmation",
        "idempotencyKey": f"brouillon-mail:{brouillon['id']}:{empreinte}",
        "title": f"Approuver l'email à {brouillon['nom_etablissement']} — {brouillon['subject']}",
        "continuationPolicy": "wake_assignee",
        "resolverPolicy": "human_only",
        "payload": {
            "version": 1,
            "prompt": (
                f"Approuves-tu l'envoi de cet email à {brouillon['to']} "
                f"({brouillon['nom_etablissement']}) ?"
            ),
            "acceptLabel": "Approuver et envoyer",
            "rejectLabel": "Refuser l'envoi",
            "rejectRequiresReason": True,
            "rejectReasonLabel": "Pourquoi cet email ne doit-il pas partir ?",
            "allowDeclineReason": True,
            "supersedeOnUserComment": False,
            "detailsMarkdown": details,
        },
    }
    code, reponse = requete_http(
        "POST", f"{base}/issues/{issue_id}/interactions", corps=charge, entetes=entetes_paperclip()
    )
    if code not in (200, 201) or not isinstance(reponse, dict):
        raise ErreurGestion(f"Création de la carte Paperclip impossible (HTTP {code}) : {reponse}")
    return reponse


def recuperer_interaction(issue_id: str, interaction_id: str) -> dict:
    base = base_paperclip()
    code, charge = requete_http("GET", f"{base}/issues/{issue_id}/interactions", entetes=entetes_paperclip())
    if code != 200:
        raise ErreurGestion(f"Lecture des interactions Paperclip impossible (HTTP {code}).")
    interactions: list = []
    if isinstance(charge, list):
        interactions = charge
    elif isinstance(charge, dict):
        brut = charge.get("interactions", [])
        if isinstance(brut, list):
            interactions = brut
    for interaction in interactions:
        if isinstance(interaction, dict) and interaction.get("id") == interaction_id:
            return interaction
    raise ErreurGestion(f"Interaction Paperclip {interaction_id} introuvable sur la tâche {issue_id}.")


def etat_approbation(interaction: dict) -> tuple[str, str | None]:
    """Renvoie ('approuve'|'refuse'|'en_attente'|'expire', motif)."""
    statut = str(interaction.get("status", "")).lower()
    brut_resultat = interaction.get("result")
    resultat: dict = brut_resultat if isinstance(brut_resultat, dict) else {}
    issue = str(resultat.get("outcome", "")).lower()

    if statut in ("accepted", "answered") or issue == "accepted":
        if not interaction.get("resolvedByUserId"):
            raise ErreurGestion(
                "L'approbation enregistrée n'a pas été donnée par un humain (resolvedByUserId absent) : envoi refusé."
            )
        return "approuve", None
    if statut == "rejected" or issue == "rejected":
        motif = resultat.get("reason") or interaction.get("reason") or "refus sans motif"
        return "refuse", str(motif)
    if statut in ("expired", "withdrawn") or issue in ("expired", "stale_target", "superseded_by_comment", "withdrawn"):
        return "expire", str(issue or statut)
    return "en_attente", None


# ---------------------------------------------------------------------------
# Suivi prospects
# ---------------------------------------------------------------------------

def mettre_a_jour_suivi(brouillon: dict, date_envoi: dt.datetime) -> dict:
    chemin = dossier_commune(brouillon["commune"]) / "suivi-prospects.csv"
    if not chemin.exists():
        return {"maj": False, "raison": f"{chemin.name} absent"}
    with chemin.open(newline="", encoding="utf-8-sig") as f:
        lecteur = csv.DictReader(f)
        colonnes = lecteur.fieldnames or []
        lignes = list(lecteur)
    cible = brouillon["nom_etablissement"].strip().casefold()
    avant = None
    apres = None
    today = date_envoi.date()
    for ligne in lignes:
        if (ligne.get("nom") or "").strip().casefold() == cible:
            avant = dict(ligne)
            if (ligne.get("statut") or "").strip() == "a_appeler":
                ligne["statut"] = "appele"
            if not (ligne.get("etape") or "").strip() or ligne.get("etape") == "prospection":
                ligne["etape"] = "contact"
            ligne["date_dernier_contact"] = today.isoformat()
            ligne["canal"] = "email"
            ligne["prochaine_action"] = "Relance email J+3"
            ligne["date_prochaine_action"] = (today + dt.timedelta(days=3)).isoformat()
            apres = dict(ligne)
            break
    if apres is None:
        return {"maj": False, "raison": f"{brouillon['nom_etablissement']} absent de suivi-prospects.csv"}
    with chemin.open("w", newline="", encoding="utf-8") as f:
        ecrivain = csv.DictWriter(f, fieldnames=colonnes, lineterminator="\n")
        ecrivain.writeheader()
        for ligne in lignes:
            ecrivain.writerow({c: ligne.get(c, "") for c in colonnes})
    return {"maj": True, "avant": avant, "apres": apres}


# ---------------------------------------------------------------------------
# Commandes
# ---------------------------------------------------------------------------

def commande_creer(args) -> int:
    commune = args.commune.strip()
    nom = args.etablissement.strip()
    reference = lire_etablissement_reference(commune, nom)
    destinataire = valider_destinataire(args.destinataire)
    if args.objet and args.objet_fichier:
        raise ErreurGestion("Donne --objet ou --objet-fichier, pas les deux.")
    if args.corps and args.corps_fichier:
        raise ErreurGestion("Donne --corps ou --corps-fichier, pas les deux.")
    objet = (args.objet or (Path(args.objet_fichier).read_text(encoding="utf-8") if args.objet_fichier else "")).strip()
    corps = (args.corps or (Path(args.corps_fichier).read_text(encoding="utf-8") if args.corps_fichier else "")).strip()
    if not objet:
        raise ErreurGestion("L'objet du message est obligatoire.")
    valider_corps(corps)

    maintenant = maintenant_utc()
    brouillon_id = f"{commune}-{slugifier(nom)}-{maintenant.strftime('%Y%m%d')}"
    dossier = dossier_brouillons(commune)
    dossier.mkdir(parents=True, exist_ok=True)

    if chemin_brouillon(commune, brouillon_id).exists():
        raise ErreurGestion(f"Un brouillon existe déjà pour cet établissement aujourd'hui ({brouillon_id}).")
    for existant in sorted(dossier.glob("*.json")):
        donnees = json.loads(existant.read_text(encoding="utf-8"))
        if (
            str(donnees.get("nom_etablissement", "")).strip().casefold() == nom.casefold()
            and donnees.get("statut") in STATUTS_ACTIFS
        ):
            raise ErreurGestion(
                f"Un brouillon actif existe déjà pour « {nom} » ({donnees['id']}, statut {donnees['statut']}) : "
                "anti-doublon. Reprends ce brouillon ou attends son issue."
            )

    cle = charger_cle_hostinger()
    adresse_boite = os.environ.get("HOSTINGER_MAILBOX_ADDRESS", BOITE_DEFAUT)
    mailbox_id = trouver_mailbox(cle, adresse_boite)

    brouillon = {
        "id": brouillon_id,
        "commune": commune,
        "nom_etablissement": reference["nom"],
        "to": destinataire,
        "subject": objet,
        "text": corps,
        "sha256_contenu": sha256_contenu(destinataire, objet, corps),
        "mailbox": adresse_boite,
        "mailbox_resource_id": mailbox_id,
        "hostinger_uid": None,
        "hostinger_folder": None,
        "statut": "brouillon",
        "paperclip_interaction_id": None,
        "paperclip_issue_id": None,
        "date_creation": iso(maintenant),
        "date_approbation": None,
        "date_envoi": None,
        "date_expiration": (maintenant + dt.timedelta(days=EXPIRATION_JOURS)).isoformat(),
        "source_url": args.source_email.strip(),
        "source_referentiel": reference.get("source_url", ""),
        "verifie_dans_envoyes": None,
        "journal": [],
    }
    journaliser(brouillon, f"création prévue pour {destinataire}")

    code, reponse = hostinger_requete(cle, "POST", f"/api/v1/mailboxes/{mailbox_id}/drafts", corps_message(brouillon))
    if code not in (200, 201) or not isinstance(reponse, dict):
        raise ErreurGestion(f"Création du brouillon Hostinger impossible (HTTP {code}) : {reponse}")
    donnees = reponse.get("data") or {}
    brouillon["hostinger_uid"] = donnees.get("uid")
    brouillon["hostinger_folder"] = donnees.get("folder")
    chemin = chemin_brouillon(commune, brouillon_id)
    journaliser(
        brouillon,
        f"brouillon Hostinger créé uid={brouillon['hostinger_uid']} dossier={brouillon['hostinger_folder']}",
    )
    enregistrer_brouillon(brouillon, chemin)
    print(f"Brouillon créé : {brouillon_id}")
    print(f"  JSON : {chemin}")
    print(f"  Hostinger : uid={brouillon['hostinger_uid']} dossier={brouillon['hostinger_folder']} boîte={adresse_boite}")
    print("  Rien n'a été envoyé. Étape suivante : notifier --issue-id <tâche>.")
    return 0


def commande_notifier(args) -> int:
    brouillon, chemin = charger_brouillon(args.id, args.commune)
    issue_id = args.issue_id or issue_id_par_defaut()
    if not issue_id:
        raise ErreurGestion("Tâche Paperclip manquante : passe --issue-id ou définis PAPERCLIP_TASK_ID.")
    if brouillon.get("statut") == "envoye":
        raise ErreurGestion("Ce brouillon est déjà envoyé : aucune nouvelle carte.")
    if brouillon.get("statut") == "refuse":
        raise ErreurGestion("Ce brouillon a été refusé : crée un nouveau brouillon après correction.")
    if brouillon.get("paperclip_interaction_id"):
        interaction = recuperer_interaction(brouillon["paperclip_issue_id"], brouillon["paperclip_interaction_id"])
        etat, _ = etat_approbation(interaction)
        if etat == "en_attente":
            print(f"Carte déjà en attente : {brouillon['paperclip_interaction_id']} (rien de recréé).")
            return 0

    interaction = creer_carte_approbation(brouillon, issue_id)
    brouillon["paperclip_interaction_id"] = interaction.get("id")
    brouillon["paperclip_issue_id"] = issue_id
    brouillon["statut"] = "en_attente_approbation"
    if not brouillon.get("date_expiration"):
        brouillon["date_expiration"] = (maintenant_utc() + dt.timedelta(days=EXPIRATION_JOURS)).isoformat()
    journaliser(brouillon, f"carte d'approbation Paperclip créée {brouillon['paperclip_interaction_id']}")
    enregistrer_brouillon(brouillon, chemin)
    print(f"Carte d'approbation créée : {brouillon['paperclip_interaction_id']}")
    print(f"  Statut : en_attente_approbation (expire le {brouillon['date_expiration'][:10]} sans envoi)")
    return 0


def synchroniser_statut(brouillon: dict, chemin: Path) -> str:
    """Synchronise le statut depuis la carte Paperclip. Renvoie l'état Paperclip."""
    if not brouillon.get("paperclip_interaction_id"):
        return "sans_carte"
    interaction = recuperer_interaction(brouillon["paperclip_issue_id"], brouillon["paperclip_interaction_id"])
    etat, motif = etat_approbation(interaction)
    if etat == "approuve":
        if brouillon["statut"] != "envoye":
            brouillon["statut"] = "approuve"
        if not brouillon.get("date_approbation"):
            brouillon["date_approbation"] = interaction.get("resolvedAt") or iso()
        journaliser(brouillon, "approbation humaine enregistrée")
    elif etat == "refuse":
        if brouillon["statut"] != "envoye":
            brouillon["statut"] = "refuse"
            brouillon["motif_refus"] = motif
            journaliser(brouillon, f"refus humain : {motif}")
    elif etat == "expire":
        if brouillon["statut"] != "envoye":
            brouillon["statut"] = "expire"
            journaliser(brouillon, f"carte expirée : {motif}")
    enregistrer_brouillon(brouillon, chemin)
    return etat


def commande_verifier(args) -> int:
    brouillon, chemin = charger_brouillon(args.id, args.commune)
    if not brouillon.get("paperclip_interaction_id"):
        print(f"Statut : {brouillon['statut']} (aucune carte Paperclip).")
        return 0
    etat = synchroniser_statut(brouillon, chemin)
    print(f"Statut : {brouillon['statut']} (carte Paperclip : {etat})")
    if brouillon.get("motif_refus"):
        print(f"Motif de refus : {brouillon['motif_refus']}")
    return 0


def verifier_verrou_envoi() -> None:
    """Verrou global, refus par défaut : aucun envoi sans autorisation écrite du board.

    - `prospection/outbound-gel.json` avec `gele: true` → tout envoi est refusé.
    - `prospection/autorisation-envoi.json` absent, incomplet ou `envoyer: false` → refus.
    Une approbation de brouillon ne suffit pas : le board doit avoir levé le gel et
    déposé l'autorisation (décideur, référence de la décision, date).
    """
    gel = PROSPECTION / "outbound-gel.json"
    if gel.exists():
        try:
            donnees = json.loads(gel.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            raise ErreurGestion(f"Gel outbound illisible ({exc}) : envoi refusé par défaut.")
        if donnees.get("gele"):
            raise ErreurGestion(
                "Gel outbound actif (prospection/outbound-gel.json) : aucun envoi tant que le board "
                f"ne l'a pas levé explicitement. Motif : {donnees.get('motif', 'non précisé')}"
            )
    autorisation = PROSPECTION / "autorisation-envoi.json"
    if not autorisation.exists():
        raise ErreurGestion(
            "Aucune autorisation d'envoi active (prospection/autorisation-envoi.json absent) : "
            "envoi refusé par défaut. Le board doit déposer cette autorisation avec la référence "
            "de sa décision."
        )
    try:
        donnees = json.loads(autorisation.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ErreurGestion(f"Autorisation d'envoi illisible ({exc}) : envoi refusé.")
    if donnees.get("envoyer") is not True:
        raise ErreurGestion("Autorisation d'envoi non active (`envoyer` différent de true) : aucun envoi.")
    for champ in ("decide_par", "reference", "date"):
        if not str(donnees.get(champ) or "").strip():
            raise ErreurGestion(
                f"Autorisation d'envoi incomplète (champ `{champ}` manquant) : aucun envoi."
            )


def commande_envoyer(args) -> int:
    brouillon, chemin = charger_brouillon(args.id, args.commune)
    if brouillon.get("statut") == "envoye":
        raise ErreurGestion("Ce brouillon est déjà marqué envoyé : renvoi refusé (idempotence).")

    # (0) Verrou global : refus par défaut tant que le board n'a pas autorisé les envois
    verifier_verrou_envoi()

    # (a) Contenu inchangé depuis la création / l'approbation
    hash_actuel = sha256_contenu(brouillon["to"], brouillon["subject"], brouillon["text"])
    if hash_actuel != brouillon.get("sha256_contenu"):
        brouillon["statut"] = "brouillon"
        brouillon["paperclip_interaction_id"] = None
        brouillon["paperclip_issue_id"] = None
        brouillon["date_approbation"] = None
        journaliser(brouillon, "contenu modifié : approbation invalidée, nouvelle carte requise")
        enregistrer_brouillon(brouillon, chemin)
        raise ErreurGestion(
            "Le contenu a changé depuis la création (sha256 différent) : approbation invalidée, "
            "aucun envoi. Statut repassé à brouillon ; crée une nouvelle carte avec notifier."
        )

    if not brouillon.get("paperclip_interaction_id"):
        raise ErreurGestion("Aucune carte d'approbation Paperclip liée à ce brouillon : envoi refusé.")

    # (b) Approbation humaine réelle sur CETTE carte
    etat = synchroniser_statut(brouillon, chemin)
    if etat == "refuse":
        raise ErreurGestion(f"Approbation refusée ({brouillon.get('motif_refus')}) : aucun envoi.")
    if etat == "expire":
        raise ErreurGestion("Carte expirée : aucun envoi. Il faut une nouvelle carte.")
    if etat != "approuve":
        expiration = brouillon.get("date_expiration")
        if expiration:
            try:
                date_exp = dt.datetime.fromisoformat(expiration.replace("Z", "+00:00"))
                if maintenant_utc() > date_exp:
                    brouillon["statut"] = "expire"
                    journaliser(brouillon, "expiration à 7 jours dépassée sans réponse : aucun envoi")
                    enregistrer_brouillon(brouillon, chemin)
                    raise ErreurGestion("Approbation expirée (7 jours sans réponse) : aucun envoi.")
            except ValueError:
                pass
        raise ErreurGestion("La carte Paperclip n'est pas encore approuvée par un humain : aucun envoi.")

    # (c) Envoi
    cle = charger_cle_hostinger()
    mailbox_id = brouillon.get("mailbox_resource_id") or trouver_mailbox(cle, brouillon["mailbox"])
    brouillon["statut"] = "approuve"
    enregistrer_brouillon(brouillon, chemin)

    code, reponse = hostinger_requete(
        cle, "POST", f"/api/v1/mailboxes/{mailbox_id}/send", corps_message(brouillon)
    )
    if code not in (200, 202, 204):
        raise ErreurGestion(f"Envoi Hostinger refusé (HTTP {code}) : {reponse}")

    maintenant = maintenant_utc()
    brouillon["statut"] = "envoye"
    brouillon["date_envoi"] = iso(maintenant)
    journaliser(brouillon, "email envoyé via l'API Hostinger après approbation humaine")
    enregistrer_brouillon(brouillon, chemin)

    # Vérification dans le dossier Envoyés (quelques secondes de délai de dispatch)
    tentatives = int(os.environ.get("HOSTINGER_VERIF_TENTATIVES", "5"))
    delai = float(os.environ.get("HOSTINGER_VERIF_DELAI_SECONDES", "2"))
    verifie = False
    derniere_erreur = None
    for tentative in range(max(1, tentatives)):
        try:
            if message_dans_envoyes(cle, mailbox_id, brouillon):
                verifie = True
                break
        except ErreurGestion as exc:
            derniere_erreur = str(exc)
        if tentative + 1 < tentatives:
            time.sleep(delai)
    brouillon["verifie_dans_envoyes"] = verifie
    journaliser(brouillon, f"vérification dossier Envoyés : {'ok' if verifie else 'absente'}")
    suivi = mettre_a_jour_suivi(brouillon, maintenant)
    brouillon["suivi_maj"] = suivi
    enregistrer_brouillon(brouillon, chemin)

    print(f"Email envoyé : {brouillon['id']} -> {brouillon['to']}")
    print(f"  Vérifié dans Envoyés : {'oui' if verifie else 'NON'}")
    print(f"  Suivi prospects mis à jour : {'oui' if suivi.get('maj') else 'non (' + str(suivi.get('raison')) + ')'}")
    if not verifie:
        if derniere_erreur:
            print(f"  Dernière erreur de vérification : {derniere_erreur}")
        print("  ATTENTION : le message est accepté par Hostinger mais introuvable dans Envoyés pour l'instant ; "
              "ne pas renvoyer, vérifier dans le webmail.")
        return 1
    return 0


def commande_lister(args) -> int:
    motif = f"{args.commune}/brouillons/*.json" if args.commune else "*/brouillons/*.json"
    fichiers = sorted(PROSPECTION.glob(motif))
    if not fichiers:
        print("Aucun brouillon.")
        return 0
    print(f"{'id':<58} {'statut':<24} {'destinataire':<32} {'objet'}")
    for fichier in fichiers:
        b = json.loads(fichier.read_text(encoding="utf-8"))
        print(f"{b.get('id', ''):<58} {b.get('statut', ''):<24} {b.get('to', ''):<32} {b.get('subject', '')}")
    return 0


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

def construire_parseur() -> argparse.ArgumentParser:
    parseur = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sous = parseur.add_subparsers(dest="commande", required=True)

    p_creer = sous.add_parser("creer", help="Crée le brouillon Hostinger + le JSON de suivi (aucun envoi).")
    p_creer.add_argument("--commune", required=True, help="Slug du dossier prospection/<commune>.")
    p_creer.add_argument("--etablissement", required=True, help="Nom exact dans restaurants-cibles.csv.")
    p_creer.add_argument("--destinataire", required=True, help="Adresse email professionnelle du destinataire.")
    p_creer.add_argument("--source-email", required=True, help="URL/document d'où vient l'adresse email.")
    p_creer.add_argument("--objet")
    p_creer.add_argument("--objet-fichier")
    p_creer.add_argument("--corps")
    p_creer.add_argument("--corps-fichier")
    p_creer.set_defaults(fonction=commande_creer)

    p_notifier = sous.add_parser("notifier", help="Crée la carte d'approbation Paperclip pour un brouillon.")
    p_notifier.add_argument("id")
    p_notifier.add_argument("--commune")
    p_notifier.add_argument("--issue-id", help="Tâche Paperclip (défaut : PAPERCLIP_TASK_ID).")
    p_notifier.set_defaults(fonction=commande_notifier)

    p_envoyer = sous.add_parser("envoyer", help="Envoie le brouillon après approbation humaine vérifiée.")
    p_envoyer.add_argument("id")
    p_envoyer.add_argument("--commune")
    p_envoyer.set_defaults(fonction=commande_envoyer)

    p_verifier = sous.add_parser("verifier", help="Synchronise le statut avec la carte Paperclip (aucun envoi).")
    p_verifier.add_argument("id")
    p_verifier.add_argument("--commune")
    p_verifier.set_defaults(fonction=commande_verifier)

    p_lister = sous.add_parser("lister", help="Liste les brouillons.")
    p_lister.add_argument("--commune")
    p_lister.set_defaults(fonction=commande_lister)
    return parseur


def main(argv: list[str] | None = None) -> int:
    args = construire_parseur().parse_args(argv)
    try:
        return args.fonction(args)
    except ErreurGestion as exc:
        print(f"ERREUR : {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
