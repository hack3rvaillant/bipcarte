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
| RuboCop | `bundle exec rubocop -f simple --force-exclusion` | oui (warnings inclus) |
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
   `Bipcarte/NoUnsafeHtml` (interdit `html_safe`/`raw` → XSS) et `Bipcarte/NoSqlStringInterpolation`
   (interdit l'interpolation dans `where`/`order`/… → injection SQL). N'hésitez pas à en ajouter
   pour toute convention importante du projet (nommage, périmètre, sécurité) plutôt que de compter sur la revue humaine.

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
5. **Backpressure applicatif (tests dédiés)** — à écrire dès que la feature existe :
   - rate-limit commande : 1 commande / 5 s / table (F06/F07) ;
   - idempotence double-tap : clé d'envoi, une seule commande créée ;
   - saturation des files Solid Queue / tickets : les jobs n'explosent pas, retries propres ;
   - timeouts / erreurs des API externes (vision F31) : dégradation vers la saisie manuelle ;
   - test de charge simple (k6 / ab) avant chaque passage en prod (cible : 20 commandes/minute/restaurant sans erreur, suivi < 500 ms).

## 4. Definition of Done d'une tâche

- [ ] Tests écrits (rouge → vert), suite complète verte ;
- [ ] `bin/rubocop` vert (0 offense), `bin/brakeman` vert, `bin/bundler-audit` vert ;
- [ ] SimpleCov : seuils lignes/branches respectés, aucune baisse de couverture ;
- [ ] CI verte ;
- [ ] Démo vérifiée sur `https://staging.bipcarte.fr` (compte rendu avec URL / captures) ;
- [ ] Commit signé de son coauthor Paperclip, message clair.
