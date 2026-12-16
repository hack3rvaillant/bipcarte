# Qualité — backpressure obligatoire sur chaque commit

> Décision du board, 14/12/2026. Tout agent qui code sur Bipcarte respecte cette règle
> **sans exception** : aucun commit sans tests verts **et** linters verts.

## 1. Règle d'or

- **Impossible de commiter si `bin/rubocop`, `bin/brakeman` ou `bin/rails test` échouent.**
  C'est appliqué côté machine par la gem **overcommit** (`.overcommit.yml`), installée comme hook git `pre-commit`
  et `commit-msg` : `bundle exec overcommit --install` (déjà fait dans ce dépôt).
- **Interdit** de contourner : pas de `git commit --no-verify`, pas de modification de `.git/hooks/`,
  de `core.hooksPath` ni de `.overcommit.yml` sans accord écrit du board.
- En CI (GitHub Actions, `.github/workflows/ci.yml`), les mêmes vérifications tournent sur chaque push/PR :
  `lint` (RuboCop), `scan_ruby` (Brakeman + bundler-audit), `scan_js` (importmap audit), `test`, `system-test`.
  **La CI doit être verte pour fusionner.**

## 2. Ce que les hooks vérifient à chaque commit

Défini dans `.overcommit.yml` (toute modification exige `bundle exec overcommit --sign` + accord board) :

| Hook | Commande | Bloquant |
|---|---|---|
| RuboCop | `bundle exec rubocop -f simple --force-exclusion` (dont cop `Bipcarte/NoViewPartials` sur les fichiers Ruby ; ne vérifie pas les `.erb`) | oui (warnings inclus) |
| LintViews | `bin/lint-views` (règle `Bipcarte/NoViewPartials` : vues ERB + helpers/contrôleurs, partials interdits → ViewComponents ; seule commande faisant foi pour les `.erb`) | oui |
| Brakeman | `bundle exec brakeman --no-pager -q` | oui |
| bundler-audit | gems vulnérables | oui |
| RailsTest | `bundle exec rails test` (suite complète) | oui |
| TrailingWhitespace / MergeConflicts / CaseConflicts | hygiène | oui |
| CommitMsg | message non vide, ≥ 4 caractères, pas de point final | oui |

## 3. TDD et non-régression

0. **Migrations sûres (strong_migrations)** : gem installée + `config/initializers/strong_migrations.rb`.
   Toute migration est vérifiée à l'exécution (index non concurrents, changement de type, ajout de colonne avec défaut,
   etc. sont bloqués ou exigent `safety_assured`/`safety_assured { }` avec justification). Ne jamais désactiver le gem.
   **Cops RuboCop maison** (opinions du projet, dans `lib/rubocop/cop/bipcarte/`, chargés par `.rubocop.yml`) :
   `Bipcarte/NoUnsafeHtml` (interdit `html_safe`/`raw` → XSS), `Bipcarte/NoSqlStringInterpolation`
   (interdit l'interpolation dans `where`/`order`/… → injection SQL) et
   `Bipcarte/NoViewPartials` (interdit tout rendu de partial dans les vues → ViewComponent
   obligatoire). Deux volets, même règle et même message : le cop RuboCop signale les
   rendus de partial dans les fichiers **Ruby** (`app/helpers`, `app/controllers`,
   `app/components/**/*.rb`) ; **RuboCop ne parse pas les `.erb` (`bin/rubocop` ne vérifie
   pas les vues)**, l'analyse des vues ERB est faite par `bin/lint-views`, appelé par le
   hook overcommit, `bin/ci` et la CI (seule cette commande fait foi pour les `.erb`) ;
   exclusions legacy dans `.rubocop.yml`, liste strictement décroissante (un test échoue
   si une entrée pointe sur un fichier disparu) ; voir
   `docs/architecture/vues-viewcomponents.md`). N'hésitez pas à en ajouter
   pour toute convention importante du projet (nommage, périmètre, sécurité) plutôt que de compter sur la revue humaine.
   **State machines (AASM obligatoire)** : tout modèle qui gère un cycle de vie de statut (colonne
   `status`/`state` ou suffixée `*_status`/`*_state`, enum Rails sur `status`/`state`, validation d'inclusion, constante
   `*_TRANSITIONS`, méthode `transition_to!`, mises à jour de `status` vers plusieurs valeurs) doit
   utiliser la gem **AASM** (`include AASM` + bloc `aasm`), jamais une machine maison. Imposé de
   façon déterministe par le cop `Bipcarte/StateMachineAasm`
   (`lib/rubocop/cop/bipcarte/state_machine_aasm.rb`, `Enabled: true`, `Severity: error`,
   `Include: app/models/**/*.rb`, vérifié par `bin/rubocop` en hook overcommit et en CI) **et** par
   le test de garde `test/lib/bipcarte/state_machine_aasm_guard_test.rb`, qui lit `db/schema.rb` et
   exige `include AASM` dans chaque modèle `app/models/*.rb` dont la table a une colonne `status`,
   `state` ou suffixée `*_status`/`*_state`. Toute exception (colonne technique sans cycle de vie)
   doit être une entrée justifiée de la liste blanche `EXEMPTIONS` du test, validée par Théo (CTO) ;
   un test échoue si une entrée pointe vers un modèle disparu. Exemption validée à ce jour :
   `OrderEvent` (journal d'audit des transitions de `Order`, `from_status`/`to_status` figés à la
   création, aucune transition), exemptée aussi du cop par `# rubocop:disable Bipcarte/StateMachineAasm`
   en tête de `app/models/order_event.rb`.

