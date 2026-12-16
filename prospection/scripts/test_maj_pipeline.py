#!/usr/bin/env python3
"""Tests unitaires de maj_pipeline.py (stdlib uniquement, aucun accès réseau).

Lancer :
    python3 -m unittest prospection/scripts/test_maj_pipeline.py -v
"""

from __future__ import annotations

import datetime as dt
import importlib.util
import sys
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("maj_pipeline.py")
spec = importlib.util.spec_from_file_location("maj_pipeline", SCRIPT)
assert spec and spec.loader
maj = importlib.util.module_from_spec(spec)
sys.modules["maj_pipeline"] = maj
spec.loader.exec_module(maj)

AUJOURDHUI = dt.date(2026, 12, 15)


def reference(nom: str, score: str = "A") -> dict[str, str]:
    return {
        "nom": nom,
        "telephone": "05 00 00 00 00",
        "score_priorite": score,
        "type_cuisine": "Kebab",
        "note_avis": "4,5",
        "nb_avis": "120",
        "signaux": "file midi",
        "source_url": "https://exemple.fr/resto",
    }


def ligne(nom: str, **champs: str) -> dict[str, str]:
    base = {
        "nom": nom,
        "telephone": "05 00 00 00 00",
        "score_priorite": "A",
        "statut": "a_appeler",
        "etape": "prospection",
        "date_dernier_contact": "",
        "canal": "",
        "prochaine_action": "",
        "date_prochaine_action": "",
        "levier": "",
        "objections": "",
        "notes": "",
        "source_url": "https://exemple.fr/resto",
    }
    base.update(champs)
    return base


def lignes_tableau(pipeline: str) -> dict[str, str]:
    """Retourne les lignes du tableau de conversion indexées par libellé."""
    resultat: dict[str, str] = {}
    for brute in pipeline.splitlines():
        if not brute.startswith("| ") or brute.startswith("|---"):
            continue
        cellules = [c.strip() for c in brute.strip("|").split("|")]
        if len(cellules) >= 4 and cellules[2].isdigit():
            resultat[cellules[0]] = cellules[2]
    return resultat


class TestControlerDates(unittest.TestCase):
    def test_dates_vides_acceptees(self):
        self.assertEqual(maj.controler_dates("", ""), [])

    def test_egalite_acceptee(self):
        self.assertEqual(maj.controler_dates("2026-12-15", "2026-12-15"), [])

    def test_format_invalide_refuse(self):
        erreurs = maj.controler_dates("15/12/2026", "2026-12-18")
        self.assertEqual(len(erreurs), 1)
        self.assertIn("date_dernier_contact invalide", erreurs[0])

    def test_format_invalide_prochaine_refuse(self):
        erreurs = maj.controler_dates("2026-12-15", "demain")
        self.assertEqual(len(erreurs), 1)
        self.assertIn("date_prochaine_action invalide", erreurs[0])

    def test_antériorité_refusée(self):
        erreurs = maj.controler_dates("2026-12-15", "2026-12-14")
        self.assertEqual(len(erreurs), 1)
        self.assertIn("antérieure", erreurs[0])


