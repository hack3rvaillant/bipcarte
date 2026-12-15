# Audit — Rate limiting de la web app Bipcarte

Date : 15/12/2026 — Auteur : Théo (CTO)
Ticket : COM-119
Périmètre : codebase au HEAD `fbf815a` (copie de travail `design/COM-61-categories-admin-ui`, modifications non commitées sans rapport avec le rate limiting).
Aucun code applicatif modifié : audit en lecture seule, ce document est le seul ajout.

## 1. Méthode

- Lecture des contrôleurs, services, modèles et configurations concernés (`PlaceOrder`, `Admin::SessionsController`, `DemoRequestsController`, `Customer::OrdersController`, `Staff::OrdersController`, `config/environments/production.rb`, `config/cache.yml`, `config/database.yml`, `db/cache_schema.rb`).
- Lecture du code de la gem Rails 8.1.4.1 (`ActionController::RateLimiting`) et de Solid Cache 1.0.10 (`increment` / `failsafe`).
- Lecture des tests et des scripts de charge (`script/load_test_k6.js`, `script/load_test_ab.sh`).
- Exécution des tests ciblés (voir §6).

## 2. Inventaire des dispositifs en place

| Surface | Mécanisme | Seuil / fenêtre | Clé | Stockage | Dépassement |
|---|---|---|---|---|---|
| Commande client QR `POST /r/:slug/t/:token/orders` | `PlaceOrder#client_rate_limited?` (requête SQL, pas de cache) | 1 commande / 5 s / table | `table_id` | PostgreSQL (table `orders`) + verrou `SELECT … FOR UPDATE` sur la table | 429 JSON `{ error: "Veuillez patienter…" }` |
| Commande staff `POST /staff/orders` | `PlaceOrder#staff_rate_limited?` | 30 commandes / 60 s / restaurant (`STAFF_RATE_LIMIT_MAX`) | `restaurant_id` | PostgreSQL (`order_events` actor staff + `orders.created_at`) + verrou restaurant | 429 rendu HTML `:new` avec `@error` |
| Login gérant `POST /admin/login` | Rails `rate_limit` (compteur cache) | 10 POST / 3 min / IP | `request.remote_ip` (défaut Rails) | `Rails.cache` = Solid Cache en prod, memory_store en dev/test | 429 + vue `rate_limited` |
| Formulaire démo `POST /demo_requests` | Rails `rate_limit` | 5 POST / 10 min / IP | `request.remote_ip` (explicite) | idem | Redirection 303 vers `/#demo` + flash alert (pas de 429) |

Aucun autre endpoint (carte client, `menu_availability`, cuisine/KDS, back-office, import de carte, panier staff) n'est rate-limité.

## 3. Fonctionnement détaillé

### 3.1 Commandes client (F06/F07) — `app/services/place_order.rb`

Déroulé de `PlaceOrder#call` :

1. Rejet si `Idempotency-Key` > 128 caractères (422).
2. Pré-vérification hors transaction : si `(table, idempotency_key)` existe déjà → renvoie la commande existante (`:reused`, 201). Un rejeu idempotent ne consomme donc pas le quota et n'est jamais 429.
3. Refus si la table est inactive (422).
4. Validation du panier (prix, disponibilité, options) **avant** le rate-limit → un panier invalide renvoie 422 même dans la fenêtre de 5 s (comportement testé).
5. `persist_order` en transaction : `@table.lock!` (verrou de ligne PostgreSQL), revérification de l'idempotence sous verrou, puis `client_rate_limited?` : existence d'une commande de la table créée depuis moins de 5 s, en excluant les commandes dont l'`OrderEvent` initial a `actor = "staff"`. Si une commande client existe → résultat `:rate_limited` (429), aucune écriture.

Points solides :

- **Multi-process safe** : pas de cache partagé, l'état est en base et le verrou de ligne sérialise check + insertion (pas de check-then-act). Couvert par `test/services/place_order_concurrency_test.rb` (threads, vérification via `pg_locks`).
- **Double-tap** : index unique `(table_id, idempotency_key)` WHERE NOT NULL + relecture sous verrou + rattrapage `RecordNotUnique` avec retry (3 tentatives).
- **Fenêtre non cumulable** : une commande client sur une table bloque cette table 5 s, sans affecter les autres tables.
- **Staff isolé** : une commande staff ne bloque pas la commande QR du client, et inversement (testé).
- Erreurs de course (`RecordNotUnique`, séquence de ticket) rattrapées sans 500.

