#!/usr/bin/env python3
"""Tests unitaires de cadence_hebdo.py (stdlib uniquement, aucun accès réseau).

Lancer :
    python3 -m unittest prospection/scripts/test_cadence_hebdo.py -v
"""

from __future__ import annotations

import contextlib
import csv
import datetime as dt
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).with_name("cadence_hebdo.py")
spec = importlib.util.spec_from_file_location("cadence_hebdo", SCRIPT)
assert spec and spec.loader
cad = importlib.util.module_from_spec(spec)
sys.modules["cadence_hebdo"] = cad
spec.loader.exec_module(cad)

REF_COLONNES = [
    "nom", "type_cuisine", "adresse", "telephone", "site_web", "instagram",
    "note_avis", "nb_avis", "independant", "commande_en_ligne", "presence_uber_eats",
    "presence_deliveroo", "score_priorite", "signaux", "source_url", "date_verif", "email",
]
SUIVI_COLONNES = [
    "nom", "telephone", "score_priorite", "statut", "etape", "date_dernier_contact",
    "canal", "prochaine_action", "date_prochaine_action", "levier", "objections",
    "notes", "source_url", "email",
]


def ref(nom: str, score: str = "A", **champs: str) -> dict[str, str]:
    ligne = {
        "nom": nom,
        "type_cuisine": "kebab",
        "adresse": "1 rue Test",
        "telephone": "05 00 00 00 00",
        "site_web": "non vérifié",
        "instagram": "non vérifié",
        "note_avis": "4,5",
        "nb_avis": "120",
        "independant": "oui",
        "commande_en_ligne": "non vérifié",
        "presence_uber_eats": "non vérifié",
        "presence_deliveroo": "non vérifié",
        "score_priorite": score,
        "signaux": "file midi",
        "source_url": "https://exemple.fr/resto",
        "date_verif": "2026-12-15",
        "email": "",
    }
    ligne.update(champs)
    return ligne


def suivi(nom: str, score: str = "A", statut: str = "a_appeler", **champs: str) -> dict[str, str]:
    ligne = {
        "nom": nom,
        "telephone": "05 00 00 00 00",
        "score_priorite": score,
        "statut": statut,
        "etape": "prospection",
        "date_dernier_contact": "",
        "canal": "",
        "prochaine_action": "",
        "date_prochaine_action": "",
        "levier": "",
        "objections": "",
        "notes": "",
        "source_url": "https://exemple.fr/resto",
        "email": "",
    }
    ligne.update(champs)
    return ligne


def ecrire_csv(path: Path, colonnes: list[str], lignes: list[dict[str, str]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=colonnes, lineterminator="\n")
        w.writeheader()
        for ligne in lignes:
            w.writerow({c: ligne.get(c, "") for c in colonnes})


def lire_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


class BaseCadence(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="cadence-hebdo-test-"))
        self.prospection = self.tmp / "prospection"
        (self.prospection / "scripts").mkdir(parents=True)
        self.commune = self.prospection / "commune-test"
        self.commune.mkdir()
        self._ecrire_gel(gele=True)

    def _ecrire_gel(self, gele: bool) -> None:
        (self.prospection / "outbound-gel.json").write_text(
            json.dumps({"gele": gele, "depuis": "2026-12-15", "motif": "gel de test"}),
            encoding="utf-8",
        )

    def _ecrire_commune(self, refs: list[dict[str, str]], suivis: list[dict[str, str]]) -> None:
        ecrire_csv(self.commune / "restaurants-cibles.csv", REF_COLONNES, refs)
        ecrire_csv(self.commune / "suivi-prospects.csv", SUIVI_COLONNES, suivis)

    def _lancer(self, *args: str) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(cad, "__file__", str(self.prospection / "scripts" / "cadence_hebdo.py")):
            with mock.patch.object(sys, "argv", ["cadence_hebdo.py", *args]):
                with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                    code = cad.main()
        return code, out.getvalue(), err.getvalue()

    def _rapport(self) -> str:
        return (self.prospection / "rapports" / "rapport-hebdo-2026-W51.md").read_text(encoding="utf-8")


