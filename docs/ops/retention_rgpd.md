# Rétention des données & RGPD — Bipcarte

> Référence : `MVP_SPEC.md` §9 (« aucune donnée personnelle au MVP ; logs de commandes conservés
> 30 jours ; pas de tracker tiers »), ticket COM-41 (M4-3), en cohérence avec COM-38 (AlertNotifier)
> et COM-39/COM-40 (sauvegardes Postgres).

## 1. Principe

Bipcarte ne stocke **aucune donnée personnelle structurée** sur une commande : ni nom, ni téléphone,
ni e-mail, ni compte client. L'identité d'une commande est son numéro journalier (`#001`, `#002`…),
remis à zéro chaque nuit. En revanche, la **note libre par plat** (≤ 140 caractères, F05) est une
saisie libre du client : elle peut contenir une PII par accident, voire une donnée de santé
(allergie). Elle est donc traitée comme une PII : supprimée avec la commande à 30 jours, et
**filtrée des logs** (`:note` dans `filter_parameters`, voir §4).

La purge RGPD est donc une **suppression physique** (pas d'anonymisation) des commandes de plus de
30 jours et de leurs dépendances, sans jamais toucher aux autres tables (restaurants, tables, carte,
comptes, imports).

## 2. Durées de conservation

| Donnée | Durée | Mécanisme |
|---|---|---|
| Commandes (`orders`), tours (`order_rounds`), lignes (`order_items`), événements de statut (`order_events`) | **30 jours** | `PurgeExpiredOrdersJob` quotidien (Solid Queue, 03:30 heure serveur, prod) + rake `ops:purge_expired_orders` |
| Restaurants en **essai self-service** (`restaurants.trial_ends_at` renseigné) et **toutes leurs données** (users, sessions, catégories, plats, groupes d'options, options, tables, commandes/tours/lignes/événements, imports, pièces jointes ActiveStorage) | **14 jours** (jusqu'à l'expiration de l'essai), puis suppression physique | `PurgeExpiredTrialRestaurantsJob` quotidien (Solid Queue, 03:45 heure serveur, prod) + rake `ops:purge_expired_trial_restaurants` ; suppression self-service `DELETE /admin/account` |
| Logs applicatifs Rails/Puma (`log/production.log`, stdout conteneur) | **14 jours** (paramétrable) | `config/ops/logrotate-bipcarte` (logs fichier) et rotation Docker json-file `max-size=20m`, `max-file=14` (logs stdout, `config/deploy.yml`) |
| Sauvegardes PostgreSQL (COM-39) | **7 quotidiennes + 4 hebdomadaires** | politique de sauvegarde COM-39 (hors périmètre de ce ticket, voir runbook sauvegardes) |
| Restaurants **hors essai** (`trial_ends_at` nil : seed `bipcarte`, pilotes), tables, carte (`categories`, `menu_items`, `options`), comptes (`users`, `sessions`), imports (`menu_imports`), photos actives (`active_storage_*`) | tant que le compte existe | non purgé par la purge 30 jours (données de configuration du restaurant, pas des logs de commande) ; supprimé par la purge d'essai expiré ou par le gérant lui-même |

**Cohérence avec les sauvegardes (COM-39)** : les sauvegardes étant conservées 7 jours (quotidiennes)
et 4 semaines (hebdomadaires), une commande purgée en base peut encore figurer dans une sauvegarde
antérieure pendant **jusqu'à 4 semaines**. C'est admis (la sauvegarde est un secours, pas un canal de
consultation) et borné par la rotation COM-39. Après restauration d'une sauvegarde, laisser le job
quotidien tourner : les commandes de plus de 30 jours restaurées sont re-purgées à la nuit suivante
(le job est idempotent). Ne jamais restaurer une sauvegarde pour consulter une vieille commande.

## 3. Le job de purge `PurgeExpiredOrdersJob`

Fichier : `app/jobs/purge_expired_orders_job.rb`. Récurrent en production via `config/recurring.yml`
(`purge_expired_orders`, `schedule: at 3:30am every day`, queue `default`, heure serveur).

- **Règle d'ancienneté** : supprime `orders` dont `ticket_date < 30.days.ago.to_date`. Le jour J-30
  et les 30 jours qui le suivent (31 dates au total) sont conservés. On s'appuie sur la date métier
  `ticket_date` (celle de la numérotation journalière, alignée sur `Date.current`), pas sur `created_at`.
- **Commandes actives** : la règle est l'ancienneté seule. Une commande restée `received`/`preparing`/
  `ready` au-delà de 30 jours est purgée comme les autres (aucune PII structurée, seule la note libre
  F05 est concernée et elle est supprimée avec la commande, aucune raison produit de les garder). Les
  commandes du jour et des 30 derniers jours ne sont jamais
  supprimées, ce qui **préserve la numérotation journalière** (`Order#assign_ticket_number` =
  max `ticket_number` du jour + 1) : le numéro suivant du jour courant ne bouge pas.
- **Cascade sans orphelin** : par lots de 500 (`in_batches`), dans une transaction par lot :
  `order_events` → `order_items` (via `order_rounds`) → `order_rounds` → `orders`. Les FK
  (`order_items → order_rounds → orders`, `order_events → orders`) garantissent l'absence de ligne
  orpheline même en cas d'échec au milieu d'un lot (rollback du lot).
- **Borne d'exécution** : `SET LOCAL statement_timeout = 15000` par lot (15 s) pour ne pas verrouiller
  la base pendant le service ; le `SELECT` des ids du lot et les `DELETE` s'exécutent dans la même
  transaction et sous ce timeout. Travail découpé en lots de 500 lignes.
- **Verrou anti-double-exécution** : `pg_try_advisory_lock(4105241000)` (verrou de session Postgres,
  clé propre au job). Si une autre exécution le détient, la purge est **ignorée sans erreur** et
  journalisée en `warn`. Le verrou est relâché en `ensure` (jamais de fuite). La requête de verrou
  est exécutée en `uncached` (le query cache ne doit pas mémoïser un `false`).
- **Idempotence** : ré-exécuter ne supprime rien de plus et ne lève pas. Le job renvoie les compteurs
  `{ orders:, order_events:, order_items:, order_rounds: }`.
- **Journalisation sans PII** : une ligne `info` par exécution, uniquement la date limite et les
  compteurs (`[PurgeExpiredOrdersJob] cutoff=… orders=… order_events=… order_items=… order_rounds=…`).
- **Échec** : retry ActiveJob borné (`retry_on StandardError, attempts: 3, wait: :polynomially_longer`),
  alerte critique via `AlertNotifier` (COM-38, contrat `AlertNotifier.notify(title:, body:, severity: :critical,
  source: "purge_expired_orders_job")` ; le corps contient `job=…`, `env=…`, classe et message d'erreur,
  sans PII) **uniquement à la dernière tentative** (une seule alerte par panne, pas une par retry ; une
  invocation directe hors ActiveJob comme la rake task alerte immédiatement), puis **re-raise** pour que
  Solid Queue marque l'exécution en échec. Un échec d'`AlertNotifier` est journalisé en `error` et ne
  masque jamais l'erreur d'origine.

### Exécution manuelle (purge demandée par le board, rattrapage)

```bash
# En local / staging / prod (wrapper idempotent du job, mêmes règles et même verrou)
bin/rails ops:purge_expired_orders
# Dans le conteneur Kamal de prod
bin/kamal app exec 'bin/rails ops:purge_expired_orders'
# Dans le conteneur Kamal de staging
bin/kamal app exec -d staging 'bin/rails ops:purge_expired_orders'
```

Sortie attendue : `[ops:purge_expired_orders] orders=N order_events=N order_items=N order_rounds=N`.
Une seconde exécution immédiate affiche `0 0 0 0`. Aucune suppression hors périmètre n'est possible
(le job ne cible que les 4 tables de commande).

## 3 bis. Essais self-service de 14 jours — expiration, purge et suppression (COM-130)

Les comptes d'essai créés librement via `/inscription` (COM-128) sont **temporaires** :
`restaurants.trial_ends_at` est fixé à l'inscription à `Time.current + 14 jours`.

- **Expiration** : dès que `trial_expired?` est vrai (`trial_ends_at` strictement passé), le
  restaurant n'a plus accès au back-office `/admin/*`, au KDS `/kitchen*` ni à `/staff` (page
  « Essai terminé », 403, sans écriture ni création de session ; la connexion est refusée de la
  même façon), et la carte/commande client `/r/*` répond **410 Gone** (page dédiée ou erreur JSON),
  sans aucune écriture en base. Un restaurant `trial_ends_at: nil` (seed `bipcarte`, pilotes)
  n'est jamais concerné.
