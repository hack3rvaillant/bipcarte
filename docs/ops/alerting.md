# Alerting technique — Bipcarte (COM-42)

Supervision transverse de Bipcarte en complément de l'uptime
([uptime.md](./uptime.md)), de la sauvegarde ([backup_restore.md](./backup_restore.md))
et de la purge RGPD ([retention_rgpd.md](./retention_rgpd.md)). Toutes les
alertes passent par le canal unique et gratuit de COM-38, `AlertNotifier`
(webhook `OPS_ALERT_WEBHOOK_URL`, sinon email `OPS_ALERT_EMAIL`, sinon no-op
silencieux), sauf les pings healthchecks.io du déploiement.

```
jobs Solid Queue (FailedExecution) ─► RecurringJobFailureAlertJob ─┐
logs Rails (production.log)       ─► Http5xxSpikeAlertJob          ├─► AlertNotifier ─► webhook / email
occupation disque (df -P)         ─► DiskSpaceAlertJob             ┘
bin/kamal deploy ─► hooks pre-deploy/post-deploy ─► bin/ops/deploy_alert ─► healthchecks.io (start/success)
                 └─ en cas d'échec : bin/ops/deploy_alert fail/run ─► ping /fail + AlertNotifier (alerte immédiate)
```

Aucune dépendance payante, aucun secret commité, aucune PII dans les alertes :
les corps d'alerte ne contiennent que des compteurs, classes de jobs, montages,
seuils et horodatages (jamais de message d'erreur, d'argument de job, de route,
d'IP ni de token de table).

## 1. Tableau des alertes

| Alerte | Détection | Seuil (env, défaut) | Fréquence | Destination | Remédiation |
|---|---|---|---|---|---|
| Site down (`/up` ≠ 200) | healthchecks.io externe + sonde VPS `bin/ops/uptime_check` (COM-38) | 2 min sans ping / HTTP ≠ 200, timeout 10 s | 1 min (prod), 5 min (staging) | healthchecks.io → canal humain ; ping `OPS_UPTIME_PING_URL` | [uptime.md](./uptime.md) §5 |
| Sauvegarde manquante / > 24 h | `BackupFreshnessCheckJob` (COM-40) | `BACKUP_MAX_AGE_HOURS=24`, `BACKUP_MIN_BYTES=1024`, checksum `.sha256` | toutes les heures (minute 7) | `AlertNotifier` (`source=backup`) | [backup_restore.md](./backup_restore.md) |
| Job Solid Queue en échec | `RecurringJobFailureAlertJob` lit `SolidQueue::FailedExecution`, regroupe par classe de job | 1 exécution en échec ; 1 alerte par job / `OPS_RECURRING_JOB_COOLDOWN_HOURS=24` h | toutes les 15 min | `AlertNotifier` (`source=recurring_job_failure`, critical) | §5.1 |
| Pic d'erreurs 5xx | `Http5xxSpikeAlertJob` + `Ops::Http5xxLogParser` sur les lignes `Completed <status>` de `OPS_RAILS_LOG_PATH` | `OPS_5XX_ALERT_COUNT=20` 5xx **ou** (`OPS_5XX_ALERT_PERCENT=5` % avec au moins `OPS_5XX_MIN_REQUESTS=20` requêtes) sur `OPS_5XX_WINDOW_MINUTES=5` min | toutes les 5 min | `AlertNotifier` (`source=http_5xx_spike`, critical) ; cooldown `OPS_5XX_COOLDOWN_MINUTES=30` | §5.2 |
| Disque plein | `DiskSpaceAlertJob` + `Ops::DiskUsageProbe` (`df -P`) sur `/` et `$BACKUP_DIR` | `OPS_DISK_WARN_PERCENT=85` % (>85, warning) ; `OPS_DISK_CRITICAL_PERCENT=95` % (>95, critical) | chaque jour à 4 h (`at 4am every day`) | `AlertNotifier` (`source=disk`) ; cooldown par montage et sévérité `OPS_DISK_COOLDOWN_HOURS=24` | §5.3 |
| Échec déploiement Kamal | hooks `.kamal/hooks/pre-deploy` (`start`) et `post-deploy` (`success`) → `bin/ops/deploy_alert` ; échec immédiat via `bin/ops/deploy_alert run -- bin/kamal deploy …` ou `fail` | ping succès attendu avant la fin de la grâce healthchecks.io ; `run` alerte au premier code retour ≠ 0 | à chaque déploiement | healthchecks.io (check « déploiement ») + `AlertNotifier` (`source=deploy_alert`, critical) en échec | §5.4 |
| Purge RGPD 30 j en échec | `PurgeExpiredOrdersJob` (COM-41) : alerte à la dernière tentative (3 échecs) | 3 tentatives Solid Queue | quotidien 3 h 30 | `AlertNotifier` (`source=purge_expired_orders_job`, critical) | [retention_rgpd.md](./retention_rgpd.md) |

Les jobs d'alerting sont déclarés dans `config/recurring.yml` (Solid Queue,
production) : `recurring_job_failure_alert`, `http_5xx_spike_alert`,
`disk_space_alert`. Chacun prend un verrou consultatif PostgreSQL
(`pg_try_advisory_lock`) : deux exécutions concurrentes ne peuvent pas doubler
l'alerte, le verrou est toujours relâché. Un échec d'`AlertNotifier` ou de la
sonde ne fait jamais planter le job (log warn/error de la classe d'erreur
uniquement).

