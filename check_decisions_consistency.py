#!/usr/bin/env python3
"""Cross-check decisions.json against MVP_SPEC.md scope table and the checklist widget."""
import json, pathlib, re, subprocess, sys, tempfile

base = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent
dec = json.loads((base / "decisions.json").read_text())
spec = (base / "MVP_SPEC.md").read_text()
html = (base / "features_mvp_checklist.html").read_text()

# IDs in the spec scope table (rows starting with | Fxx | before section 3)
scope_block = spec.split("## 2. Périmètre MVP")[1].split("## 3.")[0]
spec_core = re.findall(r"^\| (F\d+) \|", scope_block, re.M)

print("core in decisions:", len(dec["core_mvp"]), sorted(dec["core_mvp"]) == sorted(spec_core), "spec rows:", len(spec_core))

# widget embedded decisions
m = re.search(r"const DECIDED = \{(.*?)\};", html, re.S)
pairs = re.findall(r'(F\d+):"(core|later|out|)"', m.group(1))
widget = {k: v for k, v in pairs}
inv = {"core": [], "later": [], "out": [], "": []}
for k, v in widget.items():
    inv[v].append(k)
print("widget counts:", {k: len(v) for k, v in inv.items()})
print("widget core == decisions:", sorted(inv["core"]) == sorted(dec["core_mvp"]))
print("widget later == decisions:", sorted(inv["later"]) == sorted(dec["later"]))
print("widget out == decisions:", sorted(inv["out"]) == sorted(dec["rejected"]))
print("widget undecided == to_decide:", sorted(inv[""]) == sorted(dec["to_decide"]))

script = re.findall(r"<script>(.*?)</script>", html, re.S)[0]
tmp = pathlib.Path(tempfile.gettempdir()) / "widget_script_check.js"
tmp.write_text(script)
r = subprocess.run(["node", "--check", str(tmp)], capture_output=True, text=True)
print("node --check:", r.returncode, r.stderr.strip())
