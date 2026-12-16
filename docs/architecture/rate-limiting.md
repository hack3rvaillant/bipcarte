# Rate limiting — architecture et exploitation

> Document de référence du rate limiting de Bipcarte (COM-122/T1 socle, complété par
> COM-123/T2, COM-124/T3, COM-126/T5 et COM-127/T6). Spec de référence :
> `docs/architecture/spec-rate-limiting.md`
> (§2 principes, §3 politiques, §4 fichiers, §5 matrice de tests). Audit initial :
> `docs/architecture/audit-rate-limiting.md`.
> Ce document décrit CE QUI EST EN PLACE dans le registre `RateLimit::Policies` ;
> toutes les surfaces T1 à T5 (dont T4 / COM-125) sont livrées et actives.

## 1. Registre unique — `RateLimit::Policies`

Source unique des seuils, fenêtres, clés, stockage, politique de panne et format de réponse :
`app/services/rate_limit/policies.rb`.

```ruby
struct Policy(name:, to:, within:, storage:, key:, fail_mode:, response:)
```

- `to` : nombre de requêtes admises par fenêtre (`count > to` ⇒ refus) ;
- `within` : fenêtre fixe en secondes, ancrée au premier comptage (`within_duration` = `within.seconds`) ;
- `storage` : `:database` (étage critique) ou `:cache` (étage bord, `Rails.cache` / Solid Cache) ;
- `key` : nature de la clé (`:table_id`, `:restaurant_id`, `:remote_ip`, …) ;
- `fail_mode` : `:fail_closed` ou `:fail_open` (imposé `:fail_closed` pour `:database`) ;
- `response` : `:json_429`, `:html_429`, `:redirect_alert`, `:service_unavailable` ;
- `in_flight_limit` : optionnel, réservé à l'étage base — plafond d'objets simultanés
  « en vol » (ex. imports `pending`/`processing`), validé entier > 0.

Politiques en place dans le registre (`main`, après T1, T2, T3, T4 et T5 — 13 politiques actives) :