## 2. Anti-spam, déduplication, fenêtres

| Mécanisme | Implémentation | Effet |
|---|---|---|
| Cooldown 5xx | `Rails.cache` clé `ops:http_5xx_spike_alert:cooldown`, TTL `OPS_5XX_COOLDOWN_MINUTES` (30 min) | au plus une alerte 5xx par 30 min, même si le pic persiste ; cooldown posé **seulement** si l'alerte est partie (`AlertNotifier.notify` → `true`) |
| Déduplication jobs | clé `ops:recurring_job_failure_alert:treated:<id>` par `FailedExecution`, TTL 7 jours | une même exécution en échec n'est jamais signalée deux fois ; marquée **seulement** si l'alerte est partie |
| Cooldown jobs | clé `ops:recurring_job_failure_alert:cooldown:<ClassName>`, TTL `OPS_RECURRING_JOB_COOLDOWN_HOURS` (24 h) | une seule alerte par classe de job et par 24 h ; si le job échoue encore après 24 h, l'alerte repart ; posé seulement si l'alerte est partie |
| Cooldown disque | clé `ops:disk_space_alert:<severity>:<montage>`, TTL `OPS_DISK_COOLDOWN_HOURS` (24 h) | une alerte par montage et par niveau ; une aggravation warning → critical alerte à nouveau ; posé seulement si l'alerte est partie |
| Fenêtre 5xx | `OPS_5XX_WINDOW_MINUTES` (5 min), lecture bornée aux `OPS_5XX_LOG_TAIL_BYTES` (2 Mo) derniers octets du log | pas de double comptage d'une fenêtre déjà alertée |
| Anti-double-exécution | `pg_try_advisory_lock` par job | une exécution concurrente sort immédiatement |
| Échec d'alerting | `AlertNotifier.notify` ne lève jamais : il retourne `false` (pas de canal, webhook 5xx, timeout, URL invalide) ; les jobs absorbent aussi les exceptions éventuelles (`rescue StandardError`, log de la classe seule) | l'alerte ne casse jamais un job ni une requête ; si l'envoi échoue, ni l'exécution n'est marquée traitée ni le cooldown n'est posé : l'alerte est retentée à la passe suivante |

En production, `Rails.cache` est Solid Cache (base `_cache`), donc les clés de
cooldown persistent entre redémarrages et entre conteneurs. En test,
`memory_store` est vidé avant chaque test.

## 3. Variables d'environnement

Toutes viennent de l'environnement (jamais commitées). Les variables
`OPS_ALERT_*` et `SMTP_*` sont déjà listées dans `config/deploy.yml` et
`config/deploy.staging.yml` (`env.secret`) et documentées dans
[uptime.md](./uptime.md).

