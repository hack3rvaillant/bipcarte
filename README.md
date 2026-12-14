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

Le rate-limit du login est de 10 tentatives par IP et par tranche de 3 minutes (11e tentative → HTTP 429).

## Base de données locale

Staging et prod tournent sur PostgreSQL 16 ; `StrongMigrations.target_version = 16` est posé dans
`config/initializers/strong_migrations.rb` pour que les contrôles soient évalués pour cette version
même si le Postgres local de dev est plus ancien.

## Déploiement (Kamal)

- Staging : `bin/kamal deploy -d staging` (voir `config/deploy.staging.yml`).
- Prod : `config/deploy.yml`, non déployée tant que staging n'est pas validé par le board.

Le registre d'images est local au VPS (`bipcarte-registry`, `registry:2` sur `127.0.0.1:5001`).
Kamal construit sur le VPS via le builder buildx distant `kamal-remote-ssh---root-187-124-40-70`,
créé par le hook `.kamal/hooks/pre-build` avec `--driver-opt network=host` pour que le build puisse
pousser vers le loopback du registre.

Si un déploiement échoue à cause d'un état local du builder (builder sans `network=host`, contexte
pointant ailleurs), le hook le recrée automatiquement ; en cas de doute, réinitialiser à la main :

```bash
docker buildx rm kamal-remote-ssh---root-187-124-40-70
docker context rm kamal-remote-ssh---root-187-124-40-70-context
bin/kamal deploy -d staging
```

Les tests `test/ops/kamal_pre_build_hook_test.rb` et `test/ops/docker_entrypoint_test.rb`
verrouillent le nom du builder (comparé à la gem Kamal), son idempotence et la table de vérité de
`bin/docker-entrypoint`.
