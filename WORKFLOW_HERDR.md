# Workflow Herdr — une branche (git worktree) par feature

> Décision du board, 14/12/2026. Outil : [Herdr](https://herdr.dev) 0.9.5, installé via Homebrew
> (`/opt/homebrew/bin/herdr`). Le serveur headless tourne (`herdr server`) et un workspace `w1`
> « Bipcarte » est ouvert sur ce dépôt. Le dashboard humain s'ouvre avec `herdr` (TUI) ou l'app Herdr.

## Rôles

| Agent | Rôle | Responsabilités |
|---|---|---|
| **Théo** (CTO) | Qualité, revue, dépôt | Découpe les jalons en tickets, revue de code critique, gardien des hooks/CI/SimpleCov/strong_migrations/RuboCop custom, orchestre les merges `--no-ff` et le staging. **N'implémente plus les features.** |
| **Nora** (engineer, reportsTo Théo) | Implémentation | Code les tickets assignés en TDD sur une branche worktree dédiée, commente ses preuves, passe le ticket `in_review` à Théo. **Ne merge jamais dans `main`.** |
| **Camille** (CEO) | Produit / pilotage | Périmètre, priorités, arbitrages. |
| **Board (humain)** | Décisions | Approuve les décisions structurantes (nom/domaine, embauches, budgets), valide le staging. |

## Pull requests (dépôt GitHub `hack3rvaillant/bipcarte`, privé)

À terme, agents IA **et** humains codent sur ce dépôt : `main` n'accepte aucun commit direct.

1. Chaque branche `feat/COM-<n>-<slug>` est poussée (`git push -u origin feat/...`) et donne lieu à une **pull request** vers `main`.
2. La **CI GitHub Actions** tourne sur la PR (lint, scan_ruby, scan_js, test, system-test) — elle doit être verte.
3. **Revue obligatoire de Théo** (au moins un humain ou un autre agent si Théo est l'auteur) : exactitude, périmètre MVP, sécurité, backpressure, tests.
4. Merge `--no-ff` (squash possible pour les PR humaines) uniquement après CI verte + revue approuvée ; jamais de push direct sur `main`.
5. Les hooks `overcommit` restent la première barrière locale dans chaque worktree ; la CI est la seconde.

## Règles

- **`main` est la branche d'intégration** : toujours verte (hooks + tests), c'est elle qui part en staging.
- **Aucune feature directement sur `main`.** Une branche par ticket : `feat/COM-<n>-<slug>`
  (ex. `feat/COM-7-tests-qualite`), matérialisée par un **git worktree** créé via Herdr.
- Les hooks `overcommit` (RuboCop, Brakeman, bundler-audit, `bin/rails test`) sont partagés par tous les
  worktrees : chaque commit sur chaque branche passe les mêmes barrières (voir `QUALITE.md`).
- **Merge sur `main`** seulement quand : tests verts, linters verts, CI verte, couverture ≥ seuils et sans baisse.
  Merge `--no-ff` (historique lisible) : `git merge --no-ff feat/COM-7-tests-qualite`.
  Pour une feature visible : validation board sur `https://staging.bipcarte.fr` avant merge.
- Worktree supprimé après merge (`herdr worktree remove`), branche supprimée (`git branch -d`).

## Commandes Herdr (Théo, depuis un run Paperclip)

Le serveur Herdr écoute sur `~/.config/herdr/herdr.sock` ; le CLI `herdr` s'y connecte même hors d'une pane
Herdr (vérifié : `herdr workspace list`, `herdr worktree create`, `herdr api snapshot` fonctionnent).

```bash
herdr workspace list                        # repère le workspace Bipcarte (w1)
herdr worktree list --workspace w1          # worktrees existants (main + une entrée par feature)
herdr worktree create --workspace w1 \
  --branch feat/COM-7-tests-qualite --label COM-7   # → renvoie le path du worktree ; y travailler
herdr worktree open --workspace w1 --branch feat/COM-7-tests-qualite  # rouvrir un worktree existant
herdr worktree remove --workspace w1        # après merge (ou worktree fermé)
```

**Parallélisme** — plusieurs features de front = plusieurs worktrees :

```bash
# 1) une pane par worktree (le cwd de la pane = path du worktree retourné par worktree create/open)
herdr pane split --current --direction right --cwd <worktree_path> --no-focus
# 2) lancer un agent dans la pane (kind: hermes, claude, codex, ...)
herdr agent start feat-com7 --kind hermes --pane <pane_id> -- <args...>
# 3) lui donner son brief, puis attendre son état (idle/done/blocked/unknown)
herdr agent prompt feat-com7 "<brief de la tâche>" --wait --timeout 600000
herdr agent list                            # statut de tous les agents en cours
herdr agent read feat-com7 --lines 80       # lire sa sortie
```

## Dashboard humain

- **Terminal** : `herdr` (lance/attache la session persistante). Le workspace **Bipcarte** liste ses
  worktrees sous le dépôt ; chaque agent apparaît avec son statut (`working`, `idle`, `blocked`, `done`)
  et un tag de branche. Layouts/modèles au choix depuis la galerie (herdr.dev/gallery).
- **App mobile / autre machine** : télécharger Herdr (herdr.dev), se connecter à cette machine en SSH ou Tailscale.
- **JSON / scripts** : `herdr api snapshot`, `herdr workspace list`, `herdr worktree list --workspace w1`,
  `herdr agent list`.

## Correspondance Paperclip ↔ Herdr

| Paperclip | Herdr / Git |
|---|---|
| Ticket COM-7 « Qualité » | branche `feat/COM-7-tests-qualite` + worktree |
| Ticket terminé, validé board | merge `--no-ff` dans `main` → staging redéployé depuis `main` |
| Travail en cours | agent visible dans le dashboard avec état `working` |
| Bloqué (question/approval) | agent `blocked` → commentaire sur le ticket / approval board |