class TestGelEtSelection(BaseCadence):
    def test_gel_actif_aucun_contact_planifie(self):
        refs = [ref("Resto A"), ref("Resto B", score="B", email="contact@resto-b.fr")]
        suivis = [suivi("Resto A"), suivi("Resto B", score="B")]
        self._ecrire_commune(refs, suivis)

        code, out, _ = self._lancer("--today", "2026-12-15")
        self.assertEqual(code, 0)
        rapport = self._rapport()
        self.assertIn("CADENCE GELÉE", rapport)
        self.assertIn("0 contact planifié", out)
        self.assertIn("_Cadence gelée par le board : aucun contact planifié.", rapport)
        # Aucune date de prochaine action n'est écrite sans --apply, et avec --apply non plus sous gel.
        code, out, _ = self._lancer("--today", "2026-12-15", "--apply")
        self.assertEqual(code, 0)
        self.assertIn("0 contact planifié", out)
        for ligne in lire_csv(self.commune / "suivi-prospects.csv"):
            self.assertEqual(ligne["date_prochaine_action"], "")
            self.assertEqual(ligne["prochaine_action"], "")

    def test_reste_de_l_objectif_et_exclusions_en_pause_pas_cible(self):
        self._ecrire_gel(gele=False)
        refs = [
            ref("Resto A"),
            ref("Resto B", score="B", email="contact@resto-b.fr"),
            ref("Resto B2", score="B", email="contact@resto-b2.fr"),
            ref("En pause"),
            ref("Pas cible", score="C"),
        ]
        suivis = [
            suivi("Resto A"),
            suivi("Resto B", score="B"),
            suivi("Resto B2", score="B"),
            suivi("En pause", statut="en_pause"),
            suivi("Pas cible", score="C", statut="pas_cible", etape="hors_cible"),
            # Contact écrit déjà réalisé cette semaine : compte pour le reste de l'objectif.
            suivi(
                "Deja Contacte",
                statut="contacte_email",
                etape="contact",
                canal="email",
                date_dernier_contact="2026-12-15",
                date_prochaine_action="2026-12-18",
            ),
        ]
        refs.append(ref("Deja Contacte"))
        self._ecrire_commune(refs, suivis)

        code, out, _ = self._lancer("--today", "2026-12-15", "--objectif", "3", "--apply")
        self.assertEqual(code, 0)
        self.assertIn("2 contacts planifiés", out)
        rapport = self._rapport()
        # Le contact écrit de la semaine est compté dans le tunnel et dans le reste de l'objectif.
        self.assertIn("Contacts réalisés cette semaine : **1 / 25**", rapport)
        self.assertIn("| Contactés (appelés / email envoyés) | 1 |", rapport)
        self.assertIn("objectif 3 — 2 restant(s)", rapport)

        lignes = {l["nom"]: l for l in lire_csv(self.commune / "suivi-prospects.csv")}
        planifies = [nom for nom, l in lignes.items() if l["prochaine_action"]]
        self.assertEqual(sorted(planifies), ["Resto A", "Resto B"])
        self.assertEqual(lignes["En pause"]["prochaine_action"], "")
        self.assertEqual(lignes["En pause"]["date_prochaine_action"], "")
        self.assertEqual(lignes["Pas cible"]["prochaine_action"], "")
        self.assertEqual(lignes["Deja Contacte"]["prochaine_action"], "")

    def test_selection_ignore_les_statuts_ecrits_et_relances_deja_en_cours(self):
        self._ecrire_gel(gele=False)
        refs = [ref("Resto A"), ref("Contacte E"), ref("Relance Un")]
        suivis = [
            suivi("Resto A"),
            suivi("Contacte E", statut="contacte_email", etape="contact", canal="email", date_dernier_contact="2026-12-10"),
            suivi("Relance Un", statut="relance_1", etape="contact", canal="email", date_dernier_contact="2026-12-12"),
        ]
        self._ecrire_commune(refs, suivis)
        code, out, _ = self._lancer("--today", "2026-12-15", "--apply")
        self.assertEqual(code, 0)
        self.assertIn("1 contact planifié", out)
        lignes = {l["nom"]: l for l in lire_csv(self.commune / "suivi-prospects.csv")}
        self.assertTrue(lignes["Resto A"]["date_prochaine_action"])
        self.assertEqual(lignes["Contacte E"]["prochaine_action"], "")
        self.assertEqual(lignes["Relance Un"]["prochaine_action"], "")


