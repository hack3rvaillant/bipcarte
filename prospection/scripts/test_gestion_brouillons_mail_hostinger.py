#!/usr/bin/env python3
"""Tests locaux SANS envoi réel du script gestion_brouillons_mail_hostinger.py.

Un faux serveur HTTP local simule l'API Hostinger Mail et l'API Paperclip.
Aucune requête ne sort vers Internet, aucun email réel n'est envoyé.

Lancer :
    /opt/homebrew/bin/python3.13 -m unittest prospection/scripts/test_gestion_brouillons_mail_hostinger.py -v
"""

from __future__ import annotations

import csv
import datetime as dt
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

SCRIPT = Path(__file__).with_name("gestion_brouillons_mail_hostinger.py")
CLE_TEST = "test-key-ne-jamais-journaliser"

COMMUNE = "commune-test"
ETABLISSEMENT = "Kebab Test"
DESTINATAIRE = "contact@kebab-test.fr"
SOURCE_EMAIL = "https://exemple.fr/contact-kebab-test"
OBJET = "Commander à table par QR code — Kebab Test"
CORPS = (
    "Bonjour,\n\n"
    "Je suis Léon, de Bipcarte. On aide les restos indépendants à prendre les commandes à table "
    "par QR code, sans app et sans borne, paiement au comptoir.\n\n"
    "Démo de 3 minutes : https://staging.bipcarte.fr (menu « Kebab du Coin »).\n\n"
    "Répondez STOP pour ne plus recevoir d'email de ma part.\n\n"
    "Léon — Bipcarte\n"
)


class EtatFauxServeur:
    def __init__(self):
        self.mailboxes = [{"resourceId": "ACdemo", "address": "demo@bipcarte.fr"}]
        self.drafts: dict[int, dict] = {}
        self.prochain_uid = 1
        self.sent: list[dict] = []
        self.interactions: list[dict] = []
        self.prochain_id_interaction = 1
        self.requetes_send = 0


def construire_serveur(etat: EtatFauxServeur):
    class Gestionnaire(BaseHTTPRequestHandler):
        def log_message(self, *_args):
            return  # silencieux

        def _json(self, code: int, charge=None):
            brut = b"" if charge is None else json.dumps(charge, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            if charge is not None:
                self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(brut)))
            self.end_headers()
            if brut:
                self.wfile.write(brut)

        def _corps(self):
            longueur = int(self.headers.get("Content-Length") or 0)
            if not longueur:
                return None
            return json.loads(self.rfile.read(longueur).decode("utf-8"))

        def _auth_hostinger(self) -> bool:
            return self.headers.get("Authorization") == f"Bearer {CLE_TEST}"

        def do_GET(self):
            chemin = self.path.split("?", 1)[0]
            if chemin.startswith("/api/v1"):
                if not self._auth_hostinger():
                    return self._json(401, {"error": "unauthorized"})
                if chemin == "/api/v1/me":
                    return self._json(200, {"data": {"orderResourceId": "ORtest", "mailboxes": etat.mailboxes}})
                if chemin == "/api/v1/mailboxes/ACdemo/folders":
                    return self._json(200, {
                        "data": [
                            {"path": "INBOX.Drafts", "name": "Drafts", "specialUse": "\\Drafts"},
                            {"path": "INBOX.Sent", "name": "Sent", "specialUse": "\\Sent"},
                        ],
                        "pagination": {"page": 1, "perPage": 25, "total": 2, "totalPages": 1},
                    })
                if chemin == "/api/v1/mailboxes/ACdemo/folders/INBOX.Sent/messages":
                    messages = [
                        {
                            "uid": i + 1,
                            "path": "INBOX.Sent",
                            "date": m["date"],
                            "subject": m["subject"],
                            "to": [{"address": a} for a in m["to"]],
                        }
                        for i, m in enumerate(etat.sent)
                    ]
                    return self._json(200, {
                        "data": list(reversed(messages)),
                        "pagination": {"page": 1, "perPage": 25, "total": len(messages), "totalPages": 1},
                    })
                return self._json(404, {"error": "not found"})

            # Paperclip : GET /api/issues/{issueId}/interactions
            if chemin.startswith("/api/issues/") and chemin.endswith("/interactions"):
                return self._json(200, etat.interactions)
            return self._json(404, {"error": "not found"})

        def do_POST(self):
            chemin = self.path.split("?", 1)[0]
            corps = self._corps()
            if chemin.startswith("/api/v1"):
                if not self._auth_hostinger():
                    return self._json(401, {"error": "unauthorized"})
                if chemin == "/api/v1/mailboxes/ACdemo/drafts":
                    uid = etat.prochain_uid
                    etat.prochain_uid += 1
                    etat.drafts[uid] = corps
                    return self._json(201, {"data": {"uid": uid, "folder": "INBOX.Drafts"}})
                if chemin == "/api/v1/mailboxes/ACdemo/send":
                    etat.requetes_send += 1
                    etat.sent.append({
                        "subject": corps.get("subject"),
                        "to": corps.get("to") or [],
                        "text": corps.get("text"),
                        "date": dt.datetime.now(dt.timezone.utc).isoformat().replace("+00:00", "Z"),
                    })
                    return self._json(204, None)
                return self._json(404, {"error": "not found"})

            # Paperclip : POST /api/issues/{issueId}/interactions
            if chemin.startswith("/api/issues/") and chemin.endswith("/interactions"):
                interaction = {
                    "id": f"interaction-{etat.prochain_id_interaction}",
                    "kind": corps.get("kind"),
                    "status": "pending",
                    "idempotencyKey": corps.get("idempotencyKey"),
                    "title": corps.get("title"),
                    "payload": corps.get("payload"),
                    "effectiveResolverPolicy": corps.get("resolverPolicy"),
                    "resolvedByUserId": None,
                    "resolvedByAgentId": None,
                    "result": None,
                    "resolvedAt": None,
                }
                etat.prochain_id_interaction += 1
                etat.interactions.append(interaction)
                return self._json(201, interaction)
            return self._json(404, {"error": "not found"})

    return ThreadingHTTPServer(("127.0.0.1", 0), Gestionnaire)


