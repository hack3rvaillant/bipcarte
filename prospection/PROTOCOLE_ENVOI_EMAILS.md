# Protocole d'envoi des emails de prospection — brouillon Hostinger + approbation Paperclip

**Règle absolue : aucun email de prospection (premier contact ou relance) n'est envoyé directement.**
Chaque message est d'abord créé en **brouillon** dans la boîte `demo@bipcarte.fr` via l'API Hostinger Mail,
puis soumis à une **carte d'approbation dans l'inbox Paperclip** du board. L'envoi n'a lieu qu'après
acceptation humaine de **ce brouillon précis**.

Une approbation donnée pour un brouillon ne vaut jamais pour un autre. Un « ok » général ne couvre
aucun message non vu.

## Flux obligatoire

1. **Créer le brouillon** (`creer`) : le script vérifie que l'établissement existe dans
   `restaurants-cibles.csv` avec une `source_url`, que l'adresse est professionnelle, que le corps
   contient une mention de désinscription, puis appelle
   `POST https://api.mail.hostinger.com/api/v1/mailboxes/{mailboxResourceId}/drafts`.
   Résultat : un brouillon dans `INBOX.Drafts` + un fichier de suivi
   `prospection/<commune>/brouillons/<id>.json`. **Aucun envoi.**
2. **Notifier le board** (`notifier`) : crée une interaction Paperclip `request_confirmation`
   (`resolverPolicy: human_only`, `continuationPolicy: wake_assignee`) sur la tâche Paperclip.
   La carte contient destinataire, objet, corps complet, source de l'adresse, référence du brouillon
   Hostinger et empreinte sha256 du contenu. Statut : `en_attente_approbation`.
3. **Attendre la décision humaine.** Tant que la carte est `pending`, `envoyer` refuse.
4. **Envoi après accord** (`envoyer`) : le script vérifie *avant tout* que
   (a) la carte Paperclip est acceptée et résolue par un humain (`resolvedByUserId` présent),
   (b) le `sha256` du contenu n'a pas changé depuis la création / l'approbation,
   (c) le brouillon n'est pas déjà `envoye`.
   Alors seulement il appelle `POST /api/v1/mailboxes/{mailboxResourceId}/send`, vérifie que le
   message apparaît dans le dossier Envoyés (via `GET .../folders` puis `.../folders/{folder}/messages`),
   passe le statut à `envoye`, et met à jour `suivi-prospects.csv`
   (`statut` → `appele` si `a_appeler`, `etape` → `contact`, `date_dernier_contact`, `canal` → `email`,
   `prochaine_action` → « Relance email J+3 », `date_prochaine_action` à J+3).
5. **Refus** : aucun envoi ; le motif est enregistré dans le JSON (`motif_refus`), statut `refuse`.
6. **Sans réponse sous 7 jours** : le brouillon passe en `expire`, n'est pas envoyé et ne peut être
   renvoyé qu'après une nouvelle carte.

## Statuts d'un brouillon

`brouillon` → `en_attente_approbation` → `approuve` → `envoye`, ou `refuse` / `expire`.

- Un contenu modifié après approbation (sha256 différent) invalide l'approbation : le statut repasse
  à `brouillon`, la carte est déliée, et une nouvelle carte est obligatoire.
- Un brouillon `envoye` ne peut jamais être renvoyé par le script (idempotence).
- Si `/send` répond 204 mais que le message n'est pas encore visible dans Envoyés, le script marque
  quand même `envoye` (pour empêcher un double envoi) avec `verifie_dans_envoyes: false` et sort en
  code 1 : vérifier dans le webmail avant toute action.

## Fichier de suivi d'un brouillon

`prospection/<commune>/brouillons/<id>.json`, avec notamment :

`id`, `commune`, `nom_etablissement`, `to`, `subject`, `text`, `sha256_contenu`,
`mailbox`, `mailbox_resource_id`, `hostinger_uid`, `hostinger_folder`, `statut`,
`paperclip_interaction_id`, `paperclip_issue_id`, `date_creation`, `date_approbation`,
`date_envoi`, `date_expiration`, `source_url` (source de l'adresse email), `source_referentiel`
(reprise de `restaurants-cibles.csv`), `verifie_dans_envoyes`, `motif_refus`, `journal`.

L'id est déterministe : `<commune>-<slug-etablissement>-<AAAAMMJJ>`.

## Commandes

Toujours depuis la racine du dépôt, avec `/opt/homebrew/bin/python3.13` (certificats CA OK) :

```bash
SCRIPT=prospection/scripts/gestion_brouillons_mail_hostinger.py

# 1. Créer le brouillon (aucun envoi)
/opt/homebrew/bin/python3.13 $SCRIPT creer \
  --commune saint-medard-en-jalles --etablissement "Erkan Kebab" \
  --destinataire contact@exemple.fr --source-email "https://source-de-l-adresse.fr" \
  --objet "..." --corps-fichier /chemin/vers/corps.txt

# 2. Créer la carte d'approbation Paperclip sur la tâche
/opt/homebrew/bin/python3.13 $SCRIPT notifier <id> --issue-id <uuid-tache-paperclip>

# 3. Synchroniser le statut avec la carte (aucun envoi)
/opt/homebrew/bin/python3.13 $SCRIPT verifier <id>

# 4. Envoyer UNIQUEMENT après acceptation humaine de la carte
/opt/homebrew/bin/python3.13 $SCRIPT envoyer <id>

# Lister les brouillons
/opt/homebrew/bin/python3.13 $SCRIPT lister --commune saint-medard-en-jalles
```

Après un envoi, relancer `python3 prospection/scripts/maj_pipeline.py` pour régénérer `pipeline.md`.

### Clé API

Le script lit `HOSTINGER_EMAIL_API` (ou `HOSTINGER_EMAIL_API_KEY`) dans l'environnement ; à défaut, si `PAPERCLIP_API_KEY` est
présent (run Paperclip), il récupère la valeur via
`POST /api/agents/me/secrets/hostinger_email_api/value`. **La clé n'est jamais affichée, écrite
dans un fichier ou journalisée.** Le secret société `HOSTINGER_EMAIL_API` est enregistré dans
Paperclip.

### Variables utiles (surtout pour les tests)

- `HOSTINGER_MAIL_API_BASE` (défaut `https://api.mail.hostinger.com`)
- `HOSTINGER_MAILBOX_ADDRESS` (défaut `demo@bipcarte.fr`)
- `PAPERCLIP_API_URL` (défaut `http://127.0.0.1:3100/api`)
- `PAPERCLIP_TASK_ID` (tâche par défaut pour `notifier`)
- `HOSTINGER_VERIF_TENTATIVES` / `HOSTINGER_VERIF_DELAI_SECONDES` (vérification dossier Envoyés)

## Verrou global d'envoi (refus par défaut)

Ajouté après l'incident du 15/12/2026 (9 emails partis sans approbation). Même avec une carte
approuvée et une clé API valide, `envoyer` **refuse par défaut** si l'une de ces conditions n'est
pas réunie :

- `prospection/outbound-gel.json` n'existe pas ou ne contient pas `gele: true` (gel outbound levé
  explicitement par le board, avec sa référence de décision) ;
