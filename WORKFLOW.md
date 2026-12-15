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
- **Nettoyage automatique** : `bin/cleanup-worktrees` supprime tous les worktrees de la machine
  dont l'arbre est propre et dont le merge est **prouvé** dans `main`/`origin/main`, puis leur
  branche locale et élague les entrées orphelines (`git worktree prune`, comptées dans le
  récapitulatif). Un merge est prouvé soit par ascendance (merge `--no-ff`/fast-forward : branche
  supprimée avec `git branch -d`, repli `-D` uniquement sur cette preuve), soit par **squash-merge
  prouvé** : branche distante supprimée (`[gone]`) **et** changements de la branche présents dans
  `main`/`origin/main` (fichiers modifiés identiques ou patches équivalents). Le simple état
  `[gone]` ne suffit jamais : une PR fermée sans merge ou une branche distante supprimée par
  erreur est conservée (aucun `git branch -D` sans preuve). Le script est déclenché
  automatiquement par le hook overcommit `PostMerge` à chaque merge/pull, et peut être lancé à la
  main (`bin/cleanup-worktrees --dry-run` pour prévisualiser). Garde-fous : la branche `main` (et
  tout worktree qui l'a checked out) n'est jamais supprimée ; les worktrees non mergés,
  verrouillés, sales, contenant le répertoire courant, les branches fraîches sans commit propre
  par rapport à `main`/`origin/main` (qu'elles aient un upstream ou non) et les HEAD détachés
  récents (< 24 h, `--detached-min-age-hours`) sont conservés.
- **Signature des hooks overcommit** : toute modification de `.overcommit.yml` exige
  `bundle exec overcommit --sign` (voir `QUALITE.md` §1). La signature étant locale à chaque clone,
  après tout pull/merge qui modifie `.overcommit.yml`, relancer `bundle exec overcommit --sign`
  dans le clone concerné, sinon les hooks échouent (`ConfigurationSignatureChanged`).

## Worktrees git (commandes de référence)

```bash
git fetch origin
git worktree add ../bipcarte-COM-<n> -b feat/COM-<n>-<slug> origin/main
# travailler dans ../bipcarte-COM-<n> (le cwd de l'agent = ce path)
git push -u origin feat/COM-<n>-<slug>
# après merge (ou automatiquement via le hook PostMerge) :
bin/cleanup-worktrees --dry-run
bin/cleanup-worktrees
# équivalent manuel pour un seul worktree :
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
