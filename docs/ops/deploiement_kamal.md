# Déploiement Kamal — montée 2.13 et exploitation

> Ticket COM-314. Kamal passe de 2.12.0 à **2.13.0** (avis GHSA-4php-9m4f-pxp7).
> Ce runbook couvre les changements de comportement de cette version à appliquer
> sur l'hôte `187.124.40.70` (prod et staging partagent le même VPS).

## 1. Rebooter kamal-proxy une fois par hôte (obligatoire)

Kamal 2.13 exige **kamal-proxy >= v0.10.5** (correctifs GHSA-g5gj-723m-2f9x et
GHSA-g8jf-9mcc-x4f2). Tant que le proxy de l'hôte n'est pas rebouté, tout
`bin/kamal deploy` s'arrête avec :

```text
kamal-proxy version vX is too old, run `kamal proxy reboot` in order to update to at least v0.10.5
```

À faire **une fois par hôte** (un seul hôte aujourd'hui, staging et prod
partagent le même proxy) :

```bash
# Staging (premier déploiement concerné) :
bin/kamal proxy reboot -d staging
# ou, pour rebooter les hôtes un par un (utile dès qu'il y en a plusieurs) :
bin/kamal proxy reboot --rolling -d staging

# Prod (quand le déploiement prod sera autorisé par le board) :
bin/kamal proxy reboot
# ou : bin/kamal proxy reboot --rolling
```

- La commande demande confirmation (ajouter `--confirmed` / `-y` pour un
  enchaînement non interactif) et provoque une **brève coupure** HTTP/HTTPS
  sur l'hôte : la lancer hors service ou dans une fenêtre calme.
- Vérifier ensuite le proxy : `bin/kamal proxy details -d staging` doit montrer
  l'image `basecamp/kamal-proxy:v0.10.5` (ou plus récente).
- Les hooks `.kamal/hooks/pre-proxy-reboot` / `post-proxy-reboot` ne sont pas
  surchargés dans ce dépôt (les échantillons Kamal restent inactifs).

## 2. Timeouts du proxy (kamal-proxy v0.10.5)

kamal-proxy v0.10.5 applique ces limites par défaut aux connexions client :

| Réglage | Défaut | Variable d'environnement du conteneur proxy |
|---|---|---|
| Réception des en-têtes de requête | 10 s | `KAMAL_PROXY_READ_HEADER_TIMEOUT` |
| Lecture du corps de requête | 60 s | `KAMAL_PROXY_REQUEST_BODY_TIMEOUT` |
| Connexion keep-alive inactive | 60 s | `KAMAL_PROXY_IDLE_TIMEOUT` |

Côté application, le délai de réponse du proxy (`proxy.response_timeout`) vaut
**30 s par défaut** (non surchargé dans `config/deploy.yml`). Une valeur `0`
désactive un timeout.

Contexte Bipcarte : le VPS est exposé directement (pas d'AWS ALB ni de
répartiteur gardant des connexions inactives > 60 s), et les requêtes de
commande/carte sont courtes. **Les valeurs par défaut conviennent** : aucune
surcharge n'est ajoutée dans `config/deploy.yml`. Si un load balancer externe
est ajouté plus tard (ou si des requêtes longues apparaissent), surcharger
dans `config/deploy.yml` puis rebooter le proxy pour appliquer :

```yaml
proxy:
  # Délai de réponse applicatif (secondes) si une route dépasse 30 s.
  response_timeout: 30
  run:
    options:
      # Kamal 2.13 attend une liste de chaînes KEY=value (une chaîne unique
      # suffit pour une seule variable), jamais une mapping YAML.
      env:
        - KAMAL_PROXY_IDLE_TIMEOUT=120s
        - KAMAL_PROXY_READ_HEADER_TIMEOUT=10s
        - KAMAL_PROXY_REQUEST_BODY_TIMEOUT=60s
```

