# Sauvegarde et restauration PostgreSQL — Bipcarte (COM-40)

Procédure de sauvegarde quotidienne chiffrée de PostgreSQL (production et
staging), de rétention, de surveillance de fraîcheur et de restauration.

```
VPS cron (02:30 UTC) ─► bin/ops/pg_backup production|staging
                          ├─ pg_dump (port loopback 5434 prod / 5433 staging)
                          ├─ gzip → vérif gzip -t + taille mini
                          ├─ openssl AES-256 (clé BACKUP_ENCRYPTION_KEY)
                          └─ /srv/bipcarte-backups/<env>/daily|weekly/*.sql.gz.enc + .sha256
App Rails (Solid Queue, toutes les heures) ─► BackupFreshnessCheckJob
                          ├─ lit /rails/backups/<env>/daily (volume hôte monté en ro)
                          └─ alerte AlertNotifier si absent / > 24 h / taille anormale / checksum KO
Restauration ─► bin/ops/pg_restore <fichier> <base_cible> --confirm <base_cible> [--recreate]
```

## 1. Fréquence, emplacement et rétention

| Élément | Valeur |
|---|---|
| Fréquence | quotidienne, **02:30 UTC** (prod) et **02:45 UTC** (staging), cron système du VPS |
| Emplacement hôte | `/srv/bipcarte-backups/<production\|staging>/daily/` et `.../weekly/` |
| Nommage | `<base>-YYYYMMDD-HHMMSS.sql.gz.enc` + `.sha256` (ex. `bipcarte_production-20261214-023000.sql.gz.enc`) |
| Chiffrement | `openssl enc -aes-256-cbc -pbkdf2 -salt` (clé `BACKUP_ENCRYPTION_KEY`, jamais dans le dépôt) |
| Compression | `gzip` (le dump est testé avec `gzip -t` avant chiffrement) |
| Rétention | **7 sauvegardes quotidiennes** + **4 hebdomadaires** (copie du dimanche UTC ou du 1er du mois) |
| Permissions | `umask 077` : répertoires `700`, fichiers `600`, propriétaire uid 1000 (`1000:1000`), volume monté en lecture seule (ro) côté conteneur ; aucun dump en clair conservé |
| Surveillance | job Solid Queue `BackupFreshnessCheckJob` toutes les heures (`config/recurring.yml`), alerte via `AlertNotifier` |

Rejouer `pg_backup` le même jour remplace la sauvegarde du jour (idempotent,
pas de doublon).

## 2. Actions humaines / board (à faire une fois sur le VPS)

1. **Créer le volume de sauvegardes hors conteneur** :
   ```bash
   sudo install -d -m 0700 -o root -g root /srv/bipcarte-backups/production/daily \
     /srv/bipcarte-backups/production/weekly \
     /srv/bipcarte-backups/staging/daily /srv/bipcarte-backups/staging/weekly
   ```
   **Le conteneur web tourne en uid 1000 (`rails`)** : le volume est monté en
   lecture seule pour `BackupFreshnessCheckJob`, qui doit pouvoir lister le
   répertoire et lire le `.sha256`. Avec des répertoires `700 root`, le job
   alerte « Répertoire introuvable » alors que la sauvegarde existe. Vérifier
   d'abord si l'uid 1000 est déjà pris (cas standard du premier compte admin
   Ubuntu cloud) :
   ```bash
   getent passwd 1000   # sortie vide → uid libre ; sinon compte existant
   ```
   - **Uid libre** : créer un utilisateur technique dédié puis lui donner le
     volume :
     ```bash
     sudo useradd -u 1000 -M -d /nonexistent -s /usr/sbin/nologin bipcarte-backup
     sudo chown -R 1000:1000 /srv/bipcarte-backups
     ```
   - **Uid 1000 déjà pris** : ne pas lancer `useradd` (il échouerait) ; donner
     directement le volume au uid 1000 existant :
     ```bash
     sudo chown -R 1000:1000 /srv/bipcarte-backups
     ```
   Contrôler ensuite que l'uid 1000 voit bien les sauvegardes :
   ```bash
   sudo setpriv --reuid=1000 --regid=1000 --clear-groups ls -l /srv/bipcarte-backups/staging/daily
   ```
