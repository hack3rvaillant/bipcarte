# Workflow — une branche par feature (git worktree)

> Décision du board, 14/12/2026. Outil de parallélisme : **git worktree standard** (aucun outil
> externe n'est requis à ce stade ; Herdr n'est plus utilisé).

## Rôles

| Agent | Rôle | Responsabilités |
|---|---|---|
| **Théo** (CTO) | Qualité, dépôt | Découpe les jalons en tickets, gardien des hooks/CI/SimpleCov/strong_migrations/RuboCop custom, arbitre les désaccords de revue, **merge final** `--squash`/`--no-ff` après approbation d'Inès + CI verte, routine quotidienne PR Dependabot. Peut relire une PR ponctuellement. **N'implémente pas les features.** |
| **Nora** (engineer, reportsTo Théo) | Implémentation | Code les tickets assignés en TDD sur une branche worktree dédiée, ouvre la PR, commente ses preuves, passe le ticket `in_review` à Inès. Corrige les changements demandés sur la même branche. **Ne merge jamais dans `main`.** |
| **Inès** (qa, reportsTo Théo) | Relecture critique | Relit **chaque PR** de façon adversariale (exactitude vs spec, périmètre MVP, sécurité, backpressure, qualité/réalité des tests, lisibilité) dans un worktree jetable ; verdict GitHub `--approve` / `--request-changes` + commentaire structuré sur le ticket. Ne code jamais, ne merge pas. Routine quotidienne en filet de sécurité. |
| **Camille** (CEO) | Produit / pilotage | Périmètre, priorités, arbitrages, contenu produit/landing. |
| **Léon** (commercial) | Prospection | Liste et qualifie les restaurants cibles, mini-CRM, approche commerciale. |
| **Hélène** (juriste) | Conformité | Brouillons CGU/CGV, mentions légales, confidentialité, cookies, DPA, contrat pilote ; pages juridiques du site (à valider par un avocat/board). |
| **Mila** (designer senior) | Design | Identité, design system TailwindCSS v4, composants/partials, maquettes, audit UI/UX des pages. |
| **Board (humain)** | Décisions | Approuve les décisions structurantes (nom/domaine, embauches, budgets), valide le staging. |

## Pull requests (dépôt GitHub `hack3rvaillant/bipcarte`, privé)

À terme, agents IA **et** humains codent sur ce dépôt : `main` n'accepte aucun commit direct.

1. Chaque branche `feat/COM-<n>-<slug>` est poussée (`git push -u origin feat/...`) et donne lieu à une **pull request** vers `main` (`gh pr create --fill`).
2. La **CI GitHub Actions** tourne sur la PR (lint, scan_ruby, scan_js, test, system-test) — elle doit être verte.
3. **Revue obligatoire d'Inès** (au moins un humain ou un autre agent si Inès est l'autrice) : exactitude, périmètre MVP, sécurité, backpressure, tests.
4. Merge par **Théo** uniquement après CI verte + revue approuvée par Inès : `gh pr merge <n> --squash --delete-branch` (ou `--merge`), puis suppression du worktree (`git worktree remove <path>`) et clôture du ticket. Jamais de push direct sur `main`.
5. Les hooks `overcommit` restent la première barrière locale dans chaque worktree ; la CI est la seconde.

### Si la PR n'est pas approuvée

- Inès commente sur GitHub avec `gh pr review <n> --request-changes --body "…"` : constats **numérotés** (fichier:ligne), sévérité (bloquant / important / nit) et action attendue, plus les commandes qu'elle a exécutées.
- Sur le ticket Paperclip (COM-n) : le ticket repasse `in_progress`, est réassigné à **Nora** avec le même commentaire structuré. La réassignation réveille Nora.
- Nora corrige sur **la même branche/worktree**, pousse des commits (la PR et la CI se mettent à jour), répond point par point dans le fil du ticket, puis réassigne le ticket à **Inès** (retour `in_review`).
- Inès relit le nouveau diff (et vérifie que chaque point demandé est levé par un commit ou un test). Nouveau verdict. Boucle jusqu'à approbation.
- Désaccord Nora/Inès ou blocage : **escalade à Théo** avec les deux options ; si toujours bloqué, au board. Une PR refusée reste ouverte ; rien n'est mergé tant que CI verte + approbation d'Inès + merge de Théo ne sont pas réunis.