1. **Test rouge d'abord** : pour toute feature ou correction, écrire le test qui échoue avant le code.
2. **Chaque feature CŒUR (F01–F32)** doit être couverte par :
   - des **tests de modèle / service** (règles métier : numérotation, calcul du panier côté serveur, idempotence, allergens, prices) ;
   - des **tests de contrôleur / requête** (statuts, autorisations, redirections, JSON/Turbo Streams) ;
   - des **tests système** (Capybara) pour les parcours client mobile (`/r/:slug/t/:token`, panier, confirmation, suivi) et cuisine/admin.
3. **Chaque bug corrigé** ajoute d'abord un **test de non-régression** reproduisant le bug.
4. **Couverture (SimpleCov)** : activé dans `test/test_helper.rb` (profil `rails`, lignes + branches,
   fichiers `app/**/*.rb`), rapport HTML dans `coverage/` (ignoré par git) et récapitulatif affiché à chaque `bin/rails test`.
   **Cliquet bloquant** : le run échoue si la couverture passe sous **90 % lignes / 60 % branches**
   (variables `COVERAGE_MIN_LINE` / `COVERAGE_MIN_BRANCH`) ou **baisse par rapport au run précédent**
   (`refuse_coverage_drop`). Le seuil se relève au fil des features, il ne se baisse jamais.
   - La suite tourne en **un seul processus** (`parallelize(workers: 1)`) : les workers parallèles
     de Rails (`fork` + `exit!`) ne déclenchent pas les hooks `at_exit` de SimpleCov, ce qui
     ramenait la couverture mesurée à 0 % et cassait le cliquet. Réévaluer au-delà de ~2 min de suite.
   - En CI, le job `test` publie le résumé de couverture dans le **Step Summary** GitHub
     (`script/coverage_summary.rb`) et téléverse le rapport HTML en artefact `simplecov-coverage`.
     Le job `system-test` tourne avec `NO_COVERAGE=1` (couverture partielle des parcours seuls).
   - Commandes : `bin/rails test` (modèles + contrôleurs + intégration, avec cliquet),
     `NO_COVERAGE=1 bin/rails test:system` (Capybara/RackTest), ou `bin/rails test:all`
     (tout, couverture fusionnée) avant de committer/pousser.