## 3. Ports des accessoires : bind explicite obligatoire

Kamal 2.13 refuse une configuration dont un port d'accessoire est publié sans
adresse de bind (`port: "5432:5432"` exposerait la base sur toutes les
interfaces). Vérifié dans ce dépôt, rien à modifier :

| Environnement | Fichier | Accessoire `db` | Bind |
|---|---|---|---|
| Prod | `config/deploy.yml` | PostgreSQL 16 | `127.0.0.1:5434:5432` |
| Staging | `config/deploy.staging.yml` | PostgreSQL 16 | `127.0.0.1:5433:5432` |

Les deux bases restent donc privées (loopback uniquement ; `5432` est déjà
occupé sur le VPS par `nutrition-pg`). Aucun accessoire n'utilise
`options: publish:`. La validation Kamal 2.13 de `config/deploy.yml` et
`config/deploy.staging.yml` est exercée par
`test/ops/kamal_pre_build_hook_test.rb` (via `Kamal::Configuration.create_from`).

Si un accessoire existant avait été publié sans bind, il conserverait son
ancien binding jusqu'à `bin/kamal accessory reboot <nom>` (non nécessaire ici,
les deux configs sont déjà conformes).

## 4. Builder buildx nommé avec le digest du registre

Kamal 2.13 nomme le builder distant d'après le compte registry poussé :

```text
kamal-remote-<remote.safe>-<registry_digest>
```

- `remote.safe` = `ssh://root@187.124.40.70` avec les caractères hors
  `[a-z0-9_-]` remplacés par `-` → `ssh---root-187-124-40-70` ;
- `registry_digest` = 12 premiers caractères hexadécimaux de
  `SHA256("127.0.0.1:5001\0<REGISTRY_USERNAME>")` (identité lue dans les
  secrets Kamal, ici `registry`) → `70d9c511dd99` avec le compte actuel.

Soit `kamal-remote-ssh---root-187-124-40-70-70d9c511dd99`. Le hook
`.kamal/hooks/pre-build` recalcule ce nom à partir de `config/deploy*.yml` et
des secrets locaux (`.kamal/secrets-common`, puis `.kamal/secrets` ou
`.kamal/secrets.<destination>`), car un hook `pre-build` ne reçoit pas les
secrets en variables d'environnement. Si `REGISTRY_USERNAME` manque, est vide
dans le fichier prioritaire, ou utilise une substitution dynamique
(`$VAR`, `${VAR}`, `$(...)` hors guillemets simples), le hook échoue
explicitement au lieu de créer un builder divergent. Il lit le format dotenv
simple : `KEY=value`, `export KEY=value`, guillemets simples ou doubles et
commentaire en fin de ligne.

Conséquences de la montée :

- Le premier build après la mise à jour utilise un **nouveau builder** avec un
  cache vide : le build est plus lent une fois, c'est attendu.
- L'ancien builder Kamal 2.12 (`kamal-remote-ssh---root-187-124-40-70`) et son
  contexte peuvent être supprimés localement (machine de déploiement) pour
  libérer l'espace disque :
  `docker buildx rm kamal-remote-ssh---root-187-124-40-70` puis
  `docker context rm kamal-remote-ssh---root-187-124-40-70-context`
  (facultatif ; ne pas toucher aux builders/contextes portant le digest).

## 5. Secrets

`Kamal::Configuration.create_from` charge désormais les secrets dès la lecture
de la configuration. Les fichiers de secrets explicites listés dans `.gitignore`
(`/.kamal/secrets`, `/.kamal/secrets-common`, `/.kamal/secrets.staging`, etc.)
restent **ignorés par git** et ne doivent jamais être commités ; tout nouveau
fichier de secrets doit être ajouté à cette liste. Les tests utilisent un stub
de secrets dans un dossier temporaire (`test/ops/kamal_pre_build_hook_test.rb`)
et n'écrivent jamais dans `.kamal/` du dépôt.