| Variable | Défaut | Rôle |
|---|---|---|
| `OPS_RAILS_LOG_PATH` | `log/<env>.log` (job) / `log/production.log` (journal) | chemin du journal Rails parsé par `Http5xxSpikeAlertJob` |
| `OPS_RAILS_LOG_TO_FILE` | absent (désactivé) | `true` = dupliquer les logs Rails vers `OPS_RAILS_LOG_PATH` en plus de STDOUT (`ActiveSupport::BroadcastLogger`) |
| `OPS_5XX_WINDOW_MINUTES` | `5` | fenêtre glissante analysée |
| `OPS_5XX_ALERT_COUNT` | `20` | seuil volume : alerte si 5xx > seuil |
| `OPS_5XX_ALERT_PERCENT` | `5` | seuil taux : alerte si 5xx > seuil % des requêtes terminées |
| `OPS_5XX_MIN_REQUESTS` | `20` | nombre minimal de requêtes sur la fenêtre pour activer le seuil en % |
| `OPS_5XX_COOLDOWN_MINUTES` | `30` | cooldown anti-spam du pic 5xx |
| `OPS_5XX_LOG_TAIL_BYTES` | `2000000` | taille max lue en fin de journal |
| `OPS_DISK_WARN_PERCENT` | `85` | seuil warning d'occupation disque (strictement supérieur) |
| `OPS_DISK_CRITICAL_PERCENT` | `95` | seuil critical d'occupation disque (strictement supérieur) |
| `OPS_DISK_COOLDOWN_HOURS` | `24` | cooldown par montage et sévérité |
| `OPS_RECURRING_JOB_COOLDOWN_HOURS` | `24` | cooldown par classe de job en échec |
| `BACKUP_DIR` | — | déjà utilisé par COM-40 ; s'il est défini, `DiskSpaceAlertJob` sonde aussi ce montage |
| `OPS_DEPLOY_PING_URL` | absent | URL de ping healthchecks.io du check « déploiement » (secret, jamais affichée) |
| `OPS_DEPLOY_ENV` | `KAMAL_DESTINATION` ou `production` | libellé d'environnement dans l'alerte de déploiement |

## 4. Mise en place — actions humaines / board (une fois)

1. **Check healthchecks.io « déploiement »** : créer un check *job* nommé
   `bipcarte-deploy` (période 1 jour ou manuel, grâce 30 min) et récupérer son
   URL de ping `https://hc-ping.com/<uuid>`. Le hook `pre-deploy` ping `/start`,
   le hook `post-deploy` ping l'URL de succès : si le succès n'arrive pas dans
   la grâce (déploiement échoué ou bloqué), healthchecks.io alerte. Pour une
   alerte immédiate en cas d'échec, déployer via
   `bin/ops/deploy_alert run -- bin/kamal deploy -d staging` (le script ping
   `/fail` et envoie en plus une alerte critique à `AlertNotifier`).
2. **Renseigner les variables** dans `.kamal/secrets` (prod) et
   `.kamal/secrets-common` / `.kamal/secrets.staging` (staging) — fichiers
   ignorés par git :
   ```bash
   OPS_DEPLOY_PING_URL=${OPS_DEPLOY_PING_URL:-}
   ```
   Les hooks Kamal héritent automatiquement des secrets (Kamal les passe en
   environnement des hooks `pre-deploy` / `post-deploy`). Les variables
   applicatives `OPS_DISK_*`, `OPS_5XX_*`, `OPS_RAILS_LOG_PATH` se posent soit
   dans l'environnement du conteneur, soit via `env.secret` de
   `config/deploy.yml` / `config/deploy.staging.yml` (même méthode que COM-38).
3. **Activer le journal fichier pour les 5xx** (recommandé) : en production
   Rails journalise sur STDOUT (driver Docker json-file, COM-41). Pour que
   `Http5xxSpikeAlertJob` ait un fichier à parser :
   - sur le VPS, créer le répertoire hôte accessible au conteneur (uid 1000) :
     `sudo install -d -m 0750 -o 1000 -g 1000 /var/log/bipcarte` ;
   - monter ce répertoire dans `config/deploy.yml` (`volumes:`) et
     `config/deploy.staging.yml` :
     `/var/log/bipcarte:/rails/log` (la rotation 14 jours de
     `config/ops/logrotate-bipcarte` s'applique alors à
     `/var/log/bipcarte/production.log`) ;
   - positionner dans `env.clear` de `config/deploy.yml` :
     `OPS_RAILS_LOG_TO_FILE: "true"` et
     `OPS_RAILS_LOG_PATH: /rails/log/production.log` ;
   - redéployer, vérifier que le fichier se remplit et que
     `tail -n 5 /var/log/bipcarte/production.log` montre des lignes
     `Completed 200 OK`.
   > **Attention — no-op par défaut en production.** Tant que
   > `OPS_RAILS_LOG_TO_FILE=true` n'est pas posé et que `OPS_RAILS_LOG_PATH`
   > ne pointe pas vers un fichier existant (volume monté ci-dessous),
   > `Http5xxSpikeAlertJob` est un **no-op silencieux** (log info « journal
   > introuvable », aucune alerte) : il ne casse rien mais ne surveille rien.
   > C'est une action humaine à faire au déploiement.
   En développement/test, le chemin est déjà `log/development.log` /
   `log/test.log` (ou `OPS_RAILS_LOG_PATH`).