5. **Backpressure applicatif (tests dédiés)** — à écrire dès que la feature existe :
   - rate-limit commande : 1 commande / 5 s / table (F06/F07) → `test/requests/order_rate_limit_test.rb`
     et test modèle/service associé quand T-08 livre l'endpoint ;
   - rate-limit — autres seuils (source unique : `RateLimit::Policies`, doc
     `docs/architecture/rate-limiting.md`) : staff 30 commandes / min / restaurant global
     (décision board 15/12/2026) → `test/requests/rate_limit_contract_test.rb` et
     `test/services/place_order_rate_limit_retry_after_test.rb` ; démo 5 POST / 10 min / IP
     → `test/requests/rate_limit_contract_test.rb` ; import de carte 5 imports / 60 min /
     restaurant + au plus 2 jobs `pending`/`processing`
     → `test/requests/menu_import_rate_limit_test.rb` et
     `test/services/menu_import_rate_limit_concurrency_test.rb` ; login admin 10 POST / 3 min / IP
     (succès inclus) + 5 échecs / 15 min / compte, fail-closed 503
     → `test/requests/admin_login_rate_limit_test.rb` et `test/requests/rate_limit_contract_test.rb` ;
     anti-flood panier invalide 20 POST / 60 s / table (cache, fail-open journalisé)
     → `test/requests/customer_order_anti_flood_test.rb` ; `menu_availability` 30 GET / min / jeton,
     page carte 60 GET / min / IP, surfaces authentifiées 300 requêtes / min / utilisateur
     → cibles spec §3 non encore livrées (T4, COM-125 bloquée), tests dédiés à son merge.
     Tout refus 429/503 porte `Retry-After` et un log `rate_limit.*` sans PII ; les pannes de
     store sont couvertes par `test/requests/rate_limit_contract_test.rb` et
     `test/services/rate_limit/cache_limiter_test.rb` ;
   - idempotence double-tap : clé d'envoi, une seule commande créée → même fichier de requête
     (deux POST avec la même `Idempotency-Key` ⇒ une seule commande, même réponse) ;
   - saturation des files Solid Queue / tickets : les jobs n'explosent pas, retries propres →
     `test/jobs/` quand les jobs de notification/numérotation existent ;
   - timeouts / erreurs des API externes (vision F31) : dégradation vers la saisie manuelle →
     `test/services/menu_import_vision_test.rb` (stub timeout ⇒ brouillon vide + formulaire manuel) ;
   - test de charge simple (k6 / ab) avant chaque passage en prod (cible : 20 commandes/minute/restaurant
     sans erreur, suivi < 500 ms) :
     `script/load_test_k6.js` (parcours complet + scénario commandes idempotent quand F06 est en ligne)
     et repli `script/load_test_ab.sh` (pages lues, 0 échec, moyenne < 500 ms).
     Exemple : `BASE_URL=https://staging.bipcarte.fr SLUG=bipcarte TABLE_TOKEN=… \
     BASIC_AUTH_USER=staging BASIC_AUTH_PASSWORD=… script/load_test_ab.sh`.
6. **Ces tests de backpressure ne sont pas encore écrits** tant que F06/F07/F31 et les jobs ne sont
   pas livrés : le squelette M0 n'expose ni création de commande, ni API vision, ni job. Ils sont
   bloquants pour les tickets T-08, T-11 et T-13 respectivement.

## 4. Definition of Done d'une tâche

- [ ] Tests écrits (rouge → vert), suite complète verte ;
- [ ] `bin/rubocop` vert (0 offense), `bin/lint-views` vert (aucun partial), `bin/brakeman` vert, `bin/bundler-audit` vert ;
- [ ] SimpleCov : seuils lignes/branches respectés, aucune baisse de couverture ;
- [ ] CI verte ;
- [ ] Démo vérifiée sur `https://staging.bipcarte.fr` (compte rendu avec URL / captures) ;
- [ ] Commit signé de son coauthor Paperclip, message clair.