class TestRelancesEtTunnel(unittest.TestCase):
    def test_statuts_contactes_incluent_la_sequence_ecrite(self):
        self.assertTrue({"contacte_email", "relance_1", "relance_2", "relance_3"} <= cad.STATUTS_CONTACTES)
        self.assertNotIn("en_pause", cad.STATUTS_CONTACTES)
        self.assertNotIn("pas_cible", cad.STATUTS_CONTACTES)

    def test_relances_j3_j7_j14_dues_selon_statut(self):
        communes = [
            {
                "slug": "commune-test",
                "suivi": [
                    suivi("Contact J0", statut="contacte_email", date_dernier_contact="2026-12-15", date_prochaine_action="2026-12-18"),
                    suivi("Relance 1", statut="relance_1", date_dernier_contact="2026-12-15", date_prochaine_action="2026-12-22"),
                    suivi("Relance 2", statut="relance_2", date_dernier_contact="2026-12-15", date_prochaine_action="2026-12-29"),
                    suivi("Contact futur", statut="contacte_email", date_dernier_contact="2026-12-16", date_prochaine_action="2026-12-26"),
                    suivi("Pause", statut="en_pause"),
                    suivi("Hors cible", statut="pas_cible"),
                ],
            }
        ]
        # Le 18/12 : seule la relance J+3 du contact du 15/12 est due.
        dues = cad.relances_dues(communes, dt.date(2026, 12, 18))
        self.assertEqual([(e, s["nom"]) for _, e, _, s in dues], [("J+3", "Contact J0")])
        # Le 22/12 : J+3 (en retard) + J+7.
        dues = cad.relances_dues(communes, dt.date(2026, 12, 22))
        self.assertEqual(sorted((e, s["nom"]) for _, e, _, s in dues),
                         [("J+3", "Contact J0"), ("J+7", "Relance 1")])
        # Le 29/12 : J+3, J+7 et J+14 ; le contact futur (19/12) est dû aussi en J+3.
        dues = cad.relances_dues(communes, dt.date(2026, 12, 29))
        etiquettes = sorted((e, s["nom"]) for _, e, _, s in dues)
        self.assertIn(("J+3", "Contact J0"), etiquettes)
        self.assertIn(("J+7", "Relance 1"), etiquettes)
        self.assertIn(("J+14", "Relance 2"), etiquettes)
        self.assertIn(("J+3", "Contact futur"), etiquettes)
        self.assertNotIn("Pause", [s["nom"] for _, _, _, s in dues])
        self.assertNotIn("Hors cible", [s["nom"] for _, _, _, s in dues])

    def test_relance_repli_sans_date_prochaine_action(self):
        communes = [
            {
                "slug": "commune-test",
                "suivi": [
                    suivi("Contact J0", statut="contacte_email", date_dernier_contact="2026-12-15"),
                ],
            }
        ]
        self.assertEqual(cad.relances_dues(communes, dt.date(2026, 12, 17)), [])
        dues = cad.relances_dues(communes, dt.date(2026, 12, 18))
        self.assertEqual(len(dues), 1)
        self.assertEqual(dues[0][1], "J+3")

    def test_rapport_affiche_les_relances_dues(self):
        tmp = Path(tempfile.mkdtemp(prefix="cadence-relance-test-"))
        prospection = tmp / "prospection"
        (prospection / "scripts").mkdir(parents=True)
        (prospection / "outbound-gel.json").write_text(json.dumps({"gele": False}), encoding="utf-8")
        commune = prospection / "commune-test"
        commune.mkdir()
        ecrire_csv(commune / "restaurants-cibles.csv", REF_COLONNES, [ref("Contact J0", email="contact@j0.fr")])
        ecrire_csv(
            commune / "suivi-prospects.csv",
            SUIVI_COLONNES,
            [
                suivi(
                    "Contact J0",
                    statut="contacte_email",
                    etape="contact",
                    canal="email",
                    date_dernier_contact="2026-12-15",
                    date_prochaine_action="2026-12-18",
                )
            ],
        )
        out = io.StringIO()
        with mock.patch.object(cad, "__file__", str(prospection / "scripts" / "cadence_hebdo.py")):
            with mock.patch.object(sys, "argv", ["cadence_hebdo.py", "--today", "2026-12-18"]):
                with contextlib.redirect_stdout(out):
                    self.assertEqual(cad.main(), 0)
        rapport = (prospection / "rapports" / "rapport-hebdo-2026-W51.md").read_text(encoding="utf-8")
        self.assertIn("| Échéance | Relance | Commune | Nom | Statut | Téléphone | Email |", rapport)
        self.assertIn("| 2026-12-18 | J+3 | Commune Test | Contact J0 | contacte_email |", rapport)

    def test_rapport_deux_relances_le_meme_jour_meme_commune(self):
        tmp = Path(tempfile.mkdtemp(prefix="cadence-relance-egale-test-"))
        prospection = tmp / "prospection"
        (prospection / "scripts").mkdir(parents=True)
        (prospection / "outbound-gel.json").write_text(json.dumps({"gele": False}), encoding="utf-8")
        commune = prospection / "commune-test"
        commune.mkdir()
        ecrire_csv(
            commune / "restaurants-cibles.csv",
            REF_COLONNES,
            [ref("Contact A", email="contact@a.fr"), ref("Contact B", email="contact@b.fr")],
        )
        ecrire_csv(
            commune / "suivi-prospects.csv",
            SUIVI_COLONNES,
            [
                suivi(
                    "Contact A",
                    statut="contacte_email",
                    etape="contact",
                    canal="email",
                    date_dernier_contact="2026-12-15",
                    date_prochaine_action="2026-12-18",
                ),
                suivi(
                    "Contact B",
                    statut="contacte_email",
                    etape="contact",
                    canal="email",
                    date_dernier_contact="2026-12-15",
                    date_prochaine_action="2026-12-18",
                ),
            ],
        )
        out = io.StringIO()
        with mock.patch.object(cad, "__file__", str(prospection / "scripts" / "cadence_hebdo.py")):
            with mock.patch.object(sys, "argv", ["cadence_hebdo.py", "--today", "2026-12-18"]):
                with contextlib.redirect_stdout(out):
                    self.assertEqual(cad.main(), 0)
        rapport = (prospection / "rapports" / "rapport-hebdo-2026-W51.md").read_text(encoding="utf-8")
        self.assertIn("| 2026-12-18 | J+3 | Commune Test | Contact A |", rapport)
        self.assertIn("| 2026-12-18 | J+3 | Commune Test | Contact B |", rapport)


if __name__ == "__main__":
    unittest.main()