class TestControlerStatutsEcrits(unittest.TestCase):
    def test_canal_email_accepte(self):
        suivi = [
            ligne(
                "Resto A",
                statut="contacte_email",
                etape="contact",
                canal="email",
                date_dernier_contact="2026-12-15",
                date_prochaine_action="2026-12-18",
            )
        ]
        self.assertEqual(maj.controler([reference("Resto A")], suivi), [])

    def test_canal_instagram_dm_accepte(self):
        suivi = [
            ligne(
                "Resto A",
                statut="relance_1",
                etape="contact",
                canal="instagram_dm",
                date_dernier_contact="2026-12-12",
                date_prochaine_action="2026-12-19",
            )
        ]
        self.assertEqual(maj.controler([reference("Resto A")], suivi), [])

    def test_canal_appel_refuse_sur_statut_ecrit(self):
        suivi = [
            ligne(
                "Resto A",
                statut="contacte_email",
                etape="contact",
                canal="appel",
                date_dernier_contact="2026-12-15",
            )
        ]
        erreurs = maj.controler([reference("Resto A")], suivi)
        self.assertEqual(len(erreurs), 1)
        self.assertIn("exige un canal parmi", erreurs[0])

    def test_canal_vide_refuse_sur_statut_ecrit(self):
        suivi = [
            ligne(
                "Resto A",
                statut="relance_2",
                etape="contact",
                canal="",
                date_dernier_contact="2026-12-15",
            )
        ]
        erreurs = maj.controler([reference("Resto A")], suivi)
        self.assertTrue(any("exige un canal parmi" in e for e in erreurs))

    def test_date_dernier_contact_obligatoire(self):
        suivi = [
            ligne(
                "Resto A",
                statut="contacte_email",
                etape="contact",
                canal="email",
                date_dernier_contact="",
            )
        ]
        erreurs = maj.controler([reference("Resto A")], suivi)
        self.assertTrue(any("exige date_dernier_contact" in e for e in erreurs))

    def test_date_prochaine_action_anterieure_refusee(self):
        suivi = [
            ligne(
                "Resto A",
                statut="relance_1",
                etape="contact",
                canal="email",
                date_dernier_contact="2026-12-15",
                date_prochaine_action="2026-12-14",
            )
        ]
        erreurs = maj.controler([reference("Resto A")], suivi)
        self.assertTrue(any("antérieure" in e for e in erreurs))


class TestConstruirePipeline(unittest.TestCase):
    def test_conversion_ecrit_vers_rdv_reste_dans_cohorte_ecrite(self):
        refs = [reference("Resto A"), reference("Resto B")]
        suivi = [
            ligne(
                "Resto A",
                statut="rdv",
                etape="rdv",
                canal="email",
                date_dernier_contact="2026-12-15",
                prochaine_action="Démo",
                date_prochaine_action="2026-12-18",
            ),
            ligne(
                "Resto B",
                statut="appele",
                etape="contact",
                canal="appel",
                date_dernier_contact="2026-12-14",
                prochaine_action="Rappeler",
                date_prochaine_action="2026-12-17",
            ),
        ]
        pipeline = maj.construire_pipeline(refs, suivi, AUJOURDHUI)
        tableau = lignes_tableau(pipeline)
        self.assertEqual(tableau["Contactés par écrit"], "1")
        self.assertEqual(tableau["Appelés"], "1")
        self.assertEqual(tableau["Contactés (appel ou écrit)"], "2")
        self.assertEqual(tableau["RDV obtenus"], "1")
        self.assertIn("Taux appel → RDV : 0.0 %", pipeline)
        self.assertIn("écrit → RDV : 100.0 %", pipeline)

    def test_conversion_appel_comptee_dans_appeles(self):
        refs = [reference("Resto A")]
        suivi = [
            ligne(
                "Resto A",
                statut="rdv",
                etape="rdv",
                canal="appel",
                date_dernier_contact="2026-12-15",
            )
        ]
        pipeline = maj.construire_pipeline(refs, suivi, AUJOURDHUI)
        tableau = lignes_tableau(pipeline)
        self.assertEqual(tableau["Appelés"], "1")
        self.assertEqual(tableau["Contactés par écrit"], "0")
        self.assertEqual(tableau["Contactés (appel ou écrit)"], "1")
        self.assertIn("Taux appel → RDV : 100.0 %", pipeline)
        self.assertIn("écrit → RDV : —", pipeline)

    def test_section_outbound_ecrit_en_cours(self):
        refs = [reference("Resto A"), reference("Resto B")]
        suivi = [
            ligne(
                "Resto A",
                statut="relance_1",
                etape="contact",
                canal="email",
                date_dernier_contact="2026-12-12",
                prochaine_action="Relance 2",
                date_prochaine_action="2026-12-19",
            ),
            ligne(
                "Resto B",
                statut="contacte_email",
                etape="contact",
                canal="instagram_dm",
                date_dernier_contact="2026-12-14",
                prochaine_action="Relance 1",
                date_prochaine_action="2026-12-17",
            ),
        ]
        pipeline = maj.construire_pipeline(refs, suivi, AUJOURDHUI)
        self.assertIn("## Outbound écrit en cours (e-mail / DM Instagram)", pipeline)
        self.assertIn("| Resto B | A | contacte_email | instagram_dm |", pipeline)
        self.assertIn("| Resto A | A | relance_1 | email |", pipeline)
        # Tri par échéance : Resto B (17/12) avant Resto A (19/12)
        self.assertLess(pipeline.index("| Resto B | A | contacte_email"), pipeline.index("| Resto A | A | relance_1"))

    def test_section_outbound_ecrit_vide(self):
        refs = [reference("Resto A")]
        suivi = [ligne("Resto A")]
        pipeline = maj.construire_pipeline(refs, suivi, AUJOURDHUI)
        self.assertIn("_Aucun prospect dans la séquence écrite._", pipeline)


