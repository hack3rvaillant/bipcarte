# Spécification — Rate limiting de la web app Bipcarte (harmonisation)

Date : 15/12/2026 — Auteur : Théo (CTO)
Ticket : COM-119 (suite de l'audit `docs/architecture/audit-rate-limiting.md`)
Statut : validée par le board le 15/12/2026 (arbitrages §6 tranchés) — tickets T1–T6 ouverts pour Nora
Base : audit COM-119 §5 (constats) et §7 (recommandations 1–6 et 8).
Doc d'architecture de référence (état livré, tenue à jour par T1–T6) : `docs/architecture/rate-limiting.md` (COM-122, complétée par COM-123, COM-124, COM-126 et COM-127).

## 1. Objectif

Améliorer et **harmoniser** le rate limiting de l'application à partir des constats de
l'audit, sans changer ce qui fonctionne :

- **design commun** : un seul registre de politiques (seuils, fenêtres, clés, stockage,
  politique de panne, réponse), une seule façon de répondre 429 (`Retry-After`,
  corps cohérent), un seul endroit où lire les seuils (doc + code) ;
- **combler les angles morts** : fail-open en cas de panne de cache (F1), login par IP seule
  et succès comptés (F2), surfaces coûteuses/lecture sans borne (F3), flood de paniers
  invalides (F4), absence de `Retry-After` (F5) ;
- **documenter** les seuils réels (F6 partiel / constat 6 de l'audit).

Ce qui est déjà solide reste **inchangé sur le fond** : commande client 1/5 s/table en base
avec verrou `SELECT … FOR UPDATE`, idempotence double-tap, isolation client/staff,
422-avant-429 pour un panier invalide.

### Hors scope (explicite)

- **Point 7 de l'audit** : migration des messages de `PlaceOrder` vers i18n — non traitée ici.
- **Vérification staging de `request.remote_ip` derrière kamal-proxy** (recommandation 7 de
  l'audit) : contrôle d'exploitation séparé, hors de cette spec technique. Aucun changement
  de clé n'est demandé tant que le contrôle n'est pas fait (les clés IP sont conservées).
- Refonte du stockage des commandes, changement du quota client 1/5 s/table, refonte
  de Solid Cache/Solid Queue, changement des seuils démo (5/10 min).

## 2. Principes directeurs

### 2.1 Deux étages, une règle par surface

| Étage | Stockage | Politique de panne | Surfaces |
|---|---|---|---|
| **Critique** (écriture coûteuse, correctionnel) | PostgreSQL (état existant en base, verrous `SELECT … FOR UPDATE`) | **fail-closed** : si la vérification ne peut pas s'exécuter, la requête est refusée (pas de passage silencieux) | commande client, commande staff, import de carte, compteur d'échecs de login par compte |
| **Bord** (lecture, surfaces authentifiées, anti-flood) | `Rails.cache` (Solid Cache en prod) | **explicite par politique** : `:fail_open` (journalisé + alertable) ou `:fail_closed` (refus 503 journalisé) | login par IP (`:fail_closed`), démo (`:fail_open`), polling disponibilité, page carte, KDS/staff/admin (`:fail_open`), flood panier invalide (`:fail_open`) |

Règle d'arbitrage : une surface dont l'abus **coûte** (vision, saturation Solid Queue,
création de commande) ou **protège un accès** (login) est dans l'étage critique ou en
`:fail_closed`. Une surface de lecture ou de confort est en `:fail_open` pour ne jamais
transformer une panne de cache en panne d'application.

**F1 — fail-open du login** : le store de rate-limit du login IP est enveloppé pour détecter
`store.increment == nil` (cas `SolidCache::Store::Failsafe` sur erreur transitoire). Dans ce
cas : réponse **503 Service Unavailable** (page/JSON générique, pas de 500), ligne de log
structurée `rate_limit.store_unavailable`, jamais d'authentification silencieuse. Pour les
politiques `:fail_open`, un `nil` laisse passer la requête **et** journalise la même ligne.

### 2.2 Un registre unique des politiques

Un module unique (ex. `RateLimit::Policies` sous `app/services/rate_limit/`) déclare
**toutes** les politiques :

```
struct Policy(name:, to:, within:, storage:, key:, fail_mode:, response:)
```

- `storage` ∈ `:database` | `:cache` ;
- `fail_mode` ∈ `:fail_closed` | `:fail_open` (ignoré/forcé pour `:database`) ;
- `response` ∈ `:json_429` | `:html_429` | `:redirect_alert` | `:service_unavailable` ;
- les seuils référencés dans les contrôleurs/services et dans la doc proviennent de ce
  registre (constantes existantes conservées comme alias ou remplacées ; pas de seuil
  dupliqué ailleurs).

Un **cop RuboCop maison** `Bipcarte/RateLimitPolicy` (severity error, standard projet)
interdit `rate_limit` Rails en dehors du module `RateLimit` (et de ses tests), et interdit
les constantes de seuil de rate-limit hors du registre : toute nouvelle limite passe par le
registre, sinon la CI échoue. Les hooks overcommit existants l'exécutent automatiquement
(`.overcommit.yml` n'est pas modifié dans le principe : le cop tourne dans `bin/rubocop`,
déjà branché en hook et en CI).

### 2.3 Contrat HTTP commun des refus

- **429 Too Many Requests** avec en-tête `Retry-After: <entier secondes>` sur **tous** les
  429 (JSON et HTML), valeur = secondes restantes avant la fin de la fenêtre (≥ 1).
- Format **JSON** (endpoints JSON : commande client, `menu_availability`) :
  `{ "error": "<message>", "retry_after": <entier> }`, statut 429.
- Format **HTML** (login, back-office, staff, KDS, page carte) : vue/rendu 429 existant
  (`Admin::SessionsController#rate_limited` conservé), + `Retry-After`.
- **Démo** : comportement existant conservé (303 vers `/#demo` + flash alert), + `Retry-After`
  sur la réponse de refus.
- **503** (`:fail_closed` avec store indisponible) : corps générique i18n, pas de
  redirection vers login.
- Les messages applicatifs des nouvelles limites passent par `config/locales/fr-FR.yml`
  (convention `docs/architecture/i18n.md`). Les messages existants de `PlaceOrder` ne sont
  **pas** migrés dans ce ticket (hors scope, voir §1).

### 2.4 Observabilité

- Émettre une ligne de log structurée à chaque refus : `rate_limit.rejected` avec `policy`,
  `key_hash` (clé hachée si elle contient un email ou une IP — jamais l'email ni l'IP en
  clair), `count`, `to`, `within`, `retry_after`.
- Émettre `rate_limit.store_unavailable` (avec `policy`, classe d'erreur) quand un store
  renvoie `nil` ; l'alerter via le canal ops existant (`docs/ops/alerting.md`,
  `AlertNotifier`) ou, au minimum, documenter le motif exact à surveiller dans les logs et
  brancher une alerte simple si le mécanisme existant le permet sans nouvelle dépendance.
- S'abonner à `ActiveSupport::Notifications` (`rate_limit.action_controller`) ne suffit pas
  à lui seul : il faut aussi couvrir les compteurs en base et les pannes de store.

## 3. Politiques cibles

| Surface | Seuil / fenêtre | Clé | Stockage / panne | Réponse |
|---|---|---|---|---|
| Commande client `POST /r/:slug/t/:token/orders` (inchangé sur le fond) | 1 commande / 5 s / table | `table_id` | DB + verrou table, fail-closed | 429 JSON + `Retry-After` |
| Commande client — **anti-flood panier invalide** | 20 POST / 60 s / table (toutes réponses confondues, y compris 422 et clé d'idempotence trop longue) | `table_id` | cache, `:fail_open` | 429 JSON + `Retry-After` (le 422 reste renvoyé pour les 20 premiers paniers invalides ; la limite de 1 commande/5 s reste prioritaire et inchangée) |
| Commande staff `POST /staff/orders` | 30 commandes / 60 s / restaurant (`STAFF_RATE_LIMIT_MAX`, arbitré board 15/12) | `restaurant_id` | DB + verrou restaurant, fail-closed | 429 HTML + `Retry-After` |
| Import de carte `POST /admin/menu/imports` | 5 imports / 60 min / restaurant **et** au plus 2 imports `pending`/`processing` par restaurant | `restaurant_id` | DB (comptage `menu_imports` + plafond de jobs en attente), fail-closed | 429 HTML + `Retry-After` ; le fichier n'est pas attaché et aucun job n'est enfilé |
| Login gérant `POST /admin/login` — IP | 10 POST / 3 min / IP (inchangé) | `request.remote_ip` | cache, `:fail_closed` → 503 si store indisponible | 429 HTML + `Retry-After` (vue `rate_limited`) |
| Login gérant `POST /admin/login` — compte | 5 échecs / 15 min / email normalisé (minuscules, strip) | hash(email) | cache, `:fail_closed` → 503 si store indisponible | 429 générique **identique** à celui de l'IP (pas d'énumération de compte) ; les connexions réussies ne comptent pas et remettent le compteur à zéro ; un échec alimente les deux compteurs |
| Démo `POST /demo_requests` | 5 POST / 10 min / IP (inchangé) | `request.remote_ip` | cache, `:fail_open` | 303 + flash (inchangé) + `Retry-After` |
| Polling disponibilité `GET /r/:slug/t/:token/menu_availability` | 30 GET / 60 s / jeton de table | `table_token` (hash) | cache, `:fail_open` | 429 JSON + `Retry-After` (le polling normal est ≤ 12/min) |
| Page carte `GET /r/:slug/t/:token` | 60 GET / 60 s / IP | `request.remote_ip` | cache, `:fail_open` | 429 HTML + `Retry-After` |
| Espaces authentifiés (KDS transitions/tickets, panier staff, back-office admin) | 300 requêtes / 60 s / utilisateur connecté (Toutes méthodes confondues ; KDS transitions soumis à la même enveloppe) | `user_id` | cache, `:fail_open` | 429 HTML + `Retry-After` |

Précisions :

- **Comptage du login par compte** : seul `POST /admin/login` en échec incrémente le
  compteur compte ; un succès le remet à zéro. Le compteur IP continue de compter **tous**
  les POST (succès inclus) — comportement documenté dans `README.md` (le README actuel
  parle de « tentatives » : préciser).
- **Fenêtre fixe** : le comportement `rate_limit` Rails (fenêtre ancrée au premier POST) est
  conservé et documenté ; pas de passage en fenêtre glissante dans ce lot.
- **Import de carte** : la vérification s'exécute **avant** `MenuImportFileValidator.validate!`
  et avant l'attachement du fichier ; un refus ne crée ni `MenuImport` ni job, aucun quota
  vision n'est consommé. Le plafond de jobs en attente protège Solid Queue.
- **Flood panier invalide** : le compteur est incrémenté pour toute requête POST valide
  syntaxiquement sur l'endpoint, avant la validation du panier ; la règle 1/5 s/table
  inchangée s'applique aux commandes créées. Les tests existants 422-avant-429 dans la
  fenêtre de 5 s restent verts (le seuil de flood est à 20).

## 4. Fichiers impactés (prévisionnel)

- Nouveau : `app/services/rate_limit/policies.rb`, `app/services/rate_limit/...`
  (enforcement cache/DB, wrapper de store avec détection `nil`, réponse 429/503 + header),
  `app/controllers/concerns/rate_limit_responder.rb` (si nécessaire), cop
  `lib/rubocop/cop/bipcarte/rate_limit_policy.rb` + config, `config/locales/fr-FR.yml`
  (nouvelles clés `bipcarte.rate_limit.*`), `docs/architecture/rate-limiting.md`.
- Modifiés : `app/controllers/admin/sessions_controller.rb`,
  `app/controllers/demo_requests_controller.rb`,
  `app/controllers/admin/menu_imports_controller.rb`,
  `app/controllers/customer/menus_controller.rb`,
  `app/controllers/customer/orders_controller.rb`,
  `app/services/place_order.rb` (constantes → registre, header `Retry-After`),
  `app/controllers/admin/base_controller.rb` / `staff/base_controller.rb` /
  `kitchen/base_controller.rb` (enveloppe authentifiée), `README.md`, `QUALITE.md`.
- **Aucune migration** : l'étage critique réutilise `orders`, `order_events`,
  `menu_imports` existants ; les compteurs cache utilisent Solid Cache. (Si un compteur
  d'échecs de login en base s'avérait nécessaire, il ferait l'objet d'un ticket séparé.)

## 5. Matrice de tests de backpressure (bloquants pour chaque ticket)

Chaque politique livrée doit avoir :

1. **Seuil nominal** : N requêtes admises, la (N+1)e refusée avec le bon statut (429 JSON /
   429 HTML / 303+flash / 503), et **aucune écriture** au-delà du seuil (compte de lignes,
   aucun job enfilé pour l'import) ;
2. **`Retry-After`** présent sur tous les 429 et 503, entier ≥ 1, cohérent avec `within`
   (helper de test commun) ;
3. **Clé et isolation** : isolation par clé (table, restaurant, IP, email, utilisateur) ;
   expiration de fenêtre (voyage dans le temps ou `travel`) ;
4. **Panne de store** : stub du store renvoyant `nil` sur `increment` →
   `:fail_closed` : 503 sans authentification ni écriture ; `:fail_open` : requête
   traitée **et** log `rate_limit.store_unavailable` vérifié (capture `Rails.logger` /
   `ActiveSupport::Notifications`) ;
5. **Concurrence** (étage critique) : threads concurrents sur la rafale staff et sur le
   plafond d'import → pas de dépassement du seuil (même approche que
   `test/services/place_order_concurrency_test.rb`, vérification par `pg_locks`) ;
6. **Login** : un succès ne consomme pas le compteur compte (et le remet à zéro), un échec
   l'incrémente ; le compteur IP garde son comportement ; la réponse 429 est identique pour
   un email existant et un email inconnu ;
7. **Panier invalide** : les 20 premiers paniers invalides répondent 422 ; le 21e POST de la
   minute répond 429 avec `Retry-After` ; un rejeu idempotent reste 201 sans consommer le
   quota de commande ;
8. **Documentation/registre** : test vérifiant que le registre est la seule source des
   seuils utilisés par les contrôleurs/services, et que le cop échoue bien sur un
   `rate_limit` ou une constante de seuil hors registre (fixture RuboCop).

Tests existants à conserver verts (non-régression) : `order_rate_limit_test.rb`,
`place_order_staff_test.rb`, `demo_requests_test.rb`,
`admin/sessions_controller_test.rb`, `place_order_concurrency_test.rb`,
`place_order_test.rb`, `menu_import*`.

## 6. Découpage en tickets (pour Nora)

Un ticket = un périmètre livrable + testable, branche `feat/COM-<n>-<slug>` depuis
`origin/main`, PR + revue relecteur + CI verte avant merge. Dépendances strictes sur T1.

- **T1 — Socle harmonisé du rate limiting** (prérequis de T2–T5)
  - Registre `RateLimit::Policies` + services d'enforcement cache/DB + helper de réponse
    429/503 avec `Retry-After` + wrapper de store détectant `increment == nil` +
    journalisation structurée ; branchement des seuils existants (commande client, commande
    staff, login IP, démo) sans changer leur comportement, sauf ajout du `Retry-After`.
  - Cop `Bipcarte/RateLimitPolicy` + tests de police RuboCop.
  - Tests : helpers/registre, `Retry-After` sur les 4 surfaces existantes, non-régression de
    toute la matrice existante.
  - DoD : suite complète verte, rubocop/brakeman/bundler-audit/lint-views verts, SimpleCov
    sans baisse, doc d'architecture `docs/architecture/rate-limiting.md` créée.
- **T2 — Login admin durci** (dépend T1)
  - IP `:fail_closed` (503 si store indisponible) + compteur par compte 5 échecs/15 min,
    succès non compté et réinitialisant, 429 identique (anti-énumération), `Retry-After`.
  - Tests : §5 points 1–4, 6 ; panne de store simulée ; isolation IP vs compte.
- **T3 — Import de carte plafonné** (dépend T1)
  - 5 imports/h/restaurant + au plus 2 imports `pending`/`processing` ; refus avant
    attachement/enqueue ; 429 HTML + `Retry-After`.
  - Tests : §5 points 1–5, dont concurrence sur le plafond et vérification `NoMethod`/aucun
    job enfilé (`assert_no_enqueued_jobs`).
- **T4 — Surfaces lecture et espaces authentifiés** (dépend T1)
  - `menu_availability` 30/min/jeton de table ; page carte 60/min/IP ;
    enveloppe authentifiée 300/min/utilisateur (KDS, staff, back-office) ; cache
    `:fail_open` + log ; 429 avec `Retry-After` ; clés hachées dans les logs.
  - Tests : §5 points 1–4 ; vérifier que le polling normal (12/min) n'est jamais bloqué.
- **T5 — Anti-flood panier invalide + `Retry-After` commandes** (dépend T1)
  - Compteur 20 POST/60 s/table sur `POST /r/:slug/t/:token/orders` (cache `:fail_open`),
    sans casser 422-avant-429 ni l'idempotence ; `Retry-After` sur les 429 JSON client et
    staff.
  - Tests : §5 points 1–3, 7 ; non-régression concurrence et idempotence.
- **T6 — Documentation et arbitrage staff** (dépend T1, peut suivre T2–T5)
  - `docs/architecture/rate-limiting.md` (tableau complet des politiques, étages, politique
    de panne, contrat 429/503, observabilité) ;
  - `README.md` : phrase login corrigée (« les POST sont comptés, succès inclus ») + renvoi
    à la doc ; `QUALITE.md` §backpressure : seuils staff, démo, imports, surfaces de
    lecture ;
  - alignement du commentaire de `PlaceOrder` (cible 20 vs seuil 30) et décision board sur
    le plafond staff.

### Arbitrages tranchés par le board (15/12/2026)

1. **Staff** : plafond **global restaurant 30 commandes/min** retenu. Il **remplace** le
   « par session/table » de `MVP_SPEC.md` §Sécurité (à acter dans la doc au ticket T6).
2. **Panne de cache sur le login** : **refus en 503** (fail-closed) ; aucun passage
   silencieux. Le compteur IP et le compteur compte échouent tous deux en 503.
3. **Seuils des nouvelles surfaces** : import 5/h/restaurant + 2 jobs `pending`/`processing`,
   flood panier invalide 20 POST/60 s/table, `menu_availability` 30/min/jeton, page carte
   60/min/IP, surfaces authentifiées 300/min/utilisateur — **validés tels quels**.

## 7. Definition of Done globale

- Tous les tickets T1–T6 mergés, CI verte à chaque PR, main verte et déployable ;
- aucun `rate_limit` Rails ni seuil hors registre (cop bloquant) ;
- tous les 429/503 portent `Retry-After` et sont journalisés sans PII ;
- matrice de tests §5 complète et verte, concurrence relancée ≥ 3 fois ;
- `docs/architecture/rate-limiting.md` à jour + `README.md` / `QUALITE.md` alignés ;
- aucune régression sur les 5 suites de backpressure existantes ;
- hors scope respecté (point 7 i18n non traité, contrôle staging `remote_ip` non inclus).
