#!/usr/bin/env python3
"""Tests unitaires de rescorer_prospects.py (stdlib uniquement, aucun accès réseau).

Lancer :
    python3 -m unittest prospection/scripts/test_rescorer_prospects.py -v
"""

from __future__ import annotations

import contextlib
import csv
import importlib.util
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).with_name("rescorer_prospects.py")
spec = importlib.util.spec_from_file_location("rescorer_prospects", SCRIPT)
assert spec and spec.loader
rescorer = importlib.util.module_from_spec(spec)
sys.modules["rescorer_prospects"] = rescorer
spec.loader.exec_module(rescorer)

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


def ecrire_csv(path: Path, colonnes: list[str], lignes: list[dict[str, str]]) -> None:
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=colonnes, lineterminator="\n")
        w.writeheader()
        for ligne in lignes:
            w.writerow({c: ligne.get(c, "") for c in colonnes})


def lire_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


class BaseRescorer(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="rescorer-test-"))
        self.prospection = self.tmp / "prospection"
        (self.prospection / "scripts").mkdir(parents=True)
        self.commune = self.prospection / "commune-test"
        self.commune.mkdir()
        ecrire_csv(
            self.commune / "restaurants-cibles.csv",
            REF_COLONNES,
            [
                {"nom": "Resto A", "score_priorite": "B", "date_verif": "2026-12-15", "telephone": "05 00 00 00 01", "email": "", "source_url": "https://a.fr"},
                {"nom": "Resto B", "score_priorite": "B", "date_verif": "2026-12-15", "telephone": "05 00 00 00 02", "email": "", "source_url": "https://b.fr"},
                {"nom": "Resto C", "score_priorite": "C", "date_verif": "2026-12-15", "telephone": "05 00 00 00 03", "email": "", "source_url": "https://c.fr"},
            ],
        )
        ecrire_csv(
            self.commune / "suivi-prospects.csv",
            SUIVI_COLONNES,
            [
                {"nom": "Resto A", "telephone": "05 00 00 00 01", "score_priorite": "B", "statut": "a_appeler", "etape": "prospection"},
                {"nom": "Resto B", "telephone": "05 00 00 00 02", "score_priorite": "B", "statut": "appele", "etape": "contact", "date_dernier_contact": "2026-12-10", "canal": "appel"},
                {"nom": "Resto C", "telephone": "05 00 00 00 03", "score_priorite": "C", "statut": "pas_cible", "etape": "hors_cible"},
            ],
        )
        self.decisions = self.prospection / "rescoring" / "2026-12-15.csv"
        self.decisions.parent.mkdir(parents=True)
        with self.decisions.open("w", newline="", encoding="utf-8") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow(["commune", "nom", "ancien_score", "nouveau_score", "motif"])
            w.writerow(["commune-test", "Resto A", "B", "C", "bar à tapas assis"])
            w.writerow(["commune-test", "Resto B", "B", "A", "indépendant rapide, 100+ avis"])
            w.writerow(["commune-test", "Resto C", "C", "B", "à reconsidérer"])

    def _lancer(self, *args: str) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(rescorer, "__file__", str(self.prospection / "scripts" / "rescorer_prospects.py")):
            with mock.patch.object(sys, "argv", ["rescorer_prospects.py", "--decisions", "prospection/rescoring/2026-12-15.csv", "--date", "2026-12-16", *args]):
                with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                    code = rescorer.main()
        return code, out.getvalue(), err.getvalue()

    def _snapshot(self) -> tuple[str, str]:
        return (
            (self.commune / "restaurants-cibles.csv").read_text(encoding="utf-8"),
            (self.commune / "suivi-prospects.csv").read_text(encoding="utf-8"),
        )


class TestRescorer(BaseRescorer):
    def test_audit_n_ecrit_rien(self):
        avant = self._snapshot()
        code, out, err = self._lancer("--audit")
        self.assertEqual(code, 0, err)
        self.assertIn("[audit] commune-test | Resto A : B → C", out)
        self.assertEqual(self._snapshot(), avant)
        self.assertFalse((self.commune / "re-scoring-2026-12-16.md").exists())

    def test_application_met_a_jour_scores_statuts_et_journal(self):
        code, out, err = self._lancer()
        self.assertEqual(code, 0, err)

        refs = {l["nom"]: l for l in lire_csv(self.commune / "restaurants-cibles.csv")}
        self.assertEqual(refs["Resto A"]["score_priorite"], "C")
        self.assertEqual(refs["Resto A"]["date_verif"], "2026-12-16")
        self.assertEqual(refs["Resto B"]["score_priorite"], "A")
        self.assertEqual(refs["Resto C"]["score_priorite"], "B")

        suivis = {l["nom"]: l for l in lire_csv(self.commune / "suivi-prospects.csv")}
        # Jamais contacté : statut/étape suivent le nouveau score.
        self.assertEqual(suivis["Resto A"]["statut"], "pas_cible")
        self.assertEqual(suivis["Resto A"]["etape"], "hors_cible")
        self.assertIn("Re-scoré B→C le 2026-12-16 : bar à tapas assis", suivis["Resto A"]["notes"])
        # Déjà contacté : le statut n'est pas écrasé, seul le score change.
        self.assertEqual(suivis["Resto B"]["statut"], "appele")
        self.assertEqual(suivis["Resto B"]["etape"], "contact")
        self.assertEqual(suivis["Resto B"]["score_priorite"], "A")
        self.assertEqual(suivis["Resto C"]["statut"], "a_appeler")
        self.assertEqual(suivis["Resto C"]["etape"], "prospection")

        journal = (self.commune / "re-scoring-2026-12-16.md").read_text(encoding="utf-8")
        self.assertIn("# Re-scoring — commune-test (2026-12-16)", journal)
        self.assertIn("| Resto A | B | C | bar à tapas assis |", journal)
        self.assertIn("| Resto B | B | A |", journal)

    def test_idempotence_sans_doublon_de_note(self):
        code, _, err = self._lancer()
        self.assertEqual(code, 0, err)
        apres_application = self._snapshot()
        journal_apres_application = (self.commune / "re-scoring-2026-12-16.md").read_text(encoding="utf-8")

        code, out, err = self._lancer()
        self.assertEqual(code, 0, err)
        self.assertIn("[déjà appliqué] commune-test | Resto A : C", out)
        self.assertEqual(self._snapshot(), apres_application)
        self.assertEqual(
            (self.commune / "re-scoring-2026-12-16.md").read_text(encoding="utf-8"),
            journal_apres_application,
        )

    def test_decision_obsolete_refusee_sans_ecriture(self):
        # Le score réel de Resto B est B, la décision attend A → refus avant écriture.
        with self.decisions.open("w", newline="", encoding="utf-8") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow(["commune", "nom", "ancien_score", "nouveau_score", "motif"])
            w.writerow(["commune-test", "Resto B", "A", "C", "décision obsolète"])
        avant = self._snapshot()
        code, _, err = self._lancer()
        self.assertEqual(code, 1)
        self.assertIn("décision obsolète", err)
        self.assertEqual(self._snapshot(), avant)
        self.assertFalse((self.commune / "re-scoring-2026-12-16.md").exists())


if __name__ == "__main__":
    unittest.main()