### 3.2 Commandes staff (F26) — `app/services/place_order.rb`

- Même pipeline que le client, avec `actor: "staff"`.
- Rate-limit : comptage des `OrderEvent` initiaux `actor = "staff"` du restaurant créés dans la dernière minute ; refus au 31e (`>= 30`).
- Verrou : `@restaurant.lock!` puis `@table.lock!` — toutes les commandes staff d'un même restaurant sont sérialisées.
- Idempotence : jeton par formulaire en session (`staff_idempotency_key`), rotation après succès ; le champ caché du formulaire prime s'il est présent.

### 3.3 Login gérant — `app/controllers/admin/sessions_controller.rb`

- `rate_limit to: 10, within: 3.minutes, only: :create` sans `by:` → clé Rails `rate-limit:admin/sessions:<remote_ip>` (le `scope` est `controller_path`).
- `Rails.cache.increment(key, 1, expires_in: 3.minutes)` : chaque POST compte (succès comme échec, mot de passe vide, email inconnu), fenêtre fixe ancrée au premier POST.
- 11e POST → `render :rate_limited, status: 429`. Testé (`test/controllers/admin/sessions_controller_test.rb`, « 11e tentative… »).
- En production, le store est Solid Cache (base PostgreSQL dédiée `*_cache`, schéma `db/cache_schema.rb`, préparée par `bin/rails db:prepare` dans `bin/docker-entrypoint`).

### 3.4 Formulaire de demande de démo — `app/controllers/demo_requests_controller.rb`

- `rate_limit to: 5, within: 10.minutes, only: :create, by: -> { request.remote_ip }`.
- Le `before_action` s'exécute **avant** l'action : chaque POST compte, y compris les POST invalides (422) et les soumissions honeypot.
- Au 6e POST : redirection 303 vers `/#demo` avec flash alert (pas de 429), aucune écriture. Testé (`test/integration/demo_requests_test.rb`, compteur par IP).
- Écriture + notification : la demande est sauvegardée avant l'enqueue e-mail, un échec d'enqueue ne fait pas échouer la requête.

### 3.5 Comportement de `rate_limit` Rails 8.1 + Solid Cache (vérifié dans les gems)

- `ActionController::RateLimiting#rate_limiting` : `count = store.increment(cache_key, 1, expires_in: within)` puis `if count && count > to`.
- **Si `store.increment` renvoie `nil`, la limite ne se déclenche pas.**
- `SolidCache::Store::Failsafe#failsafe` rattrape les erreurs transitoires (`ConnectionNotEstablished`, `AdapterTimeout`, `Deadlocked`, `LockWaitTimeout`, `QueryCanceled`, `StatementTimeout`) et renvoie la valeur par défaut (`nil` pour `increment`), en journalisant une erreur.

## 4. Conformité au besoin / à la spec

- ✅ 1 commande / 5 s / table (F06/F07) : conforme, atomique, testé y compris en concurrence.
- ✅ `POST /admin/login` : 10 tentatives / 3 min / IP → 429 sur la 11e, conforme au README.
- ✅ `POST /demo_requests` : 5 / 10 min / IP, conforme à `docs/landing/spec-technique.md`.
- ⚠️ Commande staff (F26) : `MVP_SPEC.md` §Sécurité demande un « compteur adapté **par session/table** ». L'implémentation utilise un plafond **global par restaurant** (30/min, toutes tables et tous appareils confondus). C'est fonctionnellement défendable (bloque un script), mais c'est une **écart assumé par rapport à la lettre de la spec** ; le commentaire de `place_order.rb` cite une cible de charge de 20 commandes/min/restaurant alors que le seuil est à 30.
- ⚠️ Documentation partielle : `README.md` et `QUALITE.md` ne mentionnent que le login (10/3 min) et la commande client (1/5 s/table). Le plafond staff (30/min/restaurant) et le rate-limit démo (5/10 min) ne figurent pas dans ces deux documents de référence. Le README parle de « tentatives » pour le login alors que **les connexions réussies consomment aussi** le quota.

## 5. Constats et risques

Classement indicatif : Élevé / Moyen / Faible.

### F1 — Moyen/Élevé — Fail-open du rate-limit login et démo si Solid Cache est indisponible