| Politique | Seuil / fenêtre | Clé | Stockage / panne | Réponse |
|---|---|---|---|---|
| `:customer_order` | 1 commande / 5 s / table | `table_id` | base + verrou table, fail-closed | 429 JSON + `Retry-After` |
| `:customer_order_anti_flood` | 20 POST / 60 s / table (toutes réponses confondues, y compris 422 et clé d'idempotence trop longue) | `table_id` | cache, fail-open journalisé | 429 JSON + `Retry-After` |
| `:staff_order` | 30 commandes / 60 s / restaurant (plafond global, décision board 15/12) | `restaurant_id` | base + verrou restaurant, fail-closed | 429 HTML + `Retry-After` |
| `:menu_import` | 5 imports / 60 min / restaurant **et** au plus 2 imports `pending`/`processing` simultanés (`in_flight_limit`) | `restaurant_id` | base + verrou restaurant, fail-closed | 429 HTML + `Retry-After` |
| `:admin_login_ip` | 10 POST / 3 min / IP (succès inclus) | `request.remote_ip` | cache, fail-closed ⇒ 503 | 429 HTML + `Retry-After` |
| `:admin_login_account` | 5 échecs / 15 min / email normalisé (`strip.downcase`) ; un succès remet à zéro | hash(email) | cache, fail-closed ⇒ 503 | 429 HTML générique identique à l'IP (anti-énumération) + `Retry-After` |
| `:admin_account_delete` | 5 DELETE / 15 min / utilisateur connecté (toutes tentatives de confirmation du mot de passe, réussies ou non ; COM-148) | `user_id` (haché) | cache, fail-closed ⇒ 503 | 429 HTML `Ui::RateLimitUnavailableComponent` (`bipcarte.rate_limit.admin_account_delete`) + `Retry-After` |
| `:demo_request_ip` | 5 POST / 10 min / IP | `request.remote_ip` | cache, fail-open journalisé | 303 + flash + `Retry-After` |
| `:registration_ip` | 5 POST / 10 min / IP (`GET /inscription` non compté) | `request.remote_ip` | cache, fail-open journalisé | 429 HTML + `Retry-After` |
| `:menu_availability` | 30 GET / 60 s / jeton de table | `table_token` (haché) | cache, fail-open journalisé | 429 JSON + `Retry-After` |
| `:customer_menu` | 60 GET / 60 s / IP | `request.remote_ip` | cache, fail-open journalisé | 429 HTML + `Retry-After` |
| `:authenticated_envelope` | 300 requêtes / 60 s / utilisateur connecté (toutes méthodes confondues) | `user_id` | cache, fail-open journalisé | 429 HTML + `Retry-After` |

Accès : `RateLimit::Policies.fetch(:demo_request_ip)` (lève `KeyError` si inconnu), `.all`, `.names`.
Les constantes historiques de `PlaceOrder` (`RATE_LIMIT_WINDOW`, `STAFF_RATE_LIMIT_WINDOW`,
`STAFF_RATE_LIMIT_MAX`) sont de simples alias dérivés du registre.

**Garde-fou bloquant** : le cop maison `Bipcarte/RateLimitPolicy` (`.rubocop.yml`, severity
`error`, exécuté par `bin/rubocop` en hook overcommit et en CI) interdit :
- toute macro Rails `rate_limit` hors de `app/services/rate_limit/` et des tests ;
- toute constante de seuil **dont le nom correspond au motif**
  `*RATE_LIMIT_{MAX,TO,WINDOW,WITHIN,LIMIT,SECONDS}` en dur hors du registre (un alias
  qui référence explicitement `RateLimit::Policies` est accepté).

Le motif de nom ne couvre pas une constante arbitraire (ex. `LOGIN_MAX_ATTEMPTS`) ni une
borne inline : c'est pourquoi un test dédié vérifie que chaque appel applicatif à
`RateLimit::CacheLimiter.new` lit sa politique via `RateLimit::Policies.fetch`, et que
chaque entrée du registre est gelée et validée à la construction.

Toute nouvelle limite passe donc par une entrée du registre + `RateLimit::CacheLimiter`
(étage cache) ou `PlaceOrder` (étage base). Tests de police :
`test/lib/rubocop/cop/bipcarte/rate_limit_policy_cop_test.rb`.

## 2. Deux étages, une règle par surface

| Étage | Stockage | Politique de panne | Surfaces (état actuel) |
|---|---|---|---|
| **Critique** | PostgreSQL, état existant en base + verrou `SELECT … FOR UPDATE` | **fail-closed** | commande client (verrou table), commande staff (verrou restaurant), import de carte (verrou restaurant) |
| **Bord** | `Rails.cache` (Solid Cache en prod, memory_store en test) | explicite par politique | login IP et compte (`:fail_closed`), anti-flood panier, `menu_availability`, page carte, enveloppe authentifiée, démo et inscription (`:fail_open`) |

- **Étage base (`:database`)** : l'implémentation SQL + verrou existante est conservée
  (multi-process safe, pas de cache partagé) ; seuls les seuils/fenêtres et la
  journalisation passent par le registre et les services `RateLimit::*`. Un refus renvoie
  `retry_after` calculé sur la fin de fenêtre (dernier compteur client, plus ancien
  compteur staff de la fenêtre).
- **Import de carte (`RateLimit::MenuImportLimiter`, T3)** : la vérification et la création
  de l'import se font dans la même transaction sous verrou du restaurant
  (`SELECT … FOR UPDATE`), donc deux POST concurrents sont sérialisés et le plafond de
  2 imports `pending`/`processing` n'est jamais dépassé. Ordre : contrôle du plafond
  in-flight (`in_flight_limit`), puis quota horaire (comptage des `menu_imports.created_at`
  des 60 dernières minutes ; `Retry-After` = temps restant avant sortie du plus ancien
  import compté). Un refus intervient **avant** `MenuImportFileValidator.validate!`,
  l'attachement du fichier et `MenuImportJob.perform_later` : aucun `MenuImport`, aucun
  blob, aucun job, aucun quota vision consommé. Le quota horaire se compte sur les
  imports réellement créés (un fichier invalide ou un refus ne consomme rien). En cas de
  panne PostgreSQL pendant la vérification : décision `:fail_closed`, log
  `rate_limit.store_unavailable`, réponse 503 générique (`Ui::RateLimitUnavailableComponent`)
  avec `Retry-After` — jamais de passage silencieux. Refus : 429 HTML (rendu `:new` +
  flash i18n `bipcarte.rate_limit.menu_import.*`), en-tête `Retry-After` borné par la
  fenêtre de 3600 s.
- **Étage cache (`:cache`)** : `RateLimit::CacheLimiter` incrémente un compteur à fenêtre
  fixe (`rate_limit:<policy>:<sha256(clé) tronqué>`) et stocke le `reset_at` au 1er
  comptage. Si le `reset_at` a disparu du store en cours de fenêtre (éviction LRU, TTL,
  `write` en échec), il est réécrit à la requête suivante (ou remplacé au démarrage d'un
  nouveau compteur) pour que `Retry-After` continue de désigner la fin de fenêtre. Le
  compteur est incrémenté avant comparaison : chaque POST compte, y compris
  les requêtes ensuite invalides (comportement Rails `rate_limit` conservé).
- **Anti-flood panier invalide (`POST /r/:slug/t/:token/orders`, T5)** : le contrôleur
  (`Customer::OrdersController#reject_anti_flood`) vérifie la politique
  `:customer_order_anti_flood` (20 POST / 60 s / table, cache, `:fail_open`) **après** la
  résolution de la table et **avant** `PlaceOrder` : toute requête POST comptée (panier
  valide, 422, clé d'idempotence trop longue). Les 20 premiers paniers invalides répondent
  422 comme avant ; au-delà, 429 JSON (`{ error, retry_after }` issu de
  `bipcarte.rate_limit.customer_order_anti_flood`) + `Retry-After`. En cas de panne du
  store, la requête poursuit normalement (`:fail_open`) et la panne est journalisée
  `rate_limit.store_unavailable`. Le quota 1 commande / 5 s / table en base + verrou reste
  prioritaire et inchangé : un panier invalide dans la fenêtre de 5 s après une commande
  valide reste 422, et un rejeu idempotent reste 201 sans consommer ce quota.
- **Login gérant — compte (`POST /admin/login`, T2)** : `Admin::SessionsController` contrôle
  d'abord `:admin_login_ip` (10 POST / 3 min / IP, succès inclus) puis `:admin_login_account`
  (5 échecs / 15 min / email normalisé `strip.downcase`, clé hachée). Seul un POST en échec
  incrémente le compteur compte ; un succès le remet à zéro. Le 429 HTML est générique,
  identique pour un email existant ou inconnu (anti-énumération). Store indisponible :
  `:fail_closed` ⇒ 503 générique sans session ouverte.
- **Suppression de compte (`DELETE /admin/account`, COM-148)** : la confirmation du mot de passe
  actuel est protégée par `:admin_account_delete` (5 tentatives / 15 min / utilisateur connecté,
  clé `user_id` hachée, cache, `:fail_closed`), vérifiée **avant** l'authentification du mot de
  passe : chaque DELETE compte, et au-delà du seuil la réponse est un 429 HTML
  (`Ui::RateLimitUnavailableComponent`, `bipcarte.rate_limit.admin_account_delete`) +
  `Retry-After`, sans suppression ni vérification. Store indisponible ⇒ 503 générique
  `:fail_closed` (aucune suppression). Le contrôle se cumule avec l'enveloppe authentifiée.
- **Lecture et espaces authentifiés (T4 / COM-125)** : toutes les surfaces `:fail_open`
  journalisées, contrôlées par `RateLimit::CacheLimiter` avant les lookups métier.
  - `GET /r/:slug/t/:token/menu_availability` (`Customer::MenusController#menu_availability`,
    politique `:menu_availability`) : 30 GET / 60 s / jeton de table (clé = jeton haché),
    429 JSON `{ error, retry_after }` (`bipcarte.rate_limit.menu_availability`) + `Retry-After`,
    `Cache-Control: no-store`. Le polling normal (≤ 12 GET/min) reste très en dessous du
    seuil et n'est jamais bloqué.
  - Page carte `GET /r/:slug/t/:token` (`Customer::MenusController#show`, politique
    `:customer_menu`) : 60 GET / 60 s / IP, 429 HTML rendu par
    `Ui::RateLimitUnavailableComponent` (`bipcarte.rate_limit.customer_menu`) + `Retry-After`.
  - Espaces authentifiés (`Admin::BaseController`, `Staff::BaseController`,
    `Kitchen::BaseController` via le concern `AuthenticatedRateLimit`, politique
    `:authenticated_envelope`) : enveloppe de 300 requêtes / 60 s / utilisateur connecté
    (`user_id`), toutes méthodes et toutes surfaces KDS/staff/admin confondues (y compris
    les transitions KDS). Le `before_action` est déclaré après `require_authentication` :
    une requête non authentifiée est redirigée vers le login sans consommer le compteur.
    Refus : 429 HTML `Ui::RateLimitUnavailableComponent` (`bipcarte.rate_limit.authenticated_envelope`)
    + `Retry-After`.

## 3. Panne de store (F1 de l'audit)

`RateLimit::StoreWrapper` enveloppe le store et normalise toute indisponibilité en `nil`
(ou `false` pour `write`) :
- `SolidCache::Store::Failsafe` renvoie déjà `nil` sur erreur transitoire (timeout,
  connexion perdue, lock) ;
- toute exception d'un autre store est rattrapée ; sa classe est conservée pour le log
  `rate_limit.store_unavailable` (`error_class`).

Décision selon la politique du registre (`RateLimit::CacheLimiter#check`) :
- `:fail_closed` (login IP et compte) ⇒ décision `:fail_closed`, réponse **503 Service Unavailable**
  générique (`Ui::RateLimitUnavailableComponent`, clé i18n
  `bipcarte.rate_limit.service_unavailable.*`), en-tête `Retry-After`, **aucune
  authentification silencieuse, aucune écriture, aucune redirection vers le login**.
  Un compteur de login en panne ne laisse jamais passer la requête.
- `:fail_open` (démo, anti-flood panier) ⇒ décision `:fail_open`, la requête est traitée normalement (démo :
  303 + flash) **et** la panne est journalisée `rate_limit.store_unavailable` (motif à
  surveiller / alerter côté ops : `docs/ops/alerting.md`, `AlertNotifier`).

## 4. Contrat HTTP commun des refus — `RateLimit::Responder` + `RateLimit::RetryAfter`

- **`Retry-After`** : en-tête entier de secondes restantes avant la fin de la fenêtre,
  toujours `≥ 1` et borné par `within` (`RateLimit::RetryAfter.compute`), présent sur
  **tous** les 429 et 503.
- **429 JSON** (`POST /r/:slug/t/:token/orders`, `POST /r/:slug/t/:token/o/:order_id/rounds`) :
  `{ "error": "<message>", "retry_after": <entier> }`, statut 429, en-tête `Retry-After`
  aligné sur `retry_after`.
- **429 HTML** (commande staff, login admin) : rendu existant conservé
  (`render :rate_limited` pour le login, `render :new` avec `@error` pour le staff),
  statut 429, + en-tête `Retry-After`.
- **Démo** : comportement existant conservé — 303 vers `/#demo` + flash alert — + en-tête
  `Retry-After`.
- **503 fail-closed** : **document HTML complet** (doctype, `html[lang]`, `head` avec
  charset/viewport/title et feuilles de style), corps générique i18n
  (`Ui::RateLimitUnavailableComponent`), statut 503, en-tête `Retry-After` ; jamais de
  redirection vers le login.

Les messages applicatifs nouveaux passent par `config/locales/fr-FR.yml`
(`bipcarte.rate_limit.*`). Les messages existants de `PlaceOrder` ne sont pas migrés
dans ce lot (point 7 de l'audit, hors scope).

## 5. Observabilité

`RateLimit::Log` émet une ligne JSON structurée par événement, **sans PII ni corps de
requête** — jamais d'IP, d'email, de jeton ni de clé brute :

| Événement | Niveau | Champs |
|---|---|---|
| `rate_limit.allowed` | info | `policy`, `key_hash`, `count`, `decision: "allowed"` |
| `rate_limit.rejected` | warn | `policy`, `key_hash`, `count`, `to`, `within`, `retry_after`, `decision: "rate_limited"` |
| `rate_limit.store_unavailable` | warn | `policy`, `key_hash`, `fail_mode`, `decision` (`fail_closed`/`fail_open`), `error_class`, `reason` (`increment_returned_nil`/`exception`) |

`key_hash` = 16 premiers caractères hexadécimaux du SHA-256 de la clé applicative
(`RateLimit::Log.key_hash`) ; le même hachage est utilisé dans la clé de cache, de sorte
que l'IP ou le jeton en clair n'est jamais stocké dans Solid Cache ni dans les logs.
Limite connue : ce hachage non salé reste inversable pour un espace de clés faible
(IPv4) ; le passage à un HMAC avec secret applicatif (compteurs par email notamment) reste
à arbitrer avec Théo.

Les événements couvrent à la fois l'étage cache (pannes et refus) et l'étage base
(`PlaceOrder` journalise `allowed`/`rejected` pour les commandes client et staff), ce que
`ActiveSupport::Notifications` (`rate_limit.action_controller`) ne fait pas à lui seul.

## 6. Couverture de tests (T1–T3, T5)

- `test/services/rate_limit/` : registre, `RetryAfter`, `StoreWrapper`, `CacheLimiter`
  (seuil nominal, fenêtre fixe, isolation de clé, `Retry-After`, panne `nil`/exception,
  `fail_closed` et `fail_open`, hachage des clés, aucune PII dans les logs).
- `test/requests/rate_limit_contract_test.rb` : matrice §5 points 1, 2, 4 sur les 4
  surfaces existantes au moment de T1 (JSON/HTML/303, `Retry-After`, 503 login
  fail-closed sans session, démo fail-open + log).
- `test/services/place_order_rate_limit_retry_after_test.rb` : `retry_after` et
  journalisation de l'étage base (client + staff).
- Non-régression : `order_rate_limit_test.rb`, `place_order_staff_test.rb`,
  `staff_orders_test.rb`, `demo_requests_test.rb`,
  `admin/sessions_controller_test.rb`, `place_order_concurrency_test.rb`,
  `place_order_test.rb`, `place_order_round_test.rb`.
- Cop : `test/lib/rubocop/cop/bipcarte/rate_limit_policy_cop_test.rb`.
- Composant 503 : `test/components/ui/rate_limit_unavailable_component_test.rb`.
- Import de carte (T3) : `test/services/rate_limit/menu_import_limiter_test.rb`,
  `test/requests/menu_import_rate_limit_test.rb` (matrice §5 points 1–4 : 5/60 min,
  plafond in-flight, refus avant validation/attachement/job, `Retry-After`, isolation,
  expiration, fail-closed 503) et
  `test/services/menu_import_rate_limit_concurrency_test.rb` (point 5 : rafale 4 threads
  × 3 tours + vérification par verrou `pg_locks`).
- Suppression de compte (COM-148) : `test/controllers/admin/accounts_controller_test.rb`
  (5 tentatives puis 429 + `Retry-After` même avec le bon mot de passe, isolation par
  utilisateur, store indisponible ⇒ 503 `:fail_closed` sans suppression, `RecordNotDestroyed`
  ⇒ 422 + flash générique).
- Login admin durci (T2) : `test/requests/admin_login_rate_limit_test.rb` (matrice §5
  points 1–4 et 6 : 10 POST / 3 min / IP succès inclus, 5 échecs / 15 min / email
  normalisé avec clé hachée, succès remettant à zéro, 429 générique anti-énumération,
  panne de store `:fail_closed` ⇒ 503 journalisé sans session).
- Anti-flood panier invalide et `Retry-After` commandes (T5) :
  `test/requests/customer_order_anti_flood_test.rb` (matrice §5 points 1, 2, 3, 4, 7 :
  20 paniers invalides 422 puis 429 JSON + `Retry-After` sans création de commande,
  clé d'idempotence trop longue comptée, isolation par table, expiration 60 s, panne de
  store `:fail_open` + log, rejeu idempotent 201, 422-avant-429 dans la fenêtre 5 s,
  `Retry-After` sur 429 client et staff).

- Lecture et espaces authentifiés (T4) : `test/requests/rate_limit_read_paths_test.rb`
  (matrice §5 points 1–4 sur les 3 surfaces : seuils 30/60/300, `Retry-After`, 429 JSON
  ou HTML avant lookups, isolation par jeton/IP/utilisateur, expiration 60 s, panne de
  store `:fail_open` + log, polling 12 GET/min sur 2 min jamais refusé, requêtes non
  authentifiées hors compteur sur KDS/staff/admin, KDS transitions et création admin
  soumises à l'enveloppe).

## 7. Suite du chantier

- **T1** : socle harmonisé (registre, contrat 429/503, cop, doc) — livré (COM-122).
- **T2** : compteur login par compte (5 échecs / 15 min, hash email), succès non compté
  et remettant à zéro, 429 identique anti-énumération — livré (COM-123).
- **T3** : import de carte plafonné (5/h/restaurant + 2 jobs en attente) — livré (COM-124).
- **T4** : surfaces de lecture (`menu_availability`, page carte) et enveloppe authentifiée
  (KDS, staff, back-office) en `:fail_open` — livré (COM-125).
- **T5** : anti-flood panier invalide (20 POST/60 s/table, cache `:fail_open`) — livré (COM-126).
- **T6** : documentation alignée (`docs/architecture/rate-limiting.md`, `README.md`,
  `QUALITE.md`, `MVP_SPEC.md`, commentaire `PlaceOrder`, renvois de la spec) — livré (COM-127).

Chaque ticket ajoute ses entrées dans `RateLimit::Policies` et complète ce document.
**Règle de documentation** : un seuil n'est décrit ici comme actif que s'il existe dans
`RateLimit::Policies` sur `main` ; toute autre valeur relève de la spec (§1.1) ou de la
décision board.
