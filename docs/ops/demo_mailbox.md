# Boîte `demo@bipcarte.fr` + DNS + envoi email (Hostinger Mail API) — funnel démo (COM-113 / COM-121)

Décision board du 15/12 : `demo@bipcarte.fr` est la ligne d'outbound écrit et la
boîte de réception des demandes de démo. Approval board « Créer la boîte
demo@bipcarte.fr + DNS/SMTP » approuvée le 15/12.

La boîte est hébergée chez **Hostinger Email**. L'envoi applicatif (accusé de
réception / notification de demande de démo, et canal email de secours des
alertes ops) passe par la **Hostinger Mail API** (COM-121), à la place du SMTP.
Le SMTP existant reste configuré en repli (compatibilité).

**Aucun agent ne crée de compte ni ne paie** : le board a ouvert la boîte chez
Hostinger (bipcarte.fr est déjà chez Hostinger via `ns1/ns2.dns-parking.com`)
et fourni la clé d'API Hostinger Mail dans Paperclip Secrets (clé
`hostinger_email_api`). La valeur de la clé n'est jamais écrite dans le dépôt.

## 1. État DNS réel de `bipcarte.fr` (vérifié par Théo le 15/12/2026)

- NS : `horizon.dns-parking.com`, `orbit.dns-parking.com` (Hostinger).
- A : `187.124.40.70` (VPS).
- MX : `5 mx1.hostinger.com`, `10 mx2.hostinger.com`.
- SPF (TXT `bipcarte.fr`) : `v=spf1 include:_spf.mail.hostinger.com ~all`.
- DKIM : CNAME `hostingermail-a._domainkey` → `hostingermail-a.dkim.mail.hostinger.com`
  (clé valide) et `hostingermail-b._domainkey` → `hostingermail-b.dkim.mail.hostinger.com`.
- DMARC (TXT `_dmarc.bipcarte.fr`) : `v=DMARC1; p=none`.

Contrôle rapide :

```
dig +short MX bipcarte.fr
dig +short TXT bipcarte.fr
dig +short TXT _dmarc.bipcarte.fr
dig +short CNAME hostingermail-a._domainkey.bipcarte.fr
dig +short CNAME hostingermail-b._domainkey.bipcarte.fr
```

## 2. Boîte Hostinger et API

- Compte : `GET https://api.mail.hostinger.com/api/v1/me` avec le token de la
  clé `hostinger_email_api` → boîte `demo@bipcarte.fr`, resource id
  `ACcd2a971bc3b0d08380c3539869ec`.
- Envoi : `POST https://api.mail.hostinger.com/api/v1/mailboxes/ACcd2a971bc3b0d08380c3539869ec/send`
  en JSON (`to`, `cc`, `bcc` optionnels, `displayName`, `subject`, `text`,
  `html`), en-têtes `Authorization: Bearer <jeton>` et
  `Content-Type: application/json`.
- Réponse **204** = message accepté pour livraison. Erreurs JSON
  `{error, code}` ; **429** `ERR_RATE_LIMITED` avec en-tête `Retry-After`.
- L'API envoie toujours **depuis la boîte du token** : `from` = `demo@bipcarte.fr`
  (`displayName` ne change que le nom affiché). Il n'y a pas de réponse détaillée
  après acceptation : un échec de livraison ultérieur n'est pas remonté par cet appel.
- Envoi test vérifié le 15/12 : HTTP 204, message reçu dans `INBOX`, en-têtes
  `Authentication-Results` : `dkim=pass header.d=bipcarte.fr header.s=hostingermail-a`,
  `spf=pass`, `dmarc=pass (policy=none)`.
- Doc API : https://docs.hostinger.com/emails/mail-api.md

## 3. Implémentation applicative (COM-121)

- Delivery method ActionMailer `hostinger_mail_api` :
  `app/lib/hostinger_mail_api_delivery.rb`, enregistré par
  `config/initializers/hostinger_mail_api.rb`
  (`ActionMailer::Base.add_delivery_method`).
- Variables lues par le delivery method (ENV, jamais dans le dépôt) :
  - `HOSTINGER_EMAIL_API_KEY` — clé d'API (secret, Paperclip Secrets).
  - `HOSTINGER_EMAIL_MAILBOX_ID` — `ACcd2a971bc3b0d08380c3539869ec`.
  - base URL par défaut `https://api.mail.hostinger.com` (surchargeable via
    `config.action_mailer.hostinger_mail_api_settings` pour les tests).