En production, `Rails.cache` = Solid Cache (base `*_cache`). Si cette base est lente ou inaccessible (timeout, connexion perdue, lock), `SolidCache::Store` rattrape l'erreur transitoire et `increment` renvoie `nil`. Le code Rails (`count && count > to`) laisse alors passer la requête : la protection anti-bourrage du login et l'anti-spam du formulaire démo **disparaissent silencieusement** (seule une ligne d'erreur est journalisée) pendant toute la panne.
Fichiers : `config/environments/production.rb:61`, `config/database.yml:95-97`, `solid_cache/lib/solid_cache/store/failsafe.rb:30-36`, `actionpack/.../rate_limiting.rb`.
À noter : le rate-limit des commandes n'est pas concerné (il est en base primaire, pas en cache).

### F2 — Moyen — Login admin : compteur par IP trop grossier, aucune limite par compte

- La clé est l'IP seule (`scope = controller_path`). Tous les gérants/staff d'un même restaurant derrière une NAT partagent 10 POST / 3 min. Plusieurs connexions légitimes (changement d'appareil, reconnexions) peuvent bloquer tout le monde.
- Les connexions **réussies** consomment le quota : un gérant qui se connecte/déconnecte 10 fois en 3 min est bloqué au 11e (test existant : 10 échecs puis un succès correct → 429).
- Aucune limite par email/compte : un attaquant qui distribue ses essais sur plusieurs IP n'est pas freiné par un compteur par compte, et l'unique compte gérant par restaurant est une cible de choix.
- Pas d'en-tête `Retry-After` sur le 429.

### F3 — Moyen — Surfaces coûteuses sans aucun rate-limit

- `POST /admin/menu/imports` (`Admin::MenuImportsController#create`) déclenche un `MenuImportJob` (extraction vision, potentiellement payante/lente) sans plafond : un compte compromis ou un script avec session peut saturer Solid Queue et le quota API vision. C'est précisément le risque de saturation mentionné dans les critères de qualité (timeouts API vision / Solid Queue).
- Endpoints publics de lecture sans limite : `GET /r/:slug/t/:token` et surtout `GET /r/:slug/t/:token/menu_availability` (polling toutes les ≤ 5 s par tous les clients) — surface de scraping / charge DB.
- Espaces authentifiés sans limite : transitions KDS (`PATCH /kitchen/orders/:id/transition`, `GET /kitchen/tickets/:id`), panier staff (`/staff/cart_items`), back-office admin en général. Impact limité car authentifiés, mais aucune borne.

### F4 — Faible/Moyen — Commandes client : les paniers invalides sont illimités

Le panier est validé avant le rate-limit (choix assumé pour renvoyer 422 et non 429). Conséquence : un script peut envoyer des POST avec panier invalide sans jamais toucher le quota ; chaque requête fait tout de même des requêtes DB (recherche plats/options). Pas de gravité immédiate, mais la surface de flood reste ouverte. Idem pour les clés d'idempotence > 128 caractères.

### F5 — Faible — Détails de comportement et hygiène HTTP

- Fenêtre **fixe** (ancrée au premier POST) pour login et démo : une rafale juste à cheval sur deux fenêtres peut passer jusqu'à 2× le seuil en quelques secondes (comportement standard de `rate_limit`, à connaître).
- `created_at` de `orders` est posé à l'insert : le quota client se base sur l'heure d'insertion. Un verrou de table attendu > 5 s peut laisser passer une requête arrivée dans la fenêtre (cas marginal).
- Commande client : un 429 n'expose pas d'en-tête `Retry-After` (pas bloquant, mauvaise pratique HTTP).
- Les messages de `PlaceOrder` sont des chaînes françaises codées en dur, alors que le reste de l'app utilise les locales i18n (`bipcarte.flash.*`) — incohérence de maintenabilité, pas de bug.
- `PlaceOrder#staff_rate_limited?` compte tous les événements initiaux `actor = "staff"` : si un autre chemin de création staff apparaît plus tard sans passer par `PlaceOrder`, ou si un statut d'annulation est ajouté, la règle devra être revue (aujourd'hui cohérent, statuts `received/preparing/ready/served` sans annulation).

### F6 — Faible — Dépendance à `request.remote_ip` derrière kamal-proxy (à vérifier en staging)

Les limiteurs login et démo sont keyés sur `request.remote_ip`. En production derrière kamal-proxy, Rails doit voir l'IP réelle du client via `X-Forwarded-For` et ses `ActionDispatch::RemoteIp` par défaut (qui font confiance aux plages privées). Aucun `config.action_dispatch.trusted_proxies` explicite n'est défini. Si la chaîne XFF n'est pas correctement posée, **tous les clients partageraient l'IP du proxy** : la 6e demande démo toutes IP confondues bloquerait le formulaire pour tout le monde, et 10 POST de login toutes IP confondues bloqueraient la connexion admin. À vérifier impérativement sur staging (`request.remote_ip` en logs / test avec deux IP externes). Aucun point de contrôle automatisé n'existe pour ça.

### F7 — Faible — Couverture de tests

Existant et vert :
- rate-limit client (test unitaire, requête, concurrence multi-process, idempotence sous verrou, 422 vs 429, 429 sans écriture) ;
- rate-limit staff (rafale, scope restaurant, expiration, isolation client/staff) ;
- login admin (11e tentative → 429) ;
- démo (6e POST → alerte, isolation par IP).

Non couvert :
- panne/indisponibilité de Solid Cache (fail-open) ;
- consommation du quota par un login admin réussi ;
- comportement sur fenêtre fixe / en-tête `Retry-After` (non implémenté) ;
- absence de limite sur `admin/menu_imports` (constat, pas un test manquant en soi) ;
- pas de test de charge du rate-limit staff en concurrence (le verrou restaurant est testé de fait via le verrou table, mais pas spécifiquement la course de rafale staff).

## 6. Vérifications exécutées

```
$ NO_COVERAGE=1 bin/rails test \
    test/requests/order_rate_limit_test.rb \
    test/services/place_order_staff_test.rb \
    test/integration/demo_requests_test.rb \
    test/controllers/admin/sessions_controller_test.rb \
    test/services/place_order_concurrency_test.rb
44 runs, 283 assertions, 0 failures, 0 errors, 0 skips
```

`test/services/place_order_concurrency_test.rb` relancé 3 fois : 5 runs, 21 assertions, 0 failure à chaque fois.

Note : la suite partielle est lancée avec `NO_COVERAGE=1` car SimpleCov (`refuse_coverage_drop` + seuils 90/60) échoue par construction sur un sous-ensemble de fichiers. Le premier lancement avec couverture a retourné 44 runs / 0 failures / 1 error (non reproduit sur les deux lancements suivants ni sur la relance ciblée de la concurrence) — à surveiller si cela réapparaît, possible flakiness d'un test de concurrence.

## 7. Recommandations (à arbitrer, non implémentées)

1. **Login admin** : ajouter une limite par compte/email (ou combiner IP + compte), ne compter que les échecs (ou accepter explicitement que les succès comptent), et documenter le comportement NAT partagé. Ajouter `Retry-After` sur les 429.
2. **Fail-open cache** : décider de la politique (fail-open assumé vs repli store mémoire vs compteur DB pour le login). Au minimum, alerter si `SolidCacheStore` échoue sur les actions de rate-limit (brancher `error_handler` sur l'alerting ops).
3. **Import de carte** : plafonner `POST /admin/menu/imports` (ex. 5/heure/restaurant) pour protéger le quota vision et Solid Queue, et borner le nombre de jobs en attente par restaurant.
4. **Endpoints publics** : envisager un rate-limit léger par IP sur `menu_availability` et les pages carte, ou au moins un cache/monitoring.
5. **Panier invalide** : envisager un compteur de requêtes par table/IP (indépendant des commandes créées) pour borner le flood en 422.
6. **Doc** : compléter `README.md` / `QUALITE.md` avec le seuil staff (30/min/restaurant), le seuil démo (5/10 min), et la précision « les tentatives réussies de login comptent ».
7. **Staging** : vérifier `request.remote_ip` derrière kamal-proxy avec deux IP clientes distinctes, et ajouter un test/contrôle de non-régression si possible.
8. **Staff** : confirmer au board que le plafond global restaurant (30/min) remplace le « par session/table » de la spec, ou ajuster le seuil (20/min cible vs 30 actuel).

## 8. Conclusion

Le cœur du backpressure — commande client 1/5 s/table et idempotence double-tap — est **solide et prouvé** (transaction + verrou de ligne + tests de concurrence). Le login admin et le formulaire démo reposent sur le `rate_limit` Rails + Solid Cache : corrects en fonctionnement nominal et testés, mais avec trois angles morts : fail-open en cas de panne du cache, granularité IP seule sans limite par compte, et absence de rate-limit sur les surfaces coûteuses (import vision, polling public). Aucun contournement direct du quota client n'a été identifié.