- `prospection/autorisation-envoi.json` existe et contient `envoyer: true`, `decide_par`,
  `reference` (commentaire ou interaction Paperclip du board) et `date` non vides.

Absence de `autorisation-envoi.json` = aucun envoi possible. Le board seul dépose ce fichier (ou
lève le gel) ; Léon ne le crée jamais lui-même, même pour un test.

## Garde-fous

- Un email = une approbation humaine explicite sur ce brouillon ; jamais d'envoi automatique,
  jamais d'approbation implicite.
- Verrou global ci-dessus : aucun envoi sans autorisation écrite du board (`autorisation-envoi.json`)
  et sans gel levé (`outbound-gel.json`).
- Aucune donnée inventée : l'établissement doit exister dans `restaurants-cibles.csv` avec une
  `source_url` ; l'adresse email doit avoir sa propre `--source-email` ; les adresses personnelles
  gratuites (gmail, orange, etc.) sont refusées.
- Chaque message contient une mention de désinscription (le script refuse le corps sinon).
- La clé API n'apparaît jamais dans un commentaire, un fichier ou un log.
- Si la boîte `demo@bipcarte.fr` n'est pas renvoyée par `GET /api/v1/me`, le script s'arrête avec
  une erreur explicite : c'est un blocage à signaler au board, pas à contourner.
- Aucun changement côté application Bipcarte : le produit n'est pas concerné.

## Procédure de secours (API indisponible)

Si l'API Hostinger ou Paperclip est indisponible :

1. **Ne pas envoyer par un autre canal** (SMTP, webmail, script tiers) sans une nouvelle
   approbation humaine explicite du message exact.
2. Consigner le blocage dans un commentaire de tâche (date, code HTTP, action attendue).
3. Si le board demande explicitement un envoi manuel depuis le webmail : copier le destinataire,
   l'objet et le corps depuis le JSON du brouillon, envoyer depuis `demo@bipcarte.fr`, vérifier
   dans Envoyés, puis mettre à jour le statut du JSON (`envoye`, `date_envoi`) et
   `suivi-prospects.csv` à la main.
4. Si un brouillon a été créé côté Hostinger mais que l'écriture du JSON a échoué : le
   reconstruire depuis le brouillon visible dans `INBOX.Drafts` et le noter dans le journal.

## Tests sans envoi réel

```bash
/opt/homebrew/bin/python3.13 -m unittest prospection/scripts/test_gestion_brouillons_mail_hostinger.py -v
```

Les tests lancent un faux serveur HTTP local (API Hostinger Mail + API Paperclip) : aucun appel
réseau, aucun email réel. Couverture : création de brouillon, anti-doublon, refus sans approbation,
refus si approbation non humaine, refus si contenu modifié (sha256), refus si autorisation globale
absente / inactive ou gel outbound actif, refus humain, expiration à 7 jours, boîte absente,
établissement hors référentiel, adresse personnelle, mention de désinscription obligatoire, envoi
après approbation + mise à jour du suivi, clé jamais journalisée.

## Accès Hostinger — état au 15/12/2026

- La boîte `demo@bipcarte.fr` et l'accès de la clé `HOSTINGER_EMAIL_API` à cette boîte ont été vérifiés
  le 15/12/2026 lors de la mise en place de la boîte : `GET /api/v1/me` renvoie la boîte, resource id
  `ACcd2a971bc3b0d08380c3539869ec` (source : `docs/ops/demo_mailbox.md`, ticket COM-113/COM-121).
- Le script revérifie cet accès à chaque création de brouillon ; si la boîte n'apparaît pas, il
  s'arrête sans rien créer.

## Limites connues / à vérifier en conditions réelles

- L'accès réel de la clé à `demo@bipcarte.fr` doit être confirmé par `GET /api/v1/me` au premier
  usage réel (le script le vérifie à chaque création).
- Les adresses email des restaurants ne figurent pas dans `restaurants-cibles.csv` : elles doivent
  être trouvées et sourcées (`--source-email`) avant toute création de brouillon.
- L'API Hostinger `POST .../send` ne prend pas un uid de brouillon mais le message complet : le
  brouillon sert de trace dans `INBOX.Drafts`, et l'envoi renvoie le même contenu (même sha256).
