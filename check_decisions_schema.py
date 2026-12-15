#!/usr/bin/env python3
"""Validate decisions.json syntax and the shape of its board_decisions history."""
import json
import pathlib
import re
import sys

def reject_duplicate_keys(pairs):
    """object_pairs_hook: json.loads garde silencieusement la dernière clé gagnante."""
    seen = set()
    duplicates = []
    for key, _value in pairs:
        if key in seen and key not in duplicates:
            duplicates.append(key)
        seen.add(key)
    if duplicates:
        raise ValueError(f"clés JSON dupliquées: {duplicates}")
    return dict(pairs)


path = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent / "decisions.json"
try:
    dec = json.loads(path.read_text(), object_pairs_hook=reject_duplicate_keys)
except json.JSONDecodeError as error:
    sys.exit(f"decisions.json: JSON invalide: {error}")
except ValueError as error:
    sys.exit(f"decisions.json: {error}")

required = ["decided_on", "product", "product_name", "domain", "slug", "stack", "css",
            "rails_app", "core_mvp", "later", "rejected", "to_decide", "board_decisions"]
missing = [key for key in required if key not in dec]
if missing:
    sys.exit(f"decisions.json: champs manquants: {missing}")

decisions = dec["board_decisions"]
if not isinstance(decisions, list) or not decisions:
    sys.exit("decisions.json: board_decisions doit être une liste non vide")

errors = []
for index, entry in enumerate(decisions):
    if not isinstance(entry, dict):
        errors.append(f"board_decisions[{index}] n'est pas un objet")
        continue
    for field in ("date", "subject", "decision"):
        value = entry.get(field)
        if not isinstance(value, str) or not value.strip():
            errors.append(f"board_decisions[{index}].{field} manquant ou vide")
    date = entry.get("date", "")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", date):
        errors.append(f"board_decisions[{index}].date n'est pas au format YYYY-MM-DD: {date!r}")

if errors:
    sys.exit("decisions.json: " + "; ".join(errors))

print(f"decisions.json OK ({len(decisions)} décision(s) board)")
