# Boîte `demo@bipcarte.fr` + DNS/SMTP — funnel démo (COM-113)

Décision board du 15/12 : `demo@bipcarte.fr` est la ligne d'outbound écrit et la
boîte de réception des demandes de démo. Approval board « Créer la boîte
demo@bipcarte.fr + DNS/SMTP » approuvée le 15/12.

**Aucun agent ne crée de compte ni ne paie** : le board ouvre la boîte chez
l'hébergeur retenu (proposition : offre mail Hostinger, `bipcarte.fr` étant déjà
chez Hostinger via `ns1/ns2.dns-parking.com`) et fournit les accès DNS/SMTP.

## 1. État DNS constaté sur `bipcarte.fr`

- NS : `horizon.dns-parking.com`, `orbit.dns-parking.com` (Hostinger).
- A : `187.124.40.70` (VPS).
- **Aucun MX, aucun TXT (SPF/DKIM/DMARC) au 15/12.**

## 2. Enregistrements DNS à poser (une fois la boîte ouverte)

Remplacer les valeurs entre `<...>` par celles fournies par l'hébergeur mail.

| Type | Nom | Valeur |
|---|---|---|
| MX | `bipcarte.fr` | `<mx fournisseur, ex. mx1.hostinger.com>` (priorité 5) et son secondaire (priorité 10) |
| TXT | `bipcarte.fr` | `v=spf1 include:<include SPF fournisseur> -all` |
| TXT | `<sélecteur>._domainkey.bipcarte.fr` | clé DKIM fournie par l'hébergeur (CNAME ou TXT selon l'offre) |
| TXT | `_dmarc.bipcarte.fr` | `v=DMARC1; p=quarantine; rua=mailto:demo@bipcarte.fr; adkim=s; aspf=s` (passer à `p=reject` après validation) |

Vérification :

```
dig +short MX bipcarte.fr
dig +short TXT bipcarte.fr
dig +short TXT _dmarc.bipcarte.fr
dig +short TXT <sélecteur>._domainkey.bipcarte.fr
```

## 3. Config application / Kamal

Déjà en place dans `config/deploy.yml` et `config/deploy.staging.yml` :

- `env.clear` : `DEMO_MAILER_FROM=demo@bipcarte.fr`, `DEMO_NOTIFICATION_EMAIL=demo@bipcarte.fr`.
- `env.secret` : `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`
  (lus par `config/environments/production.rb`, STARTTLS, timeouts 5 s).

Reste à renseigner côté hébergement (fichiers ignorés par git
`.kamal/secrets-common` / `.kamal/secrets.staging`) avec les identifiants SMTP
de la boîte ouverte par le board, puis redéployer staging.

## 4. Recette (critère d'acceptation)

1. Envoyer un e-mail externe (depuis une adresse hors bipcarte.fr) à
   `demo@bipcarte.fr` et confirmer sa réception.
2. Depuis staging, déclencher une demande de démo sur la landing et vérifier
   dans les en-têtes reçus : `SPF=pass`, `DKIM=pass`, `DMARC=pass`, expéditeur
   `demo@bipcarte.fr`, destinataire `demo@bipcarte.fr`.
3. Confirmer que `DEMO_MAILER_FROM` et `DEMO_NOTIFICATION_EMAIL` sont présents
   dans le conteneur staging.