4. **Vérifier l'environnement du conteneur** (sans afficher les valeurs) :
   ```bash
   ./bin/kamal app exec -d staging 'bin/rails runner %q{puts %w[OPS_RAILS_LOG_PATH OPS_RAILS_LOG_TO_FILE OPS_DISK_WARN_PERCENT OPS_5XX_ALERT_COUNT BACKUP_DIR].map { |k| "#{k}=#{ENV[k].to_s.empty? ? "ABSENT" : "PRESENT"}" }}'
   ```
5. **Tester le canal** (section 6) et confirmer la réception côté canal humain.

## 5. Que faire à la réception d'une alerte (escalade)

Qui reçoit : le canal humain configuré pour healthchecks.io et
`AlertNotifier` (Telegram/email du board/exploitant). Tant que le board n'a pas
désigné d'astreinte nominative, le board (Camille/Théo) accuse réception dans
le ticket d'incident et pilote. Toute alerte `critical` est traitée en priorité
sur les `warning`.

### 5.1 Job Solid Queue en échec (`source=recurring_job_failure`)

Corps : `job=<Classe> échecs=<n> [tache=<clé>] dernier=<date ISO>`. Aucun
message d'erreur ni PII n'y figure.

1. Lire l'erreur côté VPS : `./bin/kamal app exec 'bin/rails runner %q{SolidQueue::FailedExecution.includes(:job).last(5).each { |f| puts [f.job.class_name, f.error.dig("error_class_name") rescue f.exception_class].inspect }}'`
   ou `./bin/rails solid_queue:status`.
2. Consulter les logs Rails : `./bin/kamal app logs -n 200 | grep -i -A5 <Classe>`.
3. Corriger la cause (bug, données, migration manquée), puis relancer via
   `SolidQueue::FailedExecution.retry_all(...)` / `solid_queue:retry` ou
   `bin/rails runner 'PurgeExpiredOrdersJob.perform_now'` pour un job ciblé.
4. Vérifier que l'exécution suivante passe ; l'alerte ne repartira qu'après le
   cooldown 24 h si de nouveaux échecs apparaissent.

### 5.2 Pic d'erreurs 5xx (`source=http_5xx_spike`)

Corps : `5xx=<n> requêtes=<total> (<pct> %) fenêtre=<min> min`.

1. Confirmer le pic : `curl -sS -o /dev/null -w "%{http_code} %{time_total}s\n" --max-time 10 https://bipcarte.fr/up`
   puis `./bin/kamal app logs -n 300 | grep -E "Completed 5.." | tail -50`.
2. Identifier la route/exception dans les logs VPS (jamais dans l'alerte : pas
   de PII) et la cause probable : PostgreSQL indisponible, migration, disque
   plein (voir 5.3), régression après déploiement (voir 5.4) ou saturation.
3. Si la régression suit un déploiement : `./bin/kamal rollback <version> -d staging`
   (puis prod) ; sinon corriger la cause ou purger la charge.
4. Vérifier le retour à la normale (plus de `Completed 5..` sur 5 min) et que
   `/up` répond 200.

### 5.3 Disque plein (`source=disk`)

Corps : `montage=<chemin> utilisation=<n> % seuils=<warn>/<critical> %`.

1. Sur le VPS : `ssh root@187.124.40.70 'df -h; docker system df; du -sh /srv/bipcarte-backups/* 2>/dev/null | sort -h | tail'`.
2. Libérer en priorité : anciennes images/conteneurs Docker
   (`docker system prune -af` **après** vérification qu'aucun rollback
   immédiat n'en a besoin), logs applicatifs volumineux (rotation 14 j,
   [retention_rgpd.md](./retention_rgpd.md)), sauvegardes au-delà de la
   rétention 7 j / 4 semaines (ne jamais supprimer la dernière sauvegarde
   vérifiée).
3. Si le volume de sauvegardes est plein : vérifier le cron `bin/ops/pg_backup`
   et la rotation ([backup_restore.md](./backup_restore.md)).
4. Si le problème revient : agrandir le volume ou alerter le board (dépense /
   action VPS).

### 5.4 Échec de déploiement Kamal