2. **Générer la clé de chiffrement** (jamais commitée, jamais dans un ticket) et
   la poser dans `/etc/bipcarte/backup.env` (lisible uniquement par root) :
   ```bash
   sudo install -d -m 0700 /etc/bipcarte
   openssl rand -base64 48 | sudo tee /etc/bipcarte/backup.env >/dev/null
   sudo sed -i '1s/^/BACKUP_ENCRYPTION_KEY=/' /etc/bipcarte/backup.env
   sudo chmod 0600 /etc/bipcarte/backup.env
   ```
   Conserver une copie de la clé **hors du VPS** (gestionnaire de mots de
   passe / coffre du board) : sans elle, aucune sauvegarde n'est restaurable.
   Compléter le fichier avec les variables de connexion (section 3).
3. **Installer les scripts** sur le VPS :
   ```bash
   sudo install -d -m 0755 /opt/bipcarte-ops/bin/ops
   sudo install -m 0755 bin/ops/pg_backup bin/ops/pg_restore /opt/bipcarte-ops/bin/ops/
   ```
   `pg_dump`, `psql`, `dropdb`, `createdb` (client PostgreSQL 16) et `curl`
   doivent être installés sur l'hôte (`apt-get install -y postgresql-client curl`).
4. **Installer le cron** (exécution des scripts en uid 1000 pour que les
   fichiers produits restent lisibles par le conteneur `rails`, cf. §2.1) :
   ```cron
   SHELL=/bin/bash
   PATH=/usr/local/bin:/usr/bin:/bin
   # 30 2 * * * root set -a; . /etc/bipcarte/backup.env; set +a; PGHOST=127.0.0.1 PGPORT=5434 PGUSER=bipcarte setpriv --reuid=1000 --regid=1000 --clear-groups /opt/bipcarte-ops/bin/ops/pg_backup production bipcarte_production >> /var/log/bipcarte-backup.log 2>&1
   45 2 * * * root set -a; . /etc/bipcarte/backup.env; set +a; PGHOST=127.0.0.1 PGPORT=5433 PGUSER=bipcarte setpriv --reuid=1000 --regid=1000 --clear-groups /opt/bipcarte-ops/bin/ops/pg_backup staging bipcarte_staging >> /var/log/bipcarte-backup.log 2>&1
   ```
   La ligne `production` est **commentée** dans le bloc ci-dessus : elle ne
   s'active qu'au déploiement de la prod (le port 5434 n'écoute pas avant).
   Avec : `sudo install -m 0600 /dev/null /etc/cron.d/bipcarte-backup`, y coller
   les 4 lignes telles quelles, `sudo touch /var/log/bipcarte-backup.log && sudo chmod 0600
   /var/log/bipcarte-backup.log`, puis `sudo systemctl restart cron`.
   Ligne de log attendue dans `/var/log/bipcarte-backup.log` après le run
   (sortie de `bin/ops/pg_backup`, préfixée par l'horodatage UTC) :
   `2026-12-15T02:45:01Z OK sauvegarde bipcarte_staging (staging) terminée`
   (et côté Rails, `BackupFreshnessCheckJob: sauvegarde OK (<fichier>, <âge> h, <octets> octets)`).
   Les ports 5434 (prod) et 5433 (staging) sont ceux exposés en loopback par
   les accessoires Kamal `db` (`config/deploy*.yml`).
5. **Brancher la surveillance dans l'application** : monter le volume hôte en
   lecture seule dans le conteneur (déjà dans `config/deploy.yml` et
   `config/deploy.staging.yml`) et vérifier `BACKUP_DIR=/rails/backups` +
   `BACKUP_ENV=production|staging` (déjà en `env.clear`). Le job
   `BackupFreshnessCheckJob` tourne chaque heure en production via
   `config/recurring.yml` (`SOLID_QUEUE_IN_PUMA=true`).
6. **Fournir le canal d'alerte** : `OPS_ALERT_WEBHOOK_URL` (ou SMTP) pour les
   alertes de rafraîchissement (déjà requis par COM-38, voir `uptime.md`), et
   optionnellement `BACKUP_PING_URL` (URL de ping healthchecks.io dédiée au
   cron de sauvegarde) dans `/etc/bipcarte/backup.env`.
   Limite : le script `pg_backup` exécuté par le cron n'alerte que par
   `OPS_ALERT_WEBHOOK_URL` et les pings `BACKUP_PING_URL` ; `OPS_ALERT_EMAIL`
   n'est utilisé que par l'application (`AlertNotifier`). Si seul SMTP est
   configuré, les échecs du cron restent dans `/var/log/bipcarte-backup.log`
   et ne sont signalés que par l'alerte de fraîcheur (`BackupFreshnessCheckJob`,
   qui passe par `AlertNotifier`) au plus tard une heure après. Configurer un
   webhook (ou healthchecks.io) si une alerte immédiate est requise.
7. **Choisir le stockage externe** (hors VPS) : copier périodiquement
   `/srv/bipcarte-backups` vers un stockage hors site (S3-compatible, rsync
   vers un autre serveur, ou disque chiffré). Non automatisé au MVP : action
   board à trancher avant la mise en production pilote.
8. **Faire valider le test de restauration** (section 6) sur staging après
   installation.

## 3. Variables d'environnement

| Variable | Où | Rôle |
|---|---|---|
| `BACKUP_ENCRYPTION_KEY` | `/etc/bipcarte/backup.env` (VPS) | clé AES-256 obligatoire ; `pg_backup` refuse de produire un backup en clair sans elle |
| `BACKUP_DIR` | cron / `.kamal/secrets` ou `env.clear` | racine des sauvegardes (`/srv/bipcarte-backups` sur l'hôte, `/rails/backups` dans le conteneur) |
| `BACKUP_ENV` | application | environnement contrôlé par le job (`production` par défaut) |
| `BACKUP_MAX_AGE_HOURS` | application | âge maximal toléré de la dernière sauvegarde (défaut 24) |
| `BACKUP_MIN_BYTES` | cron + application | taille minimale du dump compressé (défaut 1024) ; une sauvegarde plus petite est considérée anormale |
| `BACKUP_DAILY_KEEP` / `BACKUP_WEEKLY_KEEP` | cron | quotas de rétention (défaut 7 / 4) |
| `PGHOST` / `PGPORT` / `PGUSER` / `PGPASSWORD` | `/etc/bipcarte/backup.env` | connexion PostgreSQL (`127.0.0.1:5434` prod, `127.0.0.1:5433` staging, utilisateur `bipcarte`) |
| `BACKUP_DOCKER_CONTAINER` | cron (option) | alternative `docker exec` (voir note ci-dessous) ; incompatible avec l'exécution en uid 1000 |
| `BACKUP_PING_URL` | cron (option) | URL de ping healthchecks.io : ping `/start`, puis l'URL en succès ou `/fail` en échec |
| `OPS_ALERT_WEBHOOK_URL` | cron + application | webhook d'alerte (même canal que `AlertNotifier`, voir `uptime.md`) |
| `ALLOW_PRODUCTION_RESTORE` | restauration prod uniquement | `yes` + accord écrit du board pour autoriser `pg_restore` sur `bipcarte_production` |

`BACKUP_DOCKER_CONTAINER` (option) : exécute `pg_dump` dans le conteneur
(`docker exec`) au lieu de l'hôte. **Incompatible avec l'exécution en uid 1000
sans groupe `docker`** : `docker exec` échoue en permission refusée. Soit
ajouter l'utilisateur au groupe `docker` (`usermod -aG docker ...`, à éviter :
accès root équivalent), soit lancer cette variante en root — mais les fichiers
produits seraient alors `root:root`, donc illisibles par le conteneur (job en
`Errno::EACCES`). Préférer la voie hôte (sans `BACKUP_DOCKER_CONTAINER`).

Aucune de ces valeurs n'est commitée dans le dépôt.

## 4. Commandes exactes — sauvegarde

```bash
# à blanc — root charge l'env protégé puis DESCEND en uid 1000 (comme le cron) :
# ne jamais lancer pg_backup directement en root après le chown (fichiers 600
# root:root → BackupFreshnessCheckJob en Errno::EACCES)
sudo bash -c 'set -a; . /etc/bipcarte/backup.env; set +a; \
  BACKUP_DIR=/srv/bipcarte-backups PGHOST=127.0.0.1 PGPORT=5434 PGUSER=bipcarte \
  setpriv --reuid=1000 --regid=1000 --clear-groups \
  /opt/bipcarte-ops/bin/ops/pg_backup production bipcarte_production'; echo "exit=$?"

# vérifier les fichiers produits (propriétaire 1000:1000 attendu) et leur
# lisibilité côté uid 1000 (comme le conteneur)
ls -l /srv/bipcarte-backups/production/daily/ | tail -5
sudo setpriv --reuid=1000 --regid=1000 --clear-groups \
  ls -l /srv/bipcarte-backups/production/daily
# vérification côté applicatif (ligne « BackupFreshnessCheckJob: sauvegarde OK (...) » attendue)
# destination explicite : -d production (défaut) ou -d staging pour un run staging
./bin/kamal app exec -d production 'bin/rails runner "BackupFreshnessCheckJob.perform_now"'
./bin/kamal app exec -d staging 'bin/rails runner "BackupFreshnessCheckJob.perform_now"'  # run staging
cat /srv/bipcarte-backups/production/daily/bipcarte_production-<horodatage>.sql.gz.enc.sha256
sha256sum -c <(sudo cat /srv/bipcarte-backups/production/daily/bipcarte_production-<horodatage>.sql.gz.enc.sha256) \
  # (ou : shasum -a 256 <fichier> et comparer la première colonne)
```

Codes de sortie : `0` succès, `1` échec (dump, compression, taille, chiffrement,
alerte envoyée), `2` configuration invalide (clé absente, argument invalide).
Le script n'écrit jamais de dump en clair dans le répertoire final et supprime
ses fichiers temporaires à la sortie.

## 5. Commandes exactes — restauration

Toujours restaurer d'abord dans une base **jetable** (`bipcarte_restore_test`)
ou, pour un incident staging, dans `bipcarte_staging`. Jamais dans la prod sans
procédure d'incident (section 7).

```bash
# 1) télécharger/copier le fichier + son .sha256 sur la machine de restauration
# 2) déchiffrer + restaurer dans une base jetable recréée
BACKUP_ENCRYPTION_KEY="$(sudo sed -n 's/^BACKUP_ENCRYPTION_KEY=//p' /etc/bipcarte/backup.env)" \
PGHOST=127.0.0.1 PGPORT=5434 PGUSER=bipcarte PGPASSWORD=... \
  bin/ops/pg_restore \
    /srv/bipcarte-backups/production/daily/bipcarte_production-<horodatage>.sql.gz.enc \
    bipcarte_restore_test --confirm bipcarte_restore_test --recreate

# 3) vérifier les volumes restaurés
psql -h 127.0.0.1 -p 5434 -U bipcarte -d bipcarte_restore_test -c \
  "SELECT (SELECT count(*) FROM restaurants) AS restaurants,
          (SELECT count(*) FROM menu_items)  AS menu_items,
          (SELECT count(*) FROM orders)      AS orders,
          (SELECT count(*) FROM order_events) AS order_events;"

# 4) supprimer la base de test
dropdb -h 127.0.0.1 -p 5434 -U bipcarte bipcarte_restore_test
```

Ce que fait `pg_restore` : vérifie le `.sha256` (refuse un fichier altéré),
refuse la prod par défaut et toute restauration sans `--confirm <base_cible>`,
déchiffre et décompresse dans un répertoire temporaire supprimé à la sortie,
puis `psql -v ON_ERROR_STOP=1` (avec `--recreate` : `dropdb` + `createdb` de la
cible). Le dump contient `--clean --if-exists` : les objets existants sont
remplacés.

## 6. Preuve de restauration (à reproduire et coller dans le ticket)

Test réalisé le 14/12/2026 sur le PostgreSQL local à partir d'un dump réel de
`bipcarte_development` (données de seed) — commandes et sortie exactes dans le
commentaire du ticket COM-40. Protocole :

```bash
export PATH="$HOME/.rbenv/shims:$PATH"
TMP_BACKUPS=$(mktemp -d)
BACKUP_ENCRYPTION_KEY=test-restore-key BACKUP_DIR=$TMP_BACKUPS BACKUP_MIN_BYTES=1024 \
  bin/ops/pg_backup production bipcarte_development
ls -l $TMP_BACKUPS/production/daily/
time BACKUP_ENCRYPTION_KEY=test-restore-key bin/ops/pg_restore \
  $TMP_BACKUPS/production/daily/bipcarte_development-<horodatage>.sql.gz.enc \
  bipcarte_restore_test --confirm bipcarte_restore_test --recreate
psql -d bipcarte_restore_test -c "SELECT count(*) FROM restaurants; ..."
dropdb bipcarte_restore_test
```

## 7. Procédures d'incident

### Alerte « Sauvegarde PostgreSQL manquante / trop ancienne / taille anormale / checksum invalide »

1. Accuser réception de l'alerte et ouvrir un incident.
2. Sur le VPS : `tail -n 50 /var/log/bipcarte-backup.log`, vérifier l'espace
   disque (`df -h /srv`) et que le cron tourne (`systemctl status cron`).
3. Relancer manuellement la sauvegarde (section 4). Si le dump échoue :
   vérifier le conteneur Postgres (`docker ps`, `bin/kamal dbc`), la connexion
   loopback (port 5434/5433), le mot de passe dans `/etc/bipcarte/backup.env`.
4. Ne jamais supprimer manuellement les dernières sauvegardes valides avant
   qu'une nouvelle sauvegarde vérifiée (checksum + restauration test) existe.

### Base corrompue ou perte de données (production)

1. **Déclarer l'incident** et prévenir le board ; **stopper les écritures**
   applicatives si possible (`bin/kamal app stop` ou maintenance) pour éviter
   d'aggraver l'écart de données.
2. Identifier la dernière sauvegarde valide :
   `ls -lt /srv/bipcarte-backups/production/daily/ | head`,
   vérifier le `.sha256`, puis **tester sa restauration** dans une base jetable
   (section 5) avant toute action en prod.
3. Restauration en production — **destructif, uniquement avec accord écrit du
   board** et la confirmation explicite :
   ```bash
   BACKUP_ENCRYPTION_KEY="$(sudo sed -n 's/^BACKUP_ENCRYPTION_KEY=//p' /etc/bipcarte/backup.env)" \
   ALLOW_PRODUCTION_RESTORE=yes PGHOST=127.0.0.1 PGPORT=5434 PGUSER=bipcarte PGPASSWORD=... \
     bin/ops/pg_restore \
       /srv/bipcarte-backups/production/daily/bipcarte_production-<horodatage>.sql.gz.enc \
       bipcarte_production --confirm bipcarte_production --recreate
   ```
   Puis redémarrer l'application (`bin/kamal app boot`), vérifier `/up`, les
   volumes (`restaurants`, `menu_items`, `orders`, `order_events`) et le
   parcours client. Consigner dans le ticket : heure de début/fin, temps de
   restauration, volumes restaurés, écart de données accepté par le board.
4. Si la perte de données est limitée (quelques commandes), préférer un dump
   ciblé ou une réconciliation plutôt qu'une restauration complète.

### Clé de chiffrement perdue ou compromise

- **Perdue** : aucune sauvegarde existante n'est restaurable ; générer une
  nouvelle clé, la sécuriser, et relancer immédiatement une sauvegarde.
- **Compromise** : générer une nouvelle clé, l'installer dans
  `/etc/bipcarte/backup.env`, relancer une sauvegarde, puis supprimer les
  anciennes sauvegardes (elles restent lisibles avec l'ancienne clé).

## 8. Limites connues

- **Photos ActiveStorage non sauvegardées** : le volume `/rails/storage`
  (photos de plats, imports) n'est pas inclus dans le dump PostgreSQL (hors
  périmètre MVP). À ajouter avant d'en faire un usage critique (sauvegarde du
  volume `bipcarte_storage`).