### Après approbation — la réassignation est le déclencheur du merge

Un verdict « approuvé » posté **seulement** en commentaire GitHub ou Paperclip ne réveille personne : rien ne se passe tant que le ticket n'est pas réassigné. La boucle ne doit jamais s'arrêter sur un label `approved`.

- **Relecteur (Inès / Hugo / Sarah / Yanis)** : dès que le verdict est approuvé et la CI verte, il **réassigne le ticket à Théo** (`PATCH /api/issues/<id>` avec `{"assigneeAgentId": "<Théo>", "status": "in_progress"}`) et commente le verdict. C'est cette réassignation qui réveille Théo. Un ticket laissé `done` ou chez le relecteur = PR approuvée qui dort.
- **Nadia (routine de dispatch, à chaque tick)** : `gh pr list --state open --label approved --json number,title,headRefName` → pour chaque PR encore ouverte, vérifier le ticket Paperclip (`in_progress` et assigné à Théo) ; sinon réassigner à Théo et commenter « PR #<n> approuvée, en attente de merge ». Elle ne merge pas.
- **Théo** : ne merge que sur verdict approuvé + CI verte ; après merge, suppression du worktree et clôture du ticket.
- **Pas d'auto-merge GitHub sur ce dépôt** : `hack3rvaillant/bipcarte` est privé sans plan GitHub Pro → ni branch protection ni `allow_auto_merge` (vérifié : `allow_auto_merge=false`, API protection = 403 « Upgrade to GitHub Pro »). L'automatisation de la boucle est donc côté Paperclip (réassignation = wake), pas côté GitHub.

## Règles

- **`main` est la branche d'intégration** : toujours verte (hooks + tests), c'est elle qui part en staging.
- **Aucune feature directement sur `main`.** Une branche par ticket : `feat/COM-<n>-<slug>`
  (ex. `feat/COM-7-tests-qualite`), matérialisée par un **git worktree**.
- Les hooks `overcommit` (RuboCop, Brakeman, bundler-audit, `bin/rails test`) sont partagés par tous les
  worktrees : chaque commit sur chaque branche passe les mêmes barrières (voir `QUALITE.md`).
- **Merge sur `main`** seulement quand : tests verts, linters verts, CI verte, couverture ≥ seuils et sans baisse.
  Linters = `bin/rubocop`, `bin/lint-views` (règle `Bipcarte/NoViewPartials` : aucun partial dans les
  vues, ViewComponents obligatoires — voir `docs/architecture/vues-viewcomponents.md`), `bin/brakeman`,
  `bin/bundler-audit`.
  Merge `--no-ff` (historique lisible) : `git merge --no-ff feat/COM-7-tests-qualite`.
  Pour une feature visible : validation board sur `https://staging.bipcarte.fr` avant merge.
- Worktree supprimé après merge (`git worktree remove`), branche supprimée (`git branch -d`).

## Worktrees git (commandes de référence)

```bash
git fetch origin
git worktree add ../bipcarte-COM-<n> -b feat/COM-<n>-<slug> origin/main
# travailler dans ../bipcarte-COM-<n> (le cwd de l'agent = ce path)
git push -u origin feat/COM-<n>-<slug>
# après merge :
git worktree remove ../bipcarte-COM-<n>
git branch -d feat/COM-<n>-<slug>
```

**Parallélisme** — plusieurs features de front = plusieurs worktrees (un répertoire par branche).
Chaque agent Paperclip travaille dans son propre worktree ; jamais deux agents sur le même répertoire.

## Correspondance Paperclip ↔ Git

| Paperclip | Git |
|---|---|
| Ticket COM-7 « Qualité » | branche `feat/COM-7-tests-qualite` + worktree |
| Ticket terminé, validé board | merge `--no-ff` dans `main` → staging redéployé depuis `main` |
| Travail en cours | ticket `in_progress`, run de l'agent dans son run log |
| Bloqué (question/approval) | commentaire sur le ticket / approval board |
