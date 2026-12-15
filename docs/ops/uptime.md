# Uptime et alerting — Bipcarte (COM-38)

Supervision de disponibilité de Bipcarte : l'endpoint Rails `/up`
(`Rails::HealthController`, vérifie la connexion PostgreSQL) est surveillé de
l'extérieur, et toute alerte passe par le canal unique `AlertNotifier`.

```
healthchecks.io (externe, 1 min) ──► GET https://bipcarte.fr/up  (exempt de Basic Auth staging)
VPS cron / systemd timer        ──► bin/ops/uptime_check ──► GET /up ──► ping healthchecks.io / ping /fail
app / jobs / scripts            ──► AlertNotifier.notify ──► OPS_ALERT_WEBHOOK_URL (Telegram / webhook)
                                                            └─ sinon OPS_ALERT_EMAIL (Hostinger Mail API, sinon SMTP)
```

Aucun script ni tracker tiers n'est chargé dans le navigateur du client :
toute la supervision est serveur/externe.

## 1. Actions humaines / board (à faire une fois)

1. **Créer le compte gratuit healthchecks.io** (ou équivalent compatible ping
   URL `https://hc-ping.com/<uuid>`).
2. **Créer les checks externes** :
   - `bipcarte-prod` : URL `https://bipcarte.fr/up`, méthode GET, période **1 min**
     (acceptable 1–5 min), grâce 2 min, alerte si statut ≠ 200, timeout > 10 s
     ou erreur DNS/TLS.
   - `bipcarte-staging` : URL `https://staging.bipcarte.fr/up`, période **5 min**,
     même règles. `/up` est exempté du HTTP Basic staging
     (`ApplicationController#protect_staging`), aucun identifiant n'est requis.
