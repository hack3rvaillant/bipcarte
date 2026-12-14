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