1. La sortie de `bin/kamal deploy` (ou `bin/ops/deploy_alert run -- …`) affiche
   l'étape en échec ; vérifier `./bin/kamal app details` et
   `./bin/kamal app logs -n 200`.
2. Un déploiement échoué ne remplace pas la version en cours : vérifier que
   `/up` répond 200 (`curl … https://bipcarte.fr/up`) et, sinon, redémarrer /
   revenir à la version précédente (`./bin/kamal rollback <version>`).
3. Corriger la cause (build, secrets manquants, migration, healthcheck) puis
   redéployer ; le hook `post-deploy` repingera healthchecks.io en succès.

## 6. Tests et preuves

### Tâche rake `ops:test_alert`

Envoie une alerte de test (severity `warning`, `source=ops:test_alert`) sur le
canal configuré, sans afficher l'URL ni le token :

```bash
bin/rails ops:test_alert
# attendu : [ops:test_alert] envoyee=oui   (ou non si aucun canal configuré)
```

Test de bout en bout avec un serveur HTTP local (aucun réseau externe, aucun
secret réel) :

```bash
# terminal 1 — récepteur local qui affiche le corps reçu
ruby -rsocket -e 's=TCPServer.new("127.0.0.1",9292); loop{c=s.accept; h={}; l=c.gets; while l && l!="\r\n"; k,v=l.split(": ",2); h[k.downcase]=v.to_s.strip; l=c.gets; end; b=c.read(h["content-length"].to_i); puts b; c.write("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK"); c.close}'

# terminal 2 — alerte de test
OPS_ALERT_WEBHOOK_URL=http://127.0.0.1:9292/alert bin/rails ops:test_alert
# attendu terminal 1 : {"text":"[WARNING] Test alerte Bipcarte\nValidation manuelle du canal ops (ops:test_alert)\nservice=bipcarte env=development source=ops:test_alert time=..."}
# attendu terminal 2 : [ops:test_alert] envoyee=oui
```

Pour un envoi réel vers le canal du board (staging), voir [uptime.md](./uptime.md)
§1.5 (commande `kamal app exec … AlertNotifier.notify`). Preuve d'un envoi
local (sortie réelle, sans secret) :

```text
# récepteur local 127.0.0.1 (URL OPS_ALERT_WEBHOOK_URL=http://127.0.0.1:<port>/alert)
POST /alert (JSON)
{"text":"[WARNING] Test alerte Bipcarte\nValidation manuelle du canal ops (ops:test_alert)\nservice=bipcarte env=development source=ops:test_alert time=2026-12-15T00:07:03Z"}
# sortie de bin/rails ops:test_alert (exit=0)
[ops:test_alert] envoyee=oui
```

### Poste de test des scripts VPS/hook

```bash
# sonde disque réelle (lecture seule)
bin/rails runner 'puts Ops::DiskUsageProbe.new.usage("/")'
# script de hook Kamal, sans réseau (aucun ping) :
OPS_DEPLOY_PING_URL= ruby bin/ops/deploy_alert success   # => aucun canal, exit 0
# simulation d'échec de déploiement avec alerte webhook locale :
OPS_DEPLOY_ENV=staging bin/ops/deploy_alert fail "test manuel de la chaîne"
```

### Suite automatisée

```bash
bin/rails test test/services/ops/ test/jobs/http_5xx_spike_alert_job_test.rb \
  test/jobs/disk_space_alert_job_test.rb test/jobs/recurring_job_failure_alert_job_test.rb \
  test/tasks/ops_test_alert_rake_task_test.rb test/ops/deploy_alert_test.rb \
  test/ops/alerting_config_test.rb
bin/rails test
bin/rubocop
bin/brakeman
bin/bundler-audit
```

### Definition of Done — points de contrôle

- Tableau des alertes ci-dessus complet ; jobs récurrents planifiés dans
  `config/recurring.yml` ; hooks Kamal `pre-deploy` / `post-deploy` exécutables.
- `docs/ops/alerting.md` + `ops:test_alert` livrés ; actions board listées en
  §4 (compte healthchecks.io + check déploiement, variables d'env, accès VPS
  pour le volume de logs).
- Aucun secret commité :
  `git grep -nE '(hc-ping\.com/[0-9a-f-]{8,}|api\.telegram\.org/bot[0-9])'` ne
  retourne que des exemples `<uuid>`.
- Aucune PII dans les alertes (compteurs/classes/montages uniquement).
