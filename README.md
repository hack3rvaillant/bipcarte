# README

Bipcarte — commande à table par QR code pour fast-foods indépendants.
Application Ruby on Rails 8 (Hotwire/Turbo/Stimulus, ERB, Propshaft, Importmap, PostgreSQL).

## Démarrage

```bash
export PATH="$HOME/.rbenv/shims:$PATH"
bin/setup
bin/rails db:prepare db:seed
bin/dev
```

`bin/setup` installe les gems et compile Tailwind CSS (`bin/rails tailwindcss:build`, CLI standalone
de `tailwindcss-rails`, aucun Node requis). `bin/dev` lance le serveur Rails et le watcher Tailwind
(`bin/rails tailwindcss:watch`, cf. `Procfile.dev`) ; sans lui, un clone neuf répond 500 sur
`tailwind.css` manquant. Le CSS compilé n'est pas versionné : ne jamais lancer `bin/rails server`
seul après un clone frais sans avoir construit au préalable.

Design system : composants dans `app/views/shared/ui/`, documentation dans `design/style-guide.md`,
aperçu vivant sur `/styleguide` (libre en dev/test/staging, 404 anonyme en production, accessible
au gérant connecté).

## Espace gérant

`/admin` et `/kitchen` sont protégés par une session gérant (redirection 302 vers `/admin/login`).
Un seul compte admin par resto, créé par le seed (idempotent) :

- email : `admin@bipcarte.fr`
- mot de passe : variable d'environnement `ADMIN_PASSWORD`
- en développement/test, défaut : `bipcarte-dev-password` (à ne jamais utiliser en production)

Le rate-limit du login est de 10 POST par IP et par tranche de 3 minutes : **tous les POST
sont comptés, succès inclus** (11e POST → HTTP 429 avec `Retry-After`), complété par un
compteur par compte (5 échecs / 15 min par email normalisé, clé hachée, 429 générique
anti-énumération). Si le store de comptage est indisponible, la requête est refusée en 503
(fail-closed, jamais de passage silencieux). Les autres seuils (commande client 1/5 s/table,
anti-flood panier 20 POST/60 s/table, commande staff 30/min/restaurant global, import de
carte 5/h + 2 jobs en attente, démo 5 POST/10 min/IP) et le contrat commun 429/503 sont
documentés dans `docs/architecture/rate-limiting.md`.

## Essais self-service (14 jours) et suppression des données

Les restaurants créés par `/inscription` sont des **essais de 14 jours** (`restaurants.trial_ends_at`) :

- à l'expiration (`trial_ends_at` dépassé), l'accès à `/admin/*`, `/kitchen*` et `/staff` est
  remplacé par la page « Essai terminé » (403, sans création de session, connexion refusée), et la
  carte/commande client `/r/*` répond **410 Gone** ; aucune écriture en base ;
- `PurgeExpiredTrialRestaurantsJob` (Solid Queue, quotidien à 03:45 en production via
  `config/recurring.yml`) supprime les restaurants en essai expiré et **toutes leurs données**
  (comptes, sessions, carte, tables, commandes, imports, pièces jointes), par lots et en
  transaction par restaurant, sans jamais toucher un restaurant `trial_ends_at: nil` (seed
  `bipcarte`, pilotes). Exécution manuelle : `bin/rails ops:purge_expired_trial_restaurants` ;
