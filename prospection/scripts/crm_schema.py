#!/usr/bin/env python3
"""Source unique du schéma du mini-CRM de prospection Bipcarte.

Regroupe les statuts, étapes, canaux et colonnes du suivi utilisés par
`maj_pipeline.py`, `cadence_hebdo.py`, `geler_contacts_incident.py`,
`generer_lot_reprise.py` et les autres scripts de prospection, pour éviter
les écarts de listes entre scripts.

Python stdlib uniquement, aucun accès réseau.
"""

from __future__ import annotations

STATUTS = [
    "a_appeler",
    "en_pause",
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
# Tous les statuts « contactés » (appel ou écrit), utilisés pour le tunnel hebdomadaire.
# `en_pause` et `a_appeler` en sont exclus : aucun contact réalisé comptabilisé.
STATUTS_CONTACTES = set(STATUTS_ECRIT + STATUTS_APRES_CONTACT)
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
    "en_pause": "prospection",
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
    "email",
]

# Domaines d'adresses personnelles / grand public refusées par le protocole
# d'envoi (voir `gestion_brouillons_mail_hostinger.py::valider_destinataire`).
DOMAINES_PERSONNELS = {
    "gmail.com", "googlemail.com", "yahoo.fr", "yahoo.com", "hotmail.fr",
    "hotmail.com", "outlook.fr", "outlook.com", "live.fr", "live.com",
    "orange.fr", "wanadoo.fr", "free.fr", "sfr.fr", "laposte.net", "icloud.com",
    "aol.com", "protonmail.com", "proton.me",
}


def est_email_professionnel(adresse: str) -> bool:
    """Vrai si l'adresse est exploitable en prospection (domaine non grand public)."""
    adresse = (adresse or "").strip()
    if "@" not in adresse:
        return False
    domaine = adresse.rsplit("@", 1)[1].lower()
    return domaine not in DOMAINES_PERSONNELS
