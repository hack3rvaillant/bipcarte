# Workflow — une branche par feature (git worktree)

> Décision du board, 14/12/2026, mise à jour le 16/12/2026 (auto-merge des PR
> approuvées + CI verte, convention de labels, dispatch des relectures par Nadia).
> Outil de parallélisme : **git worktree standard** (aucun outil externe requis).

## Rôles

| Agent | Rôle | Responsabilités |
|---|---|---|
| **Théo** (CTO) | Qualité, dépôt | Découpe les jalons en tickets, gardien des hooks/CI/SimpleCov/strong_migrations/RuboCop custom, arbitre les désaccords de revue, **merge final** après verdict approuvé + CI verte (ou auto-merge du workflow lorsque la convention est posée), routine quotidienne PR Dependabot. Peut relire une PR ponctuellement. **N'implémente pas les features.** |
| **Nora** (engineer, reportsTo Théo) | Implémentation | Code les tickets assignés en TDD sur une branche worktree dédiée, ouvre la PR, commente ses preuves, passe le ticket `in_review` en l'assignant à **Nadia**. Corrige les changements demandés sur la même branche. **Ne merge jamais dans `main`.** |
| **Nadia** (pm, manager des relecteurs) | Dispatch des relectures | Reçoit les tickets `in_review`, dispatche au relecteur disponible (idle) selon le tour et la charge parmi **Inès, Hugo, Sarah, Yanis**. C'est le relecteur désigné qui renvoie le ticket `in_progress` si des changements sont demandés. |
| **Inès, Hugo, Sarah, Yanis** (relecteurs) | Relecture critique | Relisent chaque PR de façon adversariale (exactitude vs spec, périmètre MVP, sécurité, backpressure, qualité/réalité des tests, lisibilité) dans un worktree jetable ; verdict via labels + commentaire structuré sur le ticket. Ne codent jamais, ne mergent pas. |
| **Camille** (CEO) | Produit / pilotage | Périmètre, priorités, arbitrages, contenu produit/landing. |
| **Léon** (commercial) | Prospection | Liste et qualifie les restaurants cibles, mini-CRM, approche commerciale. |
| **Hélène** (juriste) | Conformité | Brouillons CGU/CGV, mentions légales, confidentialité, cookies, DPA, contrat pilote ; pages juridiques du site (à valider par un avocat/board). |
| **Mila** (designer senior) | Design | Identité, design system TailwindCSS v4, composants/partials, maquettes, audit UI/UX des pages. |
| **Board (humain)** | Décisions | Approuve les décisions structurantes (nom/domaine, embauches, budgets), valide le staging, accord écrit requis pour les cas spéciaux (`board-approval-needed`). |

## Convention des labels de PR