- le gérant peut supprimer lui-même son compte et son restaurant depuis `/admin/account`
  (`DELETE /admin/account`, confirmation par mot de passe actuel, déconnexion et redirection vers
  l'accueil).

Détail et durées de conservation : `docs/ops/retention_rgpd.md`.

## Base de données locale

Staging et prod tournent sur PostgreSQL 16 ; `StrongMigrations.target_version = 16` est posé dans
`config/initializers/strong_migrations.rb` pour que les contrôles soient évalués pour cette version
même si le Postgres local de dev est plus ancien.

## Seed & démo (dev et staging uniquement, jamais la prod)

`bin/rails db:seed` est idempotent : il (re)met le restaurant fictif « Kebab du Coin »
(slug `bipcarte`, 10 tables) à l'état de référence : 6 catégories, 25 plats avec descriptions,
prix TTC en centimes, kcal, labels, 14 allergènes INCO, postes cuisine/bar, photos placeholder
locales (`public/menu/*.svg`), groupes d'options (min/max, obligatoires, suppléments) et le compte
gérant `admin@bipcarte.fr`. Rejouer la seed ne crée aucun doublon et ne touche pas aux autres
restaurants.

Hors production (`Rails.env.development?`) ou avec `SEED_DEMO_ORDERS=true` (staging), la seed crée
aussi 4 commandes de démonstration **du jour** pour peupler `/kitchen` et `/display` :
1 `reçue`, 1 `en préparation` (avec un **tour 2**, F07), 1 `prête` (visible sur `/display`),
1 `servie` — avec options/suppléments et notes (F05), postes cuisine + bar (F23), aucun identifiant
client (pas de PII) — et passe le plat « Baklava » **épuisé** (rupture, F28).
Ces commandes de démo sont marquées par l'acteur `seed-demo` dans `order_events` : rejouer la seed
supprime uniquement ces commandes puis les recrée datées du jour.

- **Dev** : `bin/rails db:seed` (commandes de démo activées par défaut).
- **Staging** : `RUN_SEED=true` et `SEED_DEMO_ORDERS=true` dans `config/deploy.staging.yml` ; le
  seed rejoue à chaque déploiement. Garde : `DemoOrdersSeeder.enabled?` refuse la production sans
  `STAGING_PROTECTED=true` + `SEED_DEMO_ORDERS=true` ; la prod (`config/deploy.yml`) ne positionne
  jamais `SEED_DEMO_ORDERS`.
- **Réinitialiser la démo staging** (commandes du jour + rupture, après un jour sans déploiement) :

```bash
bin/kamal app exec --reuse -d staging "bin/rails demo:reset"
```

Cette tâche (`lib/tasks/demo.rake`) est refusée en production réelle (autorisée seulement en
dev/test ou avec `STAGING_PROTECTED=true`).

## Déploiement (Kamal)

- Staging : `bin/kamal deploy -d staging` (voir `config/deploy.staging.yml`).
- Prod : `config/deploy.yml`, non déployée tant que staging n'est pas validé par le board.

Le registre d'images est local au VPS (`bipcarte-registry`, `registry:2` sur `127.0.0.1:5001`).
Kamal 2.13 construit sur le VPS via le builder buildx distant
`kamal-remote-ssh---root-187-124-40-70-<digest>` (digest du registre, cf.
`docs/ops/deploiement_kamal.md`), créé par le hook `.kamal/hooks/pre-build` avec
`--driver-opt network=host` pour que le build puisse pousser vers le loopback du registre.

Si un déploiement échoue à cause d'un état local du builder (builder sans `network=host`, contexte
pointant ailleurs), le hook le recrée automatiquement. Pour un reset manuel, repérer le nom exact
avec `docker buildx ls` puis :

```bash
docker buildx rm kamal-remote-ssh---root-187-124-40-70-<digest>
docker context rm kamal-remote-ssh---root-187-124-40-70-<digest>-context
bin/kamal deploy -d staging
```

Après la montée Kamal 2.13, redémarrer kamal-proxy une fois par hôte (`bin/kamal proxy reboot -d staging`)
avant le premier déploiement, et vérifier les timeouts proxy : tout est décrit dans
`docs/ops/deploiement_kamal.md` (COM-314).

Les tests `test/ops/kamal_pre_build_hook_test.rb` et `test/ops/docker_entrypoint_test.rb`
verrouillent le nom du builder (comparé à la gem Kamal), son idempotence et la table de vérité de
`bin/docker-entrypoint`.
