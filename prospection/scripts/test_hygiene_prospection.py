#!/usr/bin/env python3
"""Contrôles d'hygiène des fichiers de prospection (stdlib, aucun réseau).

Verrouille les règles issues de l'incident du 15/12/2026 :
- un seul chemin d'envoi (le script d'envoi direct a été supprimé et n'est plus documenté) ;
- aucune adresse email grand public stockée dans les fichiers de prospection.

Lancer :
    python3 -m unittest prospection/scripts/test_hygiene_prospection.py -v
"""

from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
PROSPECTION = RACINE / "prospection"
DOSSIER_SCRIPTS = PROSPECTION / "scripts"
if str(DOSSIER_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(DOSSIER_SCRIPTS))

from crm_schema import est_email_professionnel  # noqa: E402

RE_EMAIL = re.compile(r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}")


class TestHygieneProspection(unittest.TestCase):
    def test_script_d_envoi_direct_supprime_et_non_documente(self):
        self.assertFalse((DOSSIER_SCRIPTS / "envoyer_emails_prospection.py").exists())
        readme = (PROSPECTION / "README.md").read_text(encoding="utf-8")
        self.assertNotIn("envoyer_emails_prospection", readme)
        self.assertNotIn("--send", readme)

    def test_aucune_adresse_grand_public_dans_les_fichiers_de_prospection(self):
        fichiers = [
            p
            for p in PROSPECTION.rglob("*")
            if p.is_file()
            and p.suffix in {".csv", ".json", ".md"}
            and "scripts" not in p.parts
        ]
        self.assertTrue(fichiers, "aucun fichier de prospection trouvé")
        fautifs = []
        for chemin in fichiers:
            for email in RE_EMAIL.findall(chemin.read_text(encoding="utf-8", errors="ignore")):
                if not est_email_professionnel(email):
                    fautifs.append(f"{chemin.relative_to(RACINE)}: {email}")
        self.assertEqual(fautifs, [])

    def test_aucune_reference_au_lien_staging_dans_les_kits(self):
        for kit in PROSPECTION.glob("*/kit-approche.md"):
            texte = kit.read_text(encoding="utf-8")
            # Le lien staging ne peut apparaître que dans un avertissement explicite d'interdiction.
            for ligne in texte.splitlines():
                if "staging.bipcarte.fr" in ligne:
                    self.assertTrue(
                        "jamais" in ligne.lower() or "interne" in ligne.lower(),
                        f"{kit}: lien staging sans avertissement « usage interne / jamais »",
                    )


if __name__ == "__main__":
    unittest.main()