class BaseTest(unittest.TestCase):
    def setUp(self):
        self.etat = EtatFauxServeur()
        self.serveur = construire_serveur(self.etat)
        self.thread = threading.Thread(target=self.serveur.serve_forever, daemon=True)
        self.thread.start()
        self.base_url = f"http://127.0.0.1:{self.serveur.server_address[1]}"
        self.tmp = Path(tempfile.mkdtemp(prefix="brouillons-mail-test-"))
        self.prospection = self.tmp / "prospection"
        self.commune = self.prospection / COMMUNE
        self.commune.mkdir(parents=True)
        with (self.commune / "restaurants-cibles.csv").open("w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=["nom", "type_cuisine", "source_url", "date_verif"])
            w.writeheader()
            w.writerow({"nom": ETABLISSEMENT, "type_cuisine": "kebab", "source_url": SOURCE_EMAIL, "date_verif": "2026-12-15"})
        colonnes = [
            "nom", "telephone", "score_priorite", "statut", "etape", "date_dernier_contact", "canal",
            "prochaine_action", "date_prochaine_action", "levier", "objections", "notes", "source_url",
        ]
        self.colonnes_suivi = colonnes
        with (self.commune / "suivi-prospects.csv").open("w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=colonnes)
            w.writeheader()
            w.writerow({"nom": ETABLISSEMENT, "score_priorite": "A", "statut": "a_appeler", "etape": "prospection"})

    def tearDown(self):
        self.serveur.shutdown()
        self.serveur.server_close()
        self.thread.join(timeout=2)
        shutil.rmtree(self.tmp, ignore_errors=True)

    def env(self, **surcharges):
        env = dict(os.environ)
        env.update({
            "HOSTINGER_EMAIL_API": CLE_TEST,
            "HOSTINGER_MAIL_API_BASE": self.base_url,
            "PAPERCLIP_API_URL": f"{self.base_url}/api",
            "PAPERCLIP_RUN_ID": "run-test",
            "PAPERCLIP_TASK_ID": "issue-test",
            "PROSPECTION_RACINE": str(self.prospection),
            "HOSTINGER_VERIF_TENTATIVES": "1",
            "HOSTINGER_VERIF_DELAI_SECONDES": "0",
        })
        env.update(surcharges)
        return env

    def lancer(self, *args, **env_sup):
        resultat = subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            capture_output=True,
            text=True,
            env=self.env(**env_sup),
        )
        return resultat

    def creer(self):
        res = self.lancer(
            "creer", "--commune", COMMUNE, "--etablissement", ETABLISSEMENT,
            "--destinataire", DESTINATAIRE, "--source-email", SOURCE_EMAIL,
            "--objet", OBJET, "--corps", CORPS,
        )
        self.assertEqual(res.returncode, 0, res.stderr + res.stdout)
        chemin = next((self.commune / "brouillons").glob("*.json"))
        return json.loads(chemin.read_text(encoding="utf-8")), chemin

    def notifier(self, brouillon_id):
        res = self.lancer("notifier", brouillon_id)
        self.assertEqual(res.returncode, 0, res.stderr + res.stdout)
        return self.etat.interactions[-1]

    def autoriser_envoi(self):
        """Dépose l'autorisation globale du board (verrou d'envoi levé)."""
        (self.prospection / "autorisation-envoi.json").write_text(json.dumps({
            "envoyer": True,
            "decide_par": "board",
            "reference": "test",
            "date": "2026-12-16",
        }), encoding="utf-8")

    def approuver(self, interaction, par_humain=True):
        interaction["status"] = "accepted"
        interaction["resolvedByUserId"] = "local-board" if par_humain else None
        interaction["resolvedAt"] = "2026-12-15T22:58:36.444Z"
        interaction["result"] = {"version": 1, "outcome": "accepted"}


class TestsFluxBrouillons(BaseTest):
    def test_creation_brouillon_sans_envoi(self):
        brouillon, _ = self.creer()
        self.assertEqual(brouillon["statut"], "brouillon")
        self.assertEqual(len(self.etat.drafts), 1)
        self.assertEqual(self.etat.requetes_send, 0)
        self.assertEqual(self.etat.sent, [])
        self.assertEqual(brouillon["hostinger_uid"], 1)
        self.assertEqual(brouillon["hostinger_folder"], "INBOX.Drafts")
        self.assertEqual(brouillon["sha256_contenu"], brouillon["sha256_contenu"].lower())
        self.assertEqual(len(brouillon["sha256_contenu"]), 64)

    def test_anti_doublon(self):
        self.creer()
        res = self.lancer(
            "creer", "--commune", COMMUNE, "--etablissement", ETABLISSEMENT,
            "--destinataire", DESTINATAIRE, "--source-email", SOURCE_EMAIL,
            "--objet", OBJET, "--corps", CORPS,
        )
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("existe déjà", res.stderr)
        self.assertEqual(len(self.etat.drafts), 1)

    def test_refus_envoi_sans_approbation(self):
        brouillon, _ = self.creer()
        self.notifier(brouillon["id"])
        self.autoriser_envoi()
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("pas encore approuvée", res.stderr)
        self.assertEqual(self.etat.requetes_send, 0)
        json_apres = json.loads((self.commune / "brouillons" / f"{brouillon['id']}.json").read_text(encoding="utf-8"))
        self.assertEqual(json_apres["statut"], "en_attente_approbation")
        self.assertEqual(self.etat.interactions[0]["payload"]["version"], 1)
        self.assertEqual(self.etat.interactions[0]["effectiveResolverPolicy"], "human_only")

    def test_refus_approbation_non_humaine(self):
        brouillon, _ = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction, par_humain=False)
        self.autoriser_envoi()
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("pas été donnée par un humain", res.stderr)
        self.assertEqual(self.etat.requetes_send, 0)

    def test_refus_si_contenu_modifie_apres_creation(self):
        brouillon, chemin = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction)
        self.autoriser_envoi()
        donnees = json.loads(chemin.read_text(encoding="utf-8"))
        donnees["text"] = donnees["text"] + "\nPS : ajout après coup.\n"
        chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent=2), encoding="utf-8")
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("sha256 différent", res.stderr)
        self.assertEqual(self.etat.requetes_send, 0)
        apres = json.loads(chemin.read_text(encoding="utf-8"))
        self.assertEqual(apres["statut"], "brouillon")
        self.assertIsNone(apres["paperclip_interaction_id"])

    def test_refus_envoi_sans_autorisation_globale(self):
        brouillon, _ = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction)
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("autorisation d'envoi", res.stderr.lower())
        self.assertEqual(self.etat.requetes_send, 0)

    def test_refus_envoi_si_gel_outbound(self):
        brouillon, _ = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction)
        self.autoriser_envoi()
        (self.prospection / "outbound-gel.json").write_text(json.dumps({
            "gele": True, "motif": "envois non approuvés du 15/12",
        }), encoding="utf-8")
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("gel outbound", res.stderr.lower())
        self.assertEqual(self.etat.requetes_send, 0)

    def test_refus_envoi_si_autorisation_inactive(self):
        brouillon, _ = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction)
        self.autoriser_envoi()
        (self.prospection / "autorisation-envoi.json").write_text(
            json.dumps({"envoyer": False}), encoding="utf-8"
        )
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertEqual(self.etat.requetes_send, 0)

    def test_envoi_apres_approbation_et_maj_suivi(self):
        brouillon, chemin = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction)
        self.autoriser_envoi()
        res = self.lancer("envoyer", brouillon["id"])
        self.assertEqual(res.returncode, 0, res.stderr + res.stdout)
        self.assertEqual(self.etat.requetes_send, 1)
        self.assertEqual(len(self.etat.sent), 1)
        self.assertEqual(self.etat.sent[0]["subject"], OBJET)
        self.assertEqual(self.etat.sent[0]["to"], [DESTINATAIRE])
        apres = json.loads(chemin.read_text(encoding="utf-8"))
        self.assertEqual(apres["statut"], "envoye")
        self.assertTrue(apres["verifie_dans_envoyes"])
        self.assertEqual(apres["date_approbation"], "2026-12-15T22:58:36.444Z")
        self.assertIsNotNone(apres["date_envoi"])
        with (self.commune / "suivi-prospects.csv").open(newline="", encoding="utf-8") as f:
            lignes = list(csv.DictReader(f))
        self.assertEqual(lignes[0]["statut"], "appele")
        self.assertEqual(lignes[0]["etape"], "contact")
        self.assertEqual(lignes[0]["canal"], "email")
        self.assertEqual(lignes[0]["date_dernier_contact"], dt.datetime.now(dt.timezone.utc).date().isoformat())
        # Deuxième envoi = idempotence
        res2 = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res2.returncode, 0)
        self.assertEqual(self.etat.requetes_send, 1)

    def test_refus_humain_aucun_envoi(self):
        brouillon, chemin = self.creer()
        interaction = self.notifier(brouillon["id"])
        interaction["status"] = "rejected"
        interaction["resolvedByUserId"] = "local-board"
        interaction["result"] = {"version": 1, "outcome": "rejected", "reason": "Ton trop commercial"}
        self.autoriser_envoi()
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertEqual(self.etat.requetes_send, 0)
        apres = json.loads(chemin.read_text(encoding="utf-8"))
        self.assertEqual(apres["statut"], "refuse")
        self.assertEqual(apres["motif_refus"], "Ton trop commercial")

    def test_expiration_7_jours_aucun_envoi(self):
        brouillon, chemin = self.creer()
        self.notifier(brouillon["id"])
        self.autoriser_envoi()
        donnees = json.loads(chemin.read_text(encoding="utf-8"))
        donnees["date_expiration"] = "2020-01-01T00:00:00+00:00"
        chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent=2), encoding="utf-8")
        res = self.lancer("envoyer", brouillon["id"])
        self.assertNotEqual(res.returncode, 0)
        self.assertEqual(self.etat.requetes_send, 0)
        apres = json.loads(chemin.read_text(encoding="utf-8"))
        self.assertEqual(apres["statut"], "expire")

    def test_boite_absente_bloque(self):
        self.etat.mailboxes = [{"resourceId": "ACautre", "address": "autre@bipcarte.fr"}]
        res = self.lancer(
            "creer", "--commune", COMMUNE, "--etablissement", ETABLISSEMENT,
            "--destinataire", DESTINATAIRE, "--source-email", SOURCE_EMAIL,
            "--objet", OBJET, "--corps", CORPS,
        )
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("n'apparaît pas", res.stderr)
        self.assertEqual(self.etat.drafts, {})

    def test_etablissement_hors_referentiel_refuse(self):
        res = self.lancer(
            "creer", "--commune", COMMUNE, "--etablissement", "Inconnu SARL",
            "--destinataire", DESTINATAIRE, "--source-email", SOURCE_EMAIL,
            "--objet", OBJET, "--corps", CORPS,
        )
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("absent", res.stderr)
        self.assertEqual(self.etat.drafts, {})

    def test_adresse_personnelle_refusee(self):
        res = self.lancer(
            "creer", "--commune", COMMUNE, "--etablissement", ETABLISSEMENT,
            "--destinataire", "kebab.test@gmail.com", "--source-email", SOURCE_EMAIL,
            "--objet", OBJET, "--corps", CORPS,
        )
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("personnelle", res.stderr)
        self.assertEqual(self.etat.drafts, {})

    def test_mention_desinscription_obligatoire(self):
        res = self.lancer(
            "creer", "--commune", COMMUNE, "--etablissement", ETABLISSEMENT,
            "--destinataire", DESTINATAIRE, "--source-email", SOURCE_EMAIL,
            "--objet", OBJET, "--corps", "Bonjour, venez découvrir Bipcarte.",
        )
        self.assertNotEqual(res.returncode, 0)
        self.assertIn("désinscription", res.stderr)
        self.assertEqual(self.etat.drafts, {})

    def test_cle_jamais_journalisee(self):
        brouillon, _ = self.creer()
        interaction = self.notifier(brouillon["id"])
        self.approuver(interaction)
        self.autoriser_envoi()
        res = self.lancer("envoyer", brouillon["id"])
        self.assertEqual(res.returncode, 0, res.stderr)
        for chemin in (self.commune / "brouillons").glob("*.json"):
            self.assertNotIn(CLE_TEST, chemin.read_text(encoding="utf-8"))
        self.assertNotIn(CLE_TEST, res.stdout + res.stderr)
        self.assertNotIn(CLE_TEST, json.dumps(self.etat.interactions))


if __name__ == "__main__":
    unittest.main(verbosity=2)