- Robustesse / backpressure : POST unique, timeouts open/read/write **5 s**
  (comme le SMTP), aucun retry bloquant dans le cycle requête ; 2xx = succès ;
  non-2xx → `HostingerMailApiDelivery::DeliveryError` avec status HTTP + code
  API (`code`) seulement ; 429 → `HostingerMailApiDelivery::RateLimitedError`
  mentionnant `Retry-After` ; erreurs réseau/timeout converties en
  `DeliveryError`.
- Sécurité : la clé API, l'en-tête `Authorization` et le body d'erreur brut ne
  sont jamais loggés ni inclus dans les messages d'exception.
- `config/environments/production.rb` : si `HOSTINGER_EMAIL_API_KEY` **et**
  `HOSTINGER_EMAIL_MAILBOX_ID` sont présents → `delivery_method =
  :hostinger_mail_api` (prioritaire) ; sinon si `SMTP_ADDRESS` présent → SMTP
  existant (inchangé, STARTTLS, timeouts 5 s) ; sinon comportement par défaut.
- `config/deploy.yml` et `config/deploy.staging.yml` :
  - `env.secret` : `HOSTINGER_EMAIL_API_KEY` (injectée par Théo dans
    `.kamal/secrets-common` depuis Paperclip Secrets, ou `.kamal/secrets.staging`
    pour staging).
  - `env.clear` : `HOSTINGER_EMAIL_MAILBOX_ID: ACcd2a971bc3b0d08380c3539869ec`.
  - Conservés : variables `SMTP_*`, `DEMO_MAILER_FROM=demo@bipcarte.fr`,
    `DEMO_NOTIFICATION_EMAIL=demo@bipcarte.fr`.

## 4. Variables d'environnement

| Variable | Emplacement | Rôle |
|---|---|---|
| `HOSTINGER_EMAIL_API_KEY` | `env.secret` (`.kamal/secrets-common` + `.kamal/secrets.staging`) | Clé d'API Hostinger Mail (secret) |
| `HOSTINGER_EMAIL_MAILBOX_ID` | `env.clear` (deploy*.yml) | Boîte expéditrice `demo@bipcarte.fr` |
| `DEMO_MAILER_FROM` | `env.clear` | Expéditeur de l'accusé de réception (`demo@bipcarte.fr`) |
| `DEMO_NOTIFICATION_EMAIL` | `env.clear` | Destinataire des demandes de démo (`demo@bipcarte.fr`) |
| `SMTP_ADDRESS` / `SMTP_PORT` / `SMTP_USERNAME` / `SMTP_PASSWORD` | `env.secret` | Repli SMTP si la clé Hostinger est absente |

Garde-fou staging (COM-147) : quand `STAGING_PROTECTED=true`, la notification de
demande de démo part **toujours** vers `demo@bipcarte.fr` (quoi que contienne
`DEMO_NOTIFICATION_EMAIL`) et son sujet est préfixé `[STAGING] `. Hors staging,
destinataire et sujet sont inchangés.

## 5. Recette (critère d'acceptation)

1. Confirmer que `HOSTINGER_EMAIL_API_KEY` et `HOSTINGER_EMAIL_MAILBOX_ID` sont
   `PRESENT` dans le conteneur staging (sans afficher la valeur) :

   ```bash
   ./bin/kamal app exec -d staging 'bin/rails runner %w[HOSTINGER_EMAIL_API_KEY HOSTINGER_EMAIL_MAILBOX_ID DEMO_MAILER_FROM DEMO_NOTIFICATION_EMAIL].each { |k| puts [k, ENV[k].to_s.empty? ? "ABSENT" : "PRESENT"].join("=") }'
   ./bin/kamal app exec -d staging 'bin/rails runner "puts ActionMailer::Base.delivery_method"'
   ```

   Attendu : `PRESENT` pour les quatre variables et `hostinger_mail_api` comme
   delivery method.

2. Depuis staging, déclencher une demande de démo sur la landing et vérifier que
   l'e-mail arrive dans `demo@bipcarte.fr` avec dans les en-têtes :
   `SPF=pass`, `DKIM=pass`, `DMARC=pass`, expéditeur `demo@bipcarte.fr`.
3. Envoyer un e-mail externe (depuis une adresse hors bipcarte.fr) à
   `demo@bipcarte.fr` et confirmer sa réception.
4. En cas d'échec, vérifier les logs applicatifs (seul le status HTTP et le code
   API sont remontés, jamais la clé) et le quota / rate-limit Hostinger.
