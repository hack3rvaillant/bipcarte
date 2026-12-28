# Runbooks ops — Bipcarte

Index des procédures d'exploitation de Bipcarte. Toutes les valeurs sensibles
(URL de webhook, token, mot de passe SMTP) viennent de **variables
d'environnement** : aucune n'est commitée dans le dépôt.

| Runbook | Ticket | Sujet |
|---|---|---|
| [uptime.md](./uptime.md) | COM-38 | Supervision de disponibilité (`/up`), canal d'alerte unique `AlertNotifier`, sonde VPS cron/systemd |
| [backup_restore.md](./backup_restore.md) | COM-40 | Sauvegarde PostgreSQL quotidienne chiffrée, rotation 7j/4sem, alerte fraîcheur 24 h, restauration testée |
| [retention_rgpd.md](./retention_rgpd.md) | COM-41, COM-130 | Purge RGPD 30 jours des commandes, purge/expiration des essais de 14 jours et suppression self-service, rétention des logs (14 j) et des sauvegardes |
| [alerting.md](./alerting.md) | COM-42 | Alerting technique : jobs Solid Queue en échec, pics 5xx, disque plein, échec de déploiement Kamal, anti-spam et escalade |
| [demo_mailbox.md](./demo_mailbox.md) | COM-113 / COM-121 | Boîte `demo@bipcarte.fr` (Hostinger), DNS MX/SPF/DKIM/DMARC, envoi via Hostinger Mail API (`HOSTINGER_EMAIL_API_KEY` / `HOSTINGER_EMAIL_MAILBOX_ID`), SMTP en repli |
| [deploiement_kamal.md](./deploiement_kamal.md) | COM-314 | Montée Kamal 2.13 : `kamal proxy reboot` (kamal-proxy >= v0.10.5), timeouts proxy, binds explicites des ports d'accessoires, builder buildx avec digest du registre |

## Canal d'alerte unique — `AlertNotifier`

Tous les tickets d'exploitation (COM-39, COM-40, COM-41) passent par le même
point d'entrée :

```ruby
AlertNotifier.notify(title: "Disque presque plein", body: "82 % sur /", severity: :warning, source: "cron")
# depuis une requête HTTP, pour ne pas la retarder :
AlertNotifier.notify(title: "Paiement en échec", severity: :critical, source: "orders", async: true)
```

- `severity` : `:info`, `:warning` (défaut) ou `:critical` (toute autre valeur retombe sur `warning`).
- Canal : `OPS_ALERT_WEBHOOK_URL` (POST JSON `{"text": "..."}`) prioritaire, sinon
  email `OPS_ALERT_EMAIL` si l'envoi email est configuré (Hostinger Mail API en
  priorité via `HOSTINGER_EMAIL_API_KEY` + `HOSTINGER_EMAIL_MAILBOX_ID`, SMTP en
  repli via `SMTP_ADDRESS`), sinon no-op silencieux (log info).
- Garanties : timeout HTTP ≤ 5 s (SMTP open/read 5 s), aucune exception vers
  l'appelant (y compris si la mise en file `async: true` échoue : `false` +
  log warn), URL/token jamais loggés, aucune PII ajoutée (seulement titre,
  corps, service, env, source, horodatage). `async: true` enfile
  `AlertDeliveryJob` (Solid Queue).
- Implémentation : `app/services/alert_notifier.rb`, `app/jobs/alert_delivery_job.rb`,
  `app/mailers/ops_alert_mailer.rb`. Tests : `test/services/alert_notifier_test.rb`.

## Variables d'environnement ops

| Variable | Obligatoire | Rôle |
|---|---|---|
| `OPS_ALERT_WEBHOOK_URL` | pour les alertes sortantes | Webhook : Telegram Bot API, webhook générique (healthchecks.io ping) |
| `OPS_ALERT_EMAIL` | non (secours) | Destinataire email si aucun webhook n'est configuré |
| `OPS_ALERT_FROM` | non | Expéditeur email (défaut `alertes@bipcarte.fr`) |
| `HOSTINGER_EMAIL_API_KEY` | si email via API | Clé d'API Hostinger Mail (secret ; prioritaire sur le SMTP) |
| `HOSTINGER_EMAIL_MAILBOX_ID` | si email via API | Boîte expéditrice Hostinger (`demo@bipcarte.fr`, non secret) |
| `SMTP_ADDRESS` / `SMTP_PORT` / `SMTP_USERNAME` / `SMTP_PASSWORD` | si email (repli) | Serveur SMTP sortant (port défaut 587, STARTTLS) — utilisé si la clé Hostinger est absente |
| `UPTIME_URL` | non | URL sondée par `bin/ops/uptime_check` (défaut `https://bipcarte.fr/up`) |
| `UPTIME_TIMEOUT` | non | Timeout de la sonde en secondes (défaut 10, valeur invalide ⇒ 10) |
| `OPS_UPTIME_PING_URL` | non | URL de ping healthchecks.io (token secret, jamais affichée) |

Ces variables se posent dans `.kamal/secrets-common` (commun), complété par
`.kamal/secrets.staging` (staging) ou `.kamal/secrets` (prod) — fichiers
ignorés par git — pour l'application, et dans l'environnement du
cron/systemd pour la sonde VPS.

## Actions humaines / board

1. **Créer le compte healthchecks.io** (gratuit) et les checks externes de
   disponibilité (voir [uptime.md](./uptime.md)).
2. **Fournir le canal d'alerte humain** : bot Telegram + chat id (ou
   identifiants SMTP), et renseigner les variables d'environnement ci-dessus
   côté Kamal (jamais dans le dépôt).
3. **Installer la sonde sur le VPS** (cron ou timer systemd, commandes exactes
   dans [uptime.md](./uptime.md)).
4. **Tester un envoi réel** depuis le VPS / le staging et confirmer la
   réception sur le canal humain.

## Principes

- Aucun tracker tiers côté navigateur client (RGPD, aucun script externe).
- Supervision uniquement côté serveur/externe : healthchecks.io + `/up` + sonde.
- Aucune gem payante, aucun service payant : tout repose sur des offres
  gratuites et des variables d'environnement.