| Label | Signification | Action attendue |
|---|---|---|
| `approved` | Revue approuvée par le relecteur désigné | **Merger** dès que la CI est verte (auto-merge, voir ci-dessous) |
| `changes-requested` | Verdict de relecture : changements demandés | **Corriger** sur la même branche, puis redemander la revue |
| `board-approval-needed` | Cas spécial : revue/accord écrit du board obligatoire | **Ne pas merger** tant que le board n'a pas donné son accord écrit dans le ticket |
| `needs-rebase` | PR en conflit ou non rebasée sur `main` | **Rebaser** sur `main`, résoudre les conflits, puis redemander la revue |
| `theo` | PR en conflit ou à rebaser, assignée à **Théo (CTO)** | Théo (ou l'auteur) rebase/résout les conflits ; le label est retiré automatiquement dès que la PR n'est plus en conflit/`BEHIND` |

Ces labels sont posés sur la PR GitHub par le relecteur (ou par les workflows
d'auto-merge et `assign-conflict-theo` pour `needs-rebase` / `theo`). Un seul verdict à la fois : avant de poser
`approved`, retirer `changes-requested`, et inversement.

**Le label `needs-rebase` est retiré automatiquement au push d'un nouveau
commit** (`synchronize` du workflow d'auto-merge), et par le relecteur avant de
poser `approved` s'il constate que la PR a été rebasée : une PR rebasée puis
ré-approuvée n'est donc jamais bloquée indéfiniment.

**Tout nouveau commit sur une PR approuvée retire automatiquement `approved`**
(événement `synchronize` du workflow d'auto-merge) : le nouveau diff doit être
relu avant tout merge. Une PR ne peut donc pas être mergée avec un commit
arrivé après le verdict.

## Pull requests (dépôt GitHub `hack3rvaillant/bipcarte`, privé)

À terme, agents IA **et** humains codent sur ce dépôt : `main` n'accepte aucun commit direct.

1. Chaque branche `feat/COM-<n>-<slug>` est poussée (`git push -u origin feat/...`) et donne lieu à une **pull request** vers `main` (`gh pr create --fill`).
2. La **CI GitHub Actions** tourne sur la PR — les 6 checks de `main` doivent être verts : `scan_ruby`, `docs`, `scan_js`, `lint`, `test`, `system-test`.
3. **Revue obligatoire** par un relecteur désigné par **Nadia** (Inès, Hugo, Sarah ou Yanis ; au moins un autre agent/humain si l'auteur est le relecteur assigné) : exactitude, périmètre MVP, sécurité, backpressure, tests. Le relecteur pose le verdict en label (`approved` ou `changes-requested`, plus `board-approval-needed` si le cas l'exige) et commente le ticket.
4. **Merge** : automatiquement par le workflow `.github/workflows/auto-merge-approved.yml` lorsque toutes les conditions sont réunies, ou par **Théo** si besoin : `gh pr merge <n> --merge --delete-branch` (merge commit `--no-ff`, **jamais de squash** : garder l'historique). Puis suppression du worktree (`git worktree remove <path>`) et clôture du ticket. Jamais de push direct sur `main`.
5. Les hooks `overcommit` restent la première barrière locale dans chaque worktree ; la CI est la seconde.

### Auto-merge des PR approuvées + CI verte

Workflow : `.github/workflows/auto-merge-approved.yml`. Il se déclenche sur
`pull_request` (`labeled`, `unlabeled`, `synchronize`, `reopened`,
`ready_for_review`), `workflow_run` CI terminé, et par prudence
`check_suite`/`check_run` terminés — ces deux derniers sont probablement
inertes pour les checks émis par GitHub Actions avec `GITHUB_TOKEN` (qui ne
déclenchent pas de nouveau workflow) : seuls `pull_request` et `workflow_run`
font réellement tourner l'auto-merge. Il merge (`gh pr merge <n> --merge
--delete-branch --match-head-commit <SHA>`) **uniquement si toutes** les
conditions cumulatives suivantes sont réunies :

- la PR cible `main` (`baseRefName == main`) ;
- label `approved` présent ;
- aucun label `changes-requested`, `board-approval-needed`, ni `needs-rebase` ;
- PR non brouillon ;
- PR mergeable (`mergeable=MERGEABLE`, `mergeStateStatus=CLEAN`, ou
  `UNSTABLE` **uniquement** si le seul check non-success sur le SHA est le
  check `auto-merge` de ce workflow et qu'aucun statut de commit n'est
  non-success) ;
- les **6 checks CI** (`scan_ruby`, `docs`, `scan_js`, `lint`, `test`,
  `system-test`) sont **présents et explicitement SUCCESS** — un check manquant
  ou non vert bloque le merge (on ne se contente pas de « aucun échec »).

`--match-head-commit` empêche de merger un commit arrivé entre l'évaluation et
le merge : en cas de tête modifiée, le workflow abandonne sans poser de label
(la PR sera réévaluée sur le nouveau HEAD).

Après merge, le workflow commente la PR (SHA de tête, commit de merge, liste
des checks SUCCESS, date UTC). Sur `synchronize`, il retire automatiquement
`approved` **et** `needs-rebase`. Sur conflit ou échec de merge, il pose
`needs-rebase` et commente uniquement si le label `needs-rebase` était absent
(pour ne pas doubler le commentaire du workflow `assign-conflict-theo`).
Permissions minimales du jeton Actions :
`contents: write`, `pull-requests: write`, `issues: write` (labels/commentaires)
et `checks: read`. Le jeton Actions ne peut pas approuver une PR : ce n'est pas
son rôle.

### Assignation de Théo sur conflit / rebase nécessaire

Workflow : `.github/workflows/assign-conflict-theo.yml`. Il se déclenche sur
`pull_request` (`opened`, `reopened`, `synchronize`, `ready_for_review`), un
push sur `main`, la fin du workflow `CI` (`workflow_run`) et toutes les 30 min
(`schedule`, filet de sécurité). Il parcourt les PR ouvertes vers `main`
(hors brouillons et hors forks) et, dès qu'une PR est en **conflit**
(`mergeable=CONFLICTING` ou `mergeStateStatus=DIRTY`) ou **en retard sur
`main`** (`BEHIND`), il :

- pose `needs-rebase` et le label `theo` (marqueur non ambigu : Théo n'a pas de
  compte GitHub propre) ;
- assigne `hack3rvaillant` (seul compte GitHub disponible) ;
- commente **une seule fois par PR et par HEAD SHA** (marqueur caché
  `<!-- assign-conflict-theo:<sha> -->`) avec la procédure : `git fetch origin`,
  worktree dédié, `git rebase origin/main` (ou résolution des conflits),
  `git push --force-with-lease`, puis **re-revue obligatoire** (tout nouveau
  commit retire `approved`).

Quand la PR n'est plus en conflit ni `BEHIND`, le workflow retire le label
`theo` (le retrait de `needs-rebase` reste géré par `synchronize` de
l'auto-merge). Il **ne pousse jamais** sur la branche, ne rebase pas, ne merge
pas, n'approuve pas ; permissions minimales `contents: read`,
`pull-requests: write`, `issues: write`, `checks: read`. Si la PR porte déjà
`needs-rebase`, l'auto-merge ne re-commente plus (pas de doublon).

### Cas spéciaux — liste fermée `board-approval-needed` (validée par le board)

Ces cas **ne sont jamais auto-mergés** : la PR porte `board-approval-needed` et
le merge exige un **accord écrit du board** (commentaire dans le ticket ou la PR,
après revue du relecteur). Liste fermée :

- **changement visuel / interaction** : screenshots avant/après dans la description de la PR + validation staging ;
- **argent / prix / contrat / légal / outbound** (ex. verrou d'envoi COM-145) ;
- **dépense, embauche, accès** ;
- **modification des garde-fous** : hooks, CI, seuils de couverture, cops, règles de sécurité ;
- **changement de schéma destructif ou migration de données**.

**Tout le reste** (docs, code, tests, prospection, refactor) = **auto-merge**
après verdict `approved` + CI verte, dès lors que le relecteur a posé
`approved` sans label bloquant.

### Filet de sécurité (routine)

Une routine de filet de sécurité (Nadia / Théo) vérifie les PR en attente :
toute PR avec `approved` + CI verte non mergée depuis **plus de 6 h** (seuil
**6 h**, pas 24 h) est relancée (re-déclenchement du workflow d'auto-merge,
rebasage ou alerte) afin qu'aucune PR approuvée ne reste bloquée.

### Si la PR n'est pas approuvée

- Le relecteur commente sur GitHub (`gh pr review <n> --request-changes --body "…"`) : constats **numérotés** (fichier:ligne), sévérité (bloquant / important / nit) et action attendue, plus les commandes exécutées ; il pose le label `changes-requested`.
- Sur le ticket Paperclip (COM-n) : le ticket repasse `in_progress`, est réassigné à **Nora** avec le même commentaire structuré. La réassignation réveille Nora.
- Nora corrige sur **la même branche/worktree**, pousse des commits (la PR et la CI se mettent à jour ; le label `approved` est retiré automatiquement s'il avait été posé), répond point par point dans le fil du ticket, puis passe le ticket `in_review` en l'assignant à **Nadia** (dispatch au relecteur disponible).
- Le relecteur relit le nouveau diff (et vérifie que chaque point demandé est levé par un commit ou un test). Nouveau verdict. Boucle jusqu'à approbation.
- Désaccord auteur/relecteur ou blocage : **escalade à Théo** avec les deux options ; si toujours bloqué, au board. Une PR refusée reste ouverte ; rien n'est mergé tant que CI verte + verdict `approved` + absence de label bloquant (et accord board pour un cas spécial) ne sont pas réunis.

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
  Merge `--no-ff` (historique lisible) : `git merge --no-ff feat/COM-7-tests-qualite` (ou `gh pr merge --merge --delete-branch`).
  Pour une feature visible ou un cas spécial : validation board + label `board-approval-needed` avant merge.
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