class TestControlerEmailEtPause(unittest.TestCase):
    def test_email_identique_accepte(self):
        ref = reference("Resto A")
        ref["email"] = "contact@resto-a.fr"
        suivi = [ligne("Resto A", email="contact@resto-a.fr")]
        self.assertEqual(maj.controler([ref], suivi), [])

    def test_email_different_refuse(self):
        ref = reference("Resto A")
        ref["email"] = "contact@resto-a.fr"
        suivi = [ligne("Resto A", email="autre@resto-a.fr")]
        erreurs = maj.controler([ref], suivi)
        self.assertEqual(len(erreurs), 1)
        self.assertIn("email différent du CSV source", erreurs[0])

    def test_email_vide_accepte(self):
        ref = reference("Resto A")
        ref["email"] = "contact@resto-a.fr"
        suivi = [ligne("Resto A", email="")]
        self.assertEqual(maj.controler([ref], suivi), [])

    def test_statut_en_pause_accepte_et_hors_tunnel(self):
        refs = [reference("Resto A")]
        suivi = [ligne("Resto A", statut="en_pause", etape="prospection")]
        self.assertEqual(maj.controler(refs, suivi), [])
        pipeline = maj.construire_pipeline(refs, suivi, AUJOURDHUI)
        self.assertIn("| en_pause | 1 |", pipeline)
        tableau = lignes_tableau(pipeline)
        self.assertEqual(tableau["Contactés (appel ou écrit)"], "0")

    def test_init_reprend_email_de_la_reference(self):
        ref = reference("Resto A")
        ref["email"] = "contact@resto-a.fr"
        suivi: list[dict[str, str]] = []
        self.assertEqual(maj.init_lignes_manquantes([ref], suivi), 1)
        self.assertEqual(suivi[0]["email"], "contact@resto-a.fr")


class TestPipelineGlobal(unittest.TestCase):
    def test_vue_globale_compte_la_sequence_ecrite_et_les_pauses(self):
        refs = [reference("Resto A"), reference("Resto B", score="B")]
        refs[1]["email"] = "contact@resto-b.fr"
        suivi = [
            ligne(
                "Resto A",
                statut="contacte_email",
                etape="contact",
                canal="email",
                date_dernier_contact="2026-12-15",
                prochaine_action="Relance J+3",
                date_prochaine_action="2026-12-18",
            ),
            ligne("Resto B", score="B", statut="en_pause", etape="prospection"),
        ]
        pipeline = maj.construire_pipeline_global([("commune-test", refs, suivi)], AUJOURDHUI)
        self.assertIn("# Pipeline de prospection — vue consolidée de toutes les communes", pipeline)
        self.assertIn("| Commune Test |", pipeline)
        # Un contact écrit est bien compté dans le tunnel consolidé.
        self.assertIn("| Contactés par écrit | 1 | 50.0 % |", pipeline)
        self.assertIn("| Contactés (appel ou écrit) | 1 | 50.0 % |", pipeline)
        self.assertIn("| en_pause | 1 |", pipeline)
        self.assertIn("Contacts initiaux réalisés cette semaine : **1 / 25**", pipeline)


if __name__ == "__main__":
    unittest.main()