- Les sauvegardes vivent sur le VPS : la copie hors site (section 2.7) est une
  action humaine requise avant la mise en production pilote.
- La clé de chiffrement est stockée sur le VPS (`/etc/bipcarte/backup.env`) :
  une copie hors VPS est nécessaire pour survivre à une perte du serveur.

## 9. Tests automatisés

```bash
bin/rails test test/jobs/backup_freshness_check_job_test.rb \
               test/ops/pg_backup_restore_test.rb
```

- `test/jobs/backup_freshness_check_job_test.rb` : backup récent valide sans
  alerte, > 24 h, absent, répertoire absent, vide / trop petit, checksum
  absent ou faux, verrou consultatif anti-double-exécution, `AlertNotifier` en
  erreur sans crash, no-op si `BACKUP_DIR` absent.
- `test/ops/pg_backup_restore_test.rb` : refus sans clé, dump en échec, dump
  réel chiffré/compressé/sans clair résiduel/permissions, seuil minimal,
  rotation 7 + 4 avec suppression des plus anciennes, idempotence du jour,
  copie hebdomadaire le dimanche, confirmation obligatoire et refus prod par
  défaut, restauration réelle avec `--recreate`, refus mauvais checksum / clé,
  alignement de version majeure `pg_dump` / serveur, chemin
  `BACKUP_DOCKER_CONTAINER` sans mot de passe en argv, refus prod avant toute
  commande destructive.