- **Purge automatique** : `PurgeExpiredTrialRestaurantsJob`
  (`app/jobs/purge_expired_trial_restaurants_job.rb`), planifié en production via
  `config/recurring.yml` (`purge_expired_trial_restaurants`, `at 3:45am every day`, queue
  `default`). Il cible uniquement les restaurants dont `trial_ends_at < Time.current`, par lots
  (`find_each`), une transaction par restaurant (`RestaurantPurge`) ; un échec est journalisé sans
  PII par construction (id du restaurant + **classe** d'erreur uniquement ; jamais `error.message`,
  dont le contenu est arbitraire) et n'arrête pas la purge des suivants. Il
  supprime le restaurant, les comptes `users` et `sessions`, la carte (catégories, plats, groupes
  d'options, options), les tables, les commandes/tours/lignes/événements, les imports de carte et
  les pièces jointes ActiveStorage (photos, fichiers d'import) ; la purge physique des fichiers
  stockés (disque `:local`) est vérifiée par les tests, pas seulement les lignes
  `attachments`/`blobs`. Idempotent ; retourne
  `{ purged:, failed: }`. Exécution manuelle : `bin/rails ops:purge_expired_trial_restaurants`
  (sortie `[ops:purge_expired_trial_restaurants] purged=N failed=N`).
- **Suppression self-service** : depuis `/admin/account`, le gérant supprime définitivement son
  compte et les données de son restaurant (`DELETE /admin/account`) après saisie de son mot de
  passe actuel. La suppression est scopée sur `Current.restaurant` (aucun identifiant de
  restaurant dans l'URL), atomique (`RestaurantPurge`, mêmes dépendances que la purge), puis la
  session est fermée et le gérant redirigé vers la landing avec une notice. Mot de passe incorrect
  ⇒ 422, rien n'est supprimé, erreur affichée. CSRF actif. La confirmation du mot de passe est
  rate-limitée (politique `:admin_account_delete` : 5 tentatives / 15 min / utilisateur, 429 +
  `Retry-After`, store indisponible ⇒ 503, aucune suppression) ; une contrainte
  `restrict_with_error` (`ActiveRecord::RecordNotDestroyed`) ⇒ 422 + flash générique, jamais de
  500.

## 4. Logs applicatifs — rétention 14 jours

### Où vont les logs en production

- `config/environments/production.rb` : `ActiveSupport::TaggedLogging.logger(STDOUT)` → Rails écrit
  sur **stdout**. Dans les conteneurs Kamal, stdout est capté par le driver Docker **json-file** ;
  `bin/kamal logs` lit ces lignes.
- `config/deploy.yml` borne ce driver : `logging: driver: json-file, options: max-size=20m,
  max-file=14` (≤ 280 Mo par conteneur, rotation par taille ; à volume courant ≈ 14 jours). C'est
  l'équivalent « conteneur Kamal » de la rotation quotidienne pour les logs stdout.
- Si l'on repasse à des logs **fichier** (`log/production.log`, `log/puma*.log`, par ex. en désactivant
  le STDOUT ou en montant un volume hôte `/var/log/bipcarte:/rails/log`), la rotation est assurée par
  `config/ops/logrotate-bipcarte` : quotidienne, compression (`compress`/`delaycompress`), rétention
  `rotate 14` / `maxage 14` (paramétrable), `copytruncate` (le process Rails/Puma garde son
  descripteur ouvert, pas de signal à envoyer dans le conteneur), `dateext`, permissions 0640
  (répertoire `0750`, uid/gid 1000 `rails`).

### Action humaine — installation sur le VPS (logs fichier)

```bash
sudo install -d -m 0750 -o 1000 -g 1000 /var/log/bipcarte
sudo install -o root -g root -m 0644 config/ops/logrotate-bipcarte /etc/logrotate.d/bipcarte
sudo logrotate --debug /etc/logrotate.d/bipcarte   # vérification à blanc
sudo logrotate -f /etc/logrotate.d/bipcarte        # rotation de test
```

Le fichier `/etc/logrotate.d/bipcarte` doit rester `root:root 0644` (logrotate l'ignore s'il est
inscriptible par un autre utilisateur). Rétention paramétrable : éditer `rotate 14` / `maxage 14`.

### Vérification « pas de PII dans les logs »

- `RAILS_LOG_LEVEL=info` en production (`config/deploy.yml`, défaut `config/environments/production.rb`).
  **Ne jamais passer en `debug` en production** : à ce niveau, ActiveRecord journalise les bindings SQL
  (`subscribe_log_level :sql, :debug`), qui incluent les notes client (`order_items.note`) — c'est
  rappelé dans le commentaire de `config/environments/production.rb`.
- **Paramètres HTTP journalisés au niveau `info`** : Action Controller écrit la ligne
  `Parameters: {...}` (paramètres filtrés) à chaque requête. `POST /r/:slug/t/:token/orders` reçoit
  `items[].note` en JSON ; `:note` est donc dans `config/initializers/filter_parameter_logging.rb`
  (avec `passw`, `email`, `secret`, `token`, `_key`, `crypt`, `salt`, `certificate`, `otp`, `ssn`,
  `cvv`, `cvc`) : la note libre client apparaît en `[FILTERED]` et le token de table reste
  `[FILTERED]`. Test de non-régression : `test/requests/order_log_filtering_test.rb` (requête réelle
  avec note sentinelle, logger `INFO`, assertion sur la ligne `Parameters:`).
- Aucun `Rails.logger` applicatif n'écrit de note, de numéro de téléphone ou de contenu de commande :
  `MenuImportJob` journalise l'id d'import + classe/message d'erreur ; `PurgeExpiredOrdersJob`
  journalise des compteurs.
- Les requêtes SQL (donc `order_items.note`) ne sont pas journalisées au niveau `info`.
- Limite connue : les logs émis **avant** l'ajout du filtre `:note` ont pu contenir une note en clair ;
  la borne de rétention (14 fichiers × 20 Mo / rotation 14 jours) les élimine au plus tard 14 jours
  après le déploiement du correctif.
- **Logs de l'accessoire `db` (Postgres)** : Kamal 2 transmet la configuration `logging:` de premier
  niveau (`config/deploy.yml`, `config/deploy.staging.yml`) aux conteneurs d'accessoires lors de leur
  `docker run` (`Kamal::Commands::Accessory#run` inclut `config.logging_args`) — les logs Postgres
  héritent donc de `json-file`, `max-size=20m`, `max-file=14`. Un conteneur `db` créé **avant**
  l'ajout de ce bloc conserve l'ancienne configuration jusqu'à sa recréation (`bin/kamal accessory
  boot db` ou redéploiement) ; à vérifier avec `docker inspect` (cf. §6).
- Aucun tracker tiers, aucun cookie analytique dans l'application (cf. spec §9).

## 5. Sauvegardes (rappel COM-39)

| Sauvegarde | Fréquence | Rétention |
|---|---|---|
| Quotidienne | 1/jour | 7 jours glissants |
| Hebdomadaire | 1/semaine | 4 semaines |

Elles contiennent la base complète, y compris les commandes encore présentes au moment de la
sauvegarde. La cohérence RGPD est assurée par la **rotation** (rien de plus ancien que 4 semaines)
et par la **purge quotidienne** qui s'applique dès qu'une base restaurée est remise en service.
La procédure de sauvegarde/restauration, le chiffrement et l'alerte de fraîcheur sont décrits dans le
runbook [backup_restore.md](./backup_restore.md) (COM-40).

## 6. Actions humaines restantes

- [ ] Installer `/etc/logrotate.d/bipcarte` sur le VPS (section 4 ci-dessus) si des logs fichier sont utilisés.
- [ ] Vérifier côté VPS la configuration du driver Docker (`docker ps --format '{{.Names}}'` puis
      `docker inspect --format '{{json .HostConfig.LogConfig}}' <conteneur>`) après déploiement de
      `config/deploy.yml` : `json-file`, `max-size=20m`, `max-file=14` — pour le conteneur `web` **et**
      pour le conteneur `db` (recréer l'accessoire s'il précède le réglage).
- [ ] Confirmer la réception de l'alerte réelle « purge RGPD 30 jours en échec » sur le canal humain
      (`AlertNotifier`, COM-38) lors du test staging.

## 7. Vérification (tests)

- `test/jobs/purge_expired_orders_job_test.rb` : commande de 31 jours (+ event + tours + lignes)
  supprimée sans orphelin ; 29 jours conservée ; frontière 30 jours exclusive ; commandes du jour et
  actives conservées ; commande ancienne encore active purgée ; autres modèles et autre restaurant
  intacts ; numérotation du jour préservée ; idempotence ; verrou consultatif (seconde purge
  concurrente ignorée, verrou relâché) ; alerte + re-raise ; échec d'`AlertNotifier` non masquant ;
  retries bornés puis re-raise (une seule alerte, à la dernière tentative, aucun retry enfilé après) ;
  purge multi-lots (501 commandes) et addition des compteurs ; rollback d'un lot en échec après
  suppression des enfants (aucun orphelin) ; frontière de fuseau 23:59/00:01 ; planification
  `config/recurring.yml`.
- `test/requests/order_log_filtering_test.rb` : la note client sentinelle n'apparaît pas en clair dans
  la ligne `Parameters:` des logs au niveau `info` (token toujours `[FILTERED]`), et `filter_parameters`
  filtre `note` dans une structure JSON imbriquée `items[]`.
- `test/tasks/ops_purge_expired_orders_rake_task_test.rb` : rake task idempotente + compteurs.