3. **Choisir le canal humain** et le connecter aux checks healthchecks.io
   (intégration email ou Telegram dans l'UI healthchecks.io).
4. **Fournir les variables d'environnement** (jamais commitées, à poser dans
   `.kamal/secrets-common` + `.kamal/secrets.staging` pour staging,
   `.kamal/secrets` pour la prod, et dans l'environnement du cron) :
   - `OPS_ALERT_WEBHOOK_URL` — canal des alertes applicatives. Pour Telegram :
     `https://api.telegram.org/bot<TOKEN>/sendMessage?chat_id=<CHAT_ID>` (le
     payload JSON `{"text": "..."}` est envoyé en POST vers cette URL) ; pour un
     webhook générique/healthchecks : l'URL fournie par le service.
   - optionnel, à la place du webhook : `OPS_ALERT_EMAIL` + l'envoi email
     applicatif : **Hostinger Mail API** (canal par défaut, `HOSTINGER_EMAIL_API_KEY`
     + `HOSTINGER_EMAIL_MAILBOX_ID`, voir [demo_mailbox.md](./demo_mailbox.md)),
     ou à défaut **SMTP** en repli (`SMTP_ADDRESS`, `SMTP_PORT` (défaut 587),
     `SMTP_USERNAME`, `SMTP_PASSWORD`), et éventuellement `OPS_ALERT_FROM`
     (défaut `alertes@bipcarte.fr`).
   - pour la sonde VPS : `OPS_UPTIME_PING_URL` = URL de ping du check
     healthchecks.io (`https://hc-ping.com/<uuid>`), optionnelle mais
     recommandée (elle prouve que le cron tourne).

   **Injection dans les conteneurs (Kamal)** — `config/deploy.yml` (prod) et
   `config/deploy.staging.yml` (staging) listent déjà ces clés dans
   `env.secret` : `OPS_ALERT_WEBHOOK_URL`, `OPS_ALERT_EMAIL`, `OPS_ALERT_FROM`,
   `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, et
   `HOSTINGER_EMAIL_API_KEY` (Hostinger Mail API, prioritaire ; la boîte
   `HOSTINGER_EMAIL_MAILBOX_ID` est en `env.clear` des fichiers deploy). Poser les
   valeurs dans `.kamal/secrets-common` (commun aux deux) puis `.kamal/secrets`
   (prod) et `.kamal/secrets.staging` (staging), qui sont des scripts shell
   ignorés par git — ajouter exactement :

   ```bash
   OPS_ALERT_WEBHOOK_URL=${OPS_ALERT_WEBHOOK_URL:-}
   OPS_ALERT_EMAIL=${OPS_ALERT_EMAIL:-}
   OPS_ALERT_FROM=${OPS_ALERT_FROM:-}
   SMTP_ADDRESS=${SMTP_ADDRESS:-}
   SMTP_PORT=${SMTP_PORT:-587}
   SMTP_USERNAME=${SMTP_USERNAME:-}
   SMTP_PASSWORD=${SMTP_PASSWORD:-}
   HOSTINGER_EMAIL_API_KEY=${HOSTINGER_EMAIL_API_KEY:-}
   ```

   Une clé listée dans `env.secret` mais absente des fichiers de secrets
   (`.kamal/secrets-common`, `.kamal/secrets.staging` / `.kamal/secrets`) fait
   **échouer `kamal deploy`** : ces lignes avec défaut vide permettent de
   déployer avant que le board fournisse les valeurs (AlertNotifier est alors
   un no-op silencieux, `SMTP_PORT` vide retombe sur 587). Une fois les vraies
   valeurs connues, les renseigner dans ces fichiers (ou via l'environnement
   du shell).

   **Vérification post-déploiement** (sans jamais afficher les valeurs) :

   ```bash
   ./bin/kamal app exec -d staging 'bin/rails runner %w[OPS_ALERT_WEBHOOK_URL OPS_ALERT_EMAIL OPS_ALERT_FROM SMTP_ADDRESS SMTP_PORT SMTP_USERNAME SMTP_PASSWORD].each { |k| puts [k, ENV[k].to_s.empty? ? "ABSENT" : "PRESENT"].join("=") }'
   ./bin/kamal app exec -d staging 'bin/rails runner AlertNotifier.notify(title: %q{Test alerte Bipcarte}, body: %q{Validation du canal ops}, severity: :warning, source: %q{ops})'
   ```

   La première commande doit afficher `PRESENT` pour au moins
   `OPS_ALERT_WEBHOOK_URL` (canal prioritaire) ; la seconde doit afficher
   `true` et l'alerte doit arriver sur le canal humain. Remplacer `-d staging`
   par rien (prod) le moment venu.

5. **Installer la sonde sur le VPS** (section 4 ci-dessous) : création du
   fichier cron ou des units systemd, puis vérification manuelle.

## 2. `AlertNotifier` — canal d'alerte unique

```ruby
AlertNotifier.notify(title: "Sauvegarde en échec", body: "pg_dump exit 1", severity: :critical, source: "backup")
AlertNotifier.notify(title: "Disque 82 %", severity: :warning, source: "ops", async: true)
```

- Ordre des canaux : `OPS_ALERT_WEBHOOK_URL` (POST JSON `{"text": "..."}` avec
  titre, corps, sévérité, `service=bipcarte`, `env`, `source`, horodatage UTC)
  → sinon `OPS_ALERT_EMAIL` (Hostinger Mail API en priorité quand
  `HOSTINGER_EMAIL_API_KEY` et `HOSTINGER_EMAIL_MAILBOX_ID` sont présents,
  sinon SMTP) → sinon no-op silencieux (log info, retour `false`).
- Timeout HTTP : ouverture 3 s, lecture 5 s, écriture 5 s (≤ 5 s). Envoi email :
  Hostinger Mail API, timeouts open/read/write 5 s, POST unique sans retry
  bloquant (429 → erreur `Retry-After` remontée) ; SMTP : `open_timeout: 5` s et
  `read_timeout: 5` s (au lieu des défauts Net::SMTP 30 s / 60 s,
  `config/environments/production.rb`), pour qu'un canal lent ne bloque pas la
  requête appelante. Aucune exception n'est propagée à l'appelant : les échecs
  sont loggés (classe d'erreur uniquement) et la méthode retourne `false`.
- Aucun secret loggé : ni l'URL, ni le token, ni la clé Hostinger API, ni le mot
  de passe SMTP.
- Aucune PII ajoutée : seuls le titre, le corps fournis par l'appelant et les
  métadonnées service/env/source/horodatage sont envoyés.
- `async: true` enfile `AlertDeliveryJob` (Solid Queue) pour ne pas retarder
  une requête appelante ; par défaut l'envoi est synchrone et borné à 5 s.
  Si la mise en file échoue (Solid Queue indisponible), l'erreur est absorbée
  (log warn de la classe seule, jamais d'URL/token) et la méthode retourne `false`.
- Sans aucun canal configuré : log info et `false`, sauf en `severity: :critical`
  où un log **warn** explicite est émis (alerte critique non envoyée).
- Retour : `true` si délivré, `false` sinon (jamais d'exception).

## 3. Test local (sans réseau externe)

Endpoint local qui affiche le corps reçu (terminal 1) :

```bash
ruby -rsocket -e 's=TCPServer.new("127.0.0.1",9292); loop{c=s.accept; h={}; l=c.gets; while l && l!="\r\n"; k,v=l.split(": ",2); h[k.downcase]=v.to_s.strip; l=c.gets; end; b=c.read(h["content-length"].to_i); puts b; c.write("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK"); c.close}'
```

Envoi d'une alerte (terminal 2) :

```bash
OPS_ALERT_WEBHOOK_URL=http://127.0.0.1:9292/alert \
  bin/rails runner 'AlertNotifier.notify(title: "Test alerte Bipcarte", body: "Validation du canal ops", severity: :warning, source: "ops")'
```

Le terminal 1 doit afficher `{"text":"[WARNING] Test alerte Bipcarte\nValidation du canal ops\nservice=bipcarte env=development source=ops time=..."}`
et le terminal 2 retourner `true`. En l'absence de serveur local, la commande
retourne `false` sans exception ni blocage au-delà de 5 s.

Tests automatisés (Webhook/Net::HTTP stubbés, rien sur le réseau) :

```bash
bin/rails test test/services/alert_notifier_test.rb test/jobs/alert_delivery_job_test.rb test/mailers/ops_alert_mailer_test.rb
```

## 4. Sonde VPS `bin/ops/uptime_check`

Script Ruby stdlib (pas de boot Rails : il détecte aussi une panne totale de
l'application). Comportement :

- `GET $UPTIME_URL` (défaut `https://bipcarte.fr/up`) avec `UPTIME_TIMEOUT`
  (défaut 10 s ; valeur absente, vide, non numérique ou ≤ 0 ⇒ repli sur 10 s
  sans crash) ; une seule requête HTTP par sonde (`Net::HTTP#max_retries = 0`,
  pas de nouvelle tentative automatique qui masquerait un échec ou doublerait
  le délai) ;
- sortie **0** uniquement si HTTP **200** ; **1** si non-200, timeout ou erreur
  réseau ; **2** si `UPTIME_URL` est invalide ;
- si `OPS_UPTIME_PING_URL` est défini : ping de cette URL en cas de succès, ping
  de `<URL>/fail` en cas d'échec (convention healthchecks.io) ; l'URL de ping
  (token secret) n'apparaît jamais dans la sortie. Un ping injoignable ne
  change pas le code de sortie de la sonde.

Essai manuel (prod, puis staging) :

```bash
UPTIME_URL=https://bipcarte.fr/up UPTIME_TIMEOUT=10 bin/ops/uptime_check; echo "exit=$?"
UPTIME_URL=https://staging.bipcarte.fr/up UPTIME_TIMEOUT=10 bin/ops/uptime_check; echo "exit=$?"
```

Avec healthchecks.io (le check « job » se déclenche si le ping n'arrive plus) :

```bash
UPTIME_URL=https://bipcarte.fr/up OPS_UPTIME_PING_URL="https://hc-ping.com/<uuid>" bin/ops/uptime_check; echo "exit=$?"
```

Tests automatisés (serveur HTTP local 127.0.0.1, aucun réseau externe) :

```bash
bin/rails test test/ops/uptime_check_test.rb
```

### Installation sur le VPS — cron (option simple)

Copier le dépôt ou au minimum `bin/ops/uptime_check` sur le VPS (ex. dans
`/opt/bipcarte-ops/bin/ops/uptime_check`, propriétaire `deploy`, exécutable),
puis, **action humaine**, créer `/etc/cron.d/bipcarte-uptime` :

```cron
SHELL=/bin/sh
PATH=/usr/local/bin:/usr/bin:/bin
* * * * * deploy /usr/bin/env UPTIME_URL=https://bipcarte.fr/up UPTIME_TIMEOUT=10 OPS_UPTIME_PING_URL=https://hc-ping.com/<uuid> /opt/bipcarte-ops/bin/ops/uptime_check >> /var/log/bipcarte-uptime.log 2>&1
```

Mise en place exacte :

```bash
sudo install -d -o deploy -g deploy /opt/bipcarte-ops/bin/ops
sudo install -m 0755 -o deploy -g deploy bin/ops/uptime_check /opt/bipcarte-ops/bin/ops/uptime_check
sudo tee /etc/cron.d/bipcarte-uptime >/dev/null <<'EOF'
SHELL=/bin/sh
PATH=/usr/local/bin:/usr/bin:/bin
* * * * * deploy /usr/bin/env UPTIME_URL=https://bipcarte.fr/up UPTIME_TIMEOUT=10 OPS_UPTIME_PING_URL=https://hc-ping.com/<uuid> /opt/bipcarte-ops/bin/ops/uptime_check >> /var/log/bipcarte-uptime.log 2>&1
EOF
sudo chmod 0644 /etc/cron.d/bipcarte-uptime
sudo touch /var/log/bipcarte-uptime.log && sudo chown deploy:deploy /var/log/bipcarte-uptime.log
sudo systemctl restart cron
tail -n 5 /var/log/bipcarte-uptime.log
```

### Installation sur le VPS — timer systemd (option recommandée)

`/etc/systemd/system/bipcarte-uptime.service` :

```ini
[Unit]
Description=Sonde uptime Bipcarte /up
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
User=deploy
Environment=UPTIME_URL=https://bipcarte.fr/up
Environment=UPTIME_TIMEOUT=10
Environment=OPS_UPTIME_PING_URL=https://hc-ping.com/<uuid>
ExecStart=/opt/bipcarte-ops/bin/ops/uptime_check
```

`/etc/systemd/system/bipcarte-uptime.timer` :

```ini
[Unit]
Description=Sonde uptime Bipcarte toutes les minutes

[Timer]
OnBootSec=30s
OnUnitActiveSec=1min
AccuracySec=5s
Unit=bipcarte-uptime.service

[Install]
WantedBy=timers.target
```

Activation :

```bash
sudo install -m 0755 -o deploy -g deploy bin/ops/uptime_check /opt/bipcarte-ops/bin/ops/uptime_check
sudo systemctl daemon-reload
sudo systemctl enable --now bipcarte-uptime.timer
systemctl list-timers bipcarte-uptime.timer
journalctl -u bipcarte-uptime.service -n 20 --no-pager
```

## 5. Procédure d'incident (site down ou /up non-200)

1. **Accuser réception** de l'alerte (healthchecks.io / Telegram / email) et
   noter l'heure de début dans le ticket d'incident.
2. **Confirmer de l'extérieur** (depuis un poste ou le VPS) :
   ```bash
   curl -sS -o /dev/null -w "%{http_code} %{time_total}s\n" --max-time 10 https://bipcarte.fr/up
   curl -sS -o /dev/null -w "%{http_code} %{time_total}s\n" --max-time 10 https://staging.bipcarte.fr/up
   ```
   - `500` sur `/up` ⇒ PostgreSQL injoignable ou migration en échec.
   - timeout / connexion refusée ⇒ conteneur web ou proxy arrêté, DNS/TLS cassé.
   - `200` alors que l'alerte est partie ⇒ faux positif (réseau du moniteur) :
     vérifier le check healthchecks.io et clore.
3. **Diagnostiquer sur le VPS** (depuis le dépôt Kamal) :
   ```bash
   ./bin/kamal app details -d staging
   ./bin/kamal app logs -d staging -n 200
   ssh root@187.124.40.70 'docker ps --format "table {{.Names}}\t{{.Status}}"; df -h; free -m'
   ```
4. **Rétablir** :
   - conteneur arrêté/crashé : `./bin/kamal app boot -d staging` (puis prod) ;
   - régression applicative : redéployer le commit précédent
     (`./bin/kamal rollback <version> -d staging`) ;
   - base indisponible : vérifier le service PostgreSQL, l'espace disque et la
     restauration (voir runbook COM-39) ;
   - disque plein : purger logs/tmp (voir runbook COM-40).
5. **Prévenir le canal humain** (canal d'alerte ops) si l'indisponibilité
   dépasse 5 minutes, avec l'heure de début et l'impact (commandes en cours).
6. **Clôturer** : vérifier `curl … /up` = 200 pendant 5 minutes, vérifier que
   la sonde VPS repingue healthchecks.io, puis rédiger un post-mortem court
   dans le ticket (cause, action, prévention).

## 6. Definition of Done — preuves attendues

```bash
bin/rails test test/services/alert_notifier_test.rb test/ops/uptime_check_test.rb \
  test/jobs/alert_delivery_job_test.rb test/mailers/ops_alert_mailer_test.rb
bin/rails test
bin/rubocop
bin/brakeman
bin/bundler-audit
```

- Aucun secret commité : `git grep -nE '(hc-ping\.com/[0-9a-f-]{8,}|api\.telegram\.org/bot[0-9])'` doit ne rien retourner hors exemples `<uuid>`.
- Aucun tracker tiers dans les vues : `git grep -niE 'analytics|gtag|pixel|hotjar|plausible' app/views`.
