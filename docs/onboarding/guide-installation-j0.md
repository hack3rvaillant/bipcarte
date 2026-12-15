# Guide d'installation pilote — Bipcarte

> Pour Manon (Onboarding & Support), avec le concours de Théo (CTO) pour la création
> des comptes/restaurants. Objectif : **une installation reproductible en ~1 h 30 sur
> place**, sans compétence technique du gérant, et un pilote capable de prendre une
> vraie commande le jour même.
>
> Documents liés : [checklist-j0.md](./checklist-j0.md) (à imprimer et cocher sur place),
> [feuille-recap-gerant.md](./feuille-recap-gerant.md) (1 page laissée au gérant),
> [messages-types.md](./messages-types.md) (prise de contact / planification),
> [base-reponses-support.md](./base-reponses-support.md) (support de premier niveau),
> [suivi-pilotes.md](./suivi-pilotes.md) (journal des contacts et KPI).

## 1. Périmètre et calendrier

| Quoi | Quand | Qui |
|---|---|---|
| Guide, checklist, feuille récap et base support prêts | avant le **28/12/2026** | Manon |
| Relecture du guide + checklist | avant le **28/12/2026** | Théo |
| Contacter chaque pilote signé (sous 24 h) et planifier | dès signature (Léon, COM-132) | Manon |
| Collecter carte (photo/PDF) + photos + logo | immédiatement après prise de contact | Manon + gérant |
| **3 installations** | semaine du **04/01/2027** | Manon sur place |
| **2 installations** | semaine du **11/01/2027** | Manon sur place |
| **5/5 pilotes en service** | au plus tard le **15/01/2027** | Manon |

Prérequis avant de planifier une date ferme :

1. le pilote a **signé** (suivi Léon, COM-132) et le contrat est archivé (COM-111/COM-134) ;
2. la **production** `bipcarte.fr` est ouverte et validée (COM-133 / COM-31) — sinon on
   installe sur staging **uniquement** pour une démo, jamais pour un service réel ;
3. on dispose de : **email du gérant**, **nom de l'établissement**, **slug souhaité**
   (minuscules, chiffres et tirets uniquement), **logo**, **carte** (photo ou PDF),
   **photos des plats** (facultatif), **nombre de tables** et **libellés** (Table 1,
   Terrasse 2…), **modèle d'imprimante 80 mm**, **postes** (cuisine / bar).

> Règle : aucune dépense sans accord (Camille / board). L'imprimante 80 mm et les
> consommables sont à la charge du restaurant (contrat pilote § 5.3). Nous n'achetons
> ni matériel ni licence.

## 2. Ce que Manon apporte le jour J

- cette checklist imprimée + un stylo ;
- la **feuille récap gérant** imprimée en 2 exemplaires (1 laissé sur place, 1 pour le dossier) ;
- un ordinateur/tablette pour ouvrir `/admin` et `/kitchen` si le restaurant n'a pas encore
  d'appareil dédié ;
- un téléphone de test (idéalement 2 : un iPhone + un Android) ;
- les accès du restaurant transmis par Théo (email gérant + **mot de passe provisoire remis
  en main propre** ; aucune route de changement au MVP — rotation/oubli via Théo) —
  **jamais notés dans un ticket ou un commentaire** ;
- la planche QR imprimée sur A4 (ou imprimée sur place depuis `/admin/tables/print`).

## 3. Avant l'installation (J-1)

1. **Confirmer le créneau** par le message type de confirmation (24 h avant), avec
   l'adresse, le nom de la personne présente et la durée (~1 h 30).
2. **Vérifier les comptes** : ouvrir un **ticket par pilote assigné à Théo** pour la
   création du **compte gérant + restaurant** si ce n'est pas déjà fait (pas d'UI admin,
   création par Théo en console/runner). Délai cible : **< 24 h après réception de la
   demande** (checklist J0, point 1). Champs obligatoires : **nom du restaurant, slug
   unique, email gérant unique, mot de passe provisoire ≥ 8 caractères, logo**.
3. **Préparer la carte** : demander la photo/PDF de la carte (**JPEG, PNG ou PDF, 10 Mo
   max, PDF 5 pages max** ; les photos HEIC sont refusées par le serveur et doivent être
   converties en JPEG). Lancer l'import dans
   `/admin/menu/imports/new` si le gérant nous a donné la carte en avance. **Rien n'est
   publié sans la validation du gérant.**
4. Vérifier que l'URL de production répond (`/up` → 200) et que `/display` et
   `/kitchen` s'ouvrent correctement dans un navigateur récent.
5. Vérifier le **matériel** auprès du gérant : imprimante 80 mm installée et connectée à
   l'appareil cuisine, écran cuisine (tablette/TV/PC), 2e écran pour `/display` (TV ou
   tablette), Wi-Fi ou 4G correct en salle.

## 4. Installation J0 — les 8 étapes

Durée cible : **~1 h 30** sur place (hors préparation carte faite en amont). Chaque étape
correspond à un point de [checklist-j0.md](./checklist-j0.md).

### Étape 1 — Compte gérant + restaurant créés (< 24 h, création assistée)

- La création est **assistée** : il n'existe **pas d'interface d'administration** pour
  créer les comptes au MVP. Manon ouvre un **ticket par pilote, assigné à Théo**, qui crée
  le restaurant et le compte gérant (console/runner). Champs obligatoires à fournir :
  **nom du restaurant, slug unique** (`[a-z0-9-]+`), **email gérant unique**, **mot de
  passe provisoire ≥ 8 caractères**, **logo**.
- Remettre les accès au gérant **en main propre** (jamais dans un ticket, un commentaire
  ou un message). Aucune route de changement ni de réinitialisation de mot de passe
  n'existe au MVP : le mot de passe provisoire est **provisoire**, et toute rotation ou
  tout oubli passe par **Théo** (même canal ticket).
- **Un seul compte gérant par restaurant** au MVP : choisi avec le gérant, il est utilisé
  pour `/admin`, `/kitchen` et `/staff`.

### Étape 2 — Carte importée ou saisie, puis validée par le gérant

- Option recommandée : `/admin/menu` → **« Importer ma carte (photo ou PDF) »**.
  Fichiers acceptés : **JPEG, PNG ou PDF, 10 Mo max, PDF 5 pages max** (HEIC refusé).
  1. Déposer le fichier (`/admin/menu/imports/new`) → analyse.
  2. Relire le brouillon : catégories, noms, descriptions, **prix TTC**, poste
     (`cuisine` ou `bar`) ; corriger, compléter, supprimer les lignes inutiles.
  3. **Le gérant valide et publie lui-même** (bouton de publication du brouillon).
     Aucune publication automatique.
- Option de repli (import indisponible ou carte trop courte) : saisie manuelle dans
  `/admin/menu` (catégories, plats, options, descriptions, prix, allergènes, kcal, labels,
  poste, photo, disponibilité).
- Vérifier au moins : 1 catégorie, 1 plat avec photo, 1 plat avec option obligatoire,
  1 plat avec note possible, 1 plat avec allergène, 1 plat `cuisine` et 1 plat `bar`.
- Ouvrir la **carte côté client** (lien d'aperçu depuis `/admin/menu` ou scan du QR d'une
  table de test) et faire valider par le gérant : prix, noms, photos, options.
- Montrer au passage l'interrupteur **« Marquer épuisé » / « Remettre en vente »** (F28).

### Étape 3 — Tables créées et QR générés/posés

- `/admin/tables` → créer une table par emplacement réel, avec un libellé visible et
  unique (ex. `Table 1`, `Terrasse 2`, `Comptoir`). Vérifier que chaque table est **active**.
- Cliquer **« Imprimer les QR (A4) »** (`/admin/tables/print`) : planche A4 en grille
  de 3 colonnes, **paginée automatiquement** selon le nombre de tables (pas de plafond
  de 12 par page) ; n'imprimer que les tables actives.
- Imprimer en **A4, à 100 %** (pas d'ajustement « rassembler à la page »), idéalement
  sur papier épais ou sous pochette.
- Poser les QR sur les tables, debout/sur chevalet, **bien visibles** ; éviter les reflets
  et les tables où le QR est recouvert par les plateaux.
- **Tester chaque QR avec le téléphone de test** avant de quitter le restaurant :
  le scan ouvre `https://bipcarte.fr/r/<slug>/t/<token>` avec le **bon numéro de table**
  affiché, sans application ni compte.
- Rappeler : l'URL d'un QR est **stable** ; régénérer la planche ne casse pas les QR déjà
  posés. Une table supprimée ne fonctionne plus.

### Étape 4 — Imprimante 80 mm appairée + ticket test depuis /kitchen

- Vérifier que l'imprimante 80 mm est **installée dans le système** de l'appareil cuisine
  (USB, réseau ou Bluetooth) et définie comme imprimante par défaut.
- Dans les options d'impression du navigateur :
  - format papier **80 mm** (ou largeur personnalisée 80 mm, hauteur continue) ;
  - **marges : aucune / minimum** ;
  - **échelle : 100 %** (ou « ajuster à la largeur imprimable » si le ticket est coupé) ;
  - **en-têtes et pieds de page désactivés**.
- Créer une commande de test réelle (étape 6) puis, dans `/kitchen`, ouvrir le lien
  **« Ticket Cuisine »** (et **« Ticket Bar »** si le restaurant a un poste bar) → nouvel
  onglet → bouton **« Imprimer »** → imprimer sur l'imprimante 80 mm.
- Vérifier sur le ticket papier : nom du restaurant, **numéro de ticket**, table, tour,
  poste, lignes (quantités, options, notes, allergènes) et mention « À régler au comptoir ».
- À savoir et à expliquer : au MVP, l'impression est **manuelle** (clic sur le lien de
  ticket puis « Imprimer ») — pas d'impression automatique à l'arrivée de la commande.
  Garder un ticket imprimé comme référence près de l'imprimante.
- Si un poste n'a rien à imprimer, c'est normal : un ticket par poste ne contient que ses
  lignes. Si le mauvais poste apparaît, corriger le champ « Poste » du plat dans
  `/admin/menu` (valable pour les commandes suivantes).

### Étape 5 — /kitchen sur l'écran cuisine et /display sur un 2e écran

- **Écran cuisine** : ouvrir `https://bipcarte.fr/kitchen` dans le navigateur de l'appareil
  cuisine (tablette/TV/PC), se connecter avec le **compte gérant** (`/admin/login`).
  - Mettre en **plein écran** (F11 ou mode plein écran du navigateur) et désactiver la
    veille/verrouillage automatique de l'appareil.
  - **Toucher/ cliquer une fois l'écran** : la sonnerie de nouvelle commande n'est
    autorisée par le navigateur qu'après un premier geste ; monter le volume.
  - Montrer le cycle : `Reçue` → bouton **« En préparation »** → bouton **« Prête »** →
    bouton **« Servie / retirée »**. Les colonnes se mettent à jour seules (WebSocket,
    repli toutes les 3 s).
  - Vérifier que la commande de test apparaît avec table, tour, lignes, options, notes,
    allergènes et liens de tickets.
- **2e écran** : sur la TV/tablette dédiée, ouvrir `https://bipcarte.fr/display` en plein
  écran. **`/display` ne demande pas de connexion** : il affiche les numéros des commandes
  au statut `Prête`. Il se met à jour tout seul. Une commande passée en « Servie / retirée »
  disparaît de `/display`.
- Noter que `/display` est public aujourd'hui : ne le laisser accessible qu'aux écrans du
  restaurant (ne pas l'afficher sur une vitrine extérieure si ce n'est pas voulu).

### Étape 6 — Test réel : une commande QR + une commande /staff jusqu'à « Prête »

1. **Commande QR** : avec le téléphone de test, scanner le QR d'une table.
   - Ajouter un plat avec option et un plat avec note libre (≤ 140 caractères), régler
     les quantités, vérifier le total TTC.
   - Cliquer **« Commander »** → vérifier l'écran de confirmation : « Commandez, on vous
     appelle. » + **numéro en très grand**.
   - Suivre la page de suivi : statut `Reçue`, mention « à régler au comptoir ».
   - Dans `/kitchen`, la commande arrive dans la colonne des nouvelles commandes (sonnerie
     après le premier geste sur l'écran) ; vérifier le **même numéro de ticket**.
2. **Commande `/staff`** (mode secours / client sans smartphone) : ouvrir
   `https://bipcarte.fr/staff` sur le téléphone ou la tablette du personnel, connecté avec
   le compte gérant. Choisir une **table**, ajouter un plat (options, note, quantité),
   puis **« Envoyer la commande »**. Vérifier le numéro de commande sur l'écran de
   confirmation, puis la présence dans `/kitchen` et le ticket 80 mm.
3. **Cycle complet jusqu'à « Prête »** : dans `/kitchen`, passer chaque commande de test
   en **« En préparation »** puis **« Prête »**.
   - Côté client (QR) : la page de suivi affiche `Prête` (bannière + son + vibration si le
     téléphone l'autorise) et le numéro reste visible en en-tête.
   - Côté salle (`/display`) : les numéros prêts apparaissent en grand.
   - Passer ensuite en **« Servie / retirée »** : la commande sort de la file active et
     de `/display`.
4. Tester aussi **le tour suivant** : un **nouveau scan de la même table ne crée pas de
   Tour 2 automatiquement** — il ouvre un nouveau ticket. Pour ajouter un tour 2 :
   rescanner le QR de la table → « Vos commandes en cours » (numéro cliquable) → page de
   suivi → **« ＋ Ajouter un plat »** → choisir le plat → **« Ajouter au tour »**. La
   commande s'affiche comme **Tour 2** du même ticket dans `/kitchen` (même numéro).
- Si un test échoue : ne pas improviser. Utiliser le mode secours `/staff` (ou la prise
  de commande papier) et ouvrir un incident (voir [base-reponses-support.md](./base-reponses-support.md)).

### Étape 7 — Formation 10 min (gérant + 1 salarié) + feuille récap laissée sur place

Format : 10 minutes debout, devant l'écran cuisine et une table, en manipulant. Le gérant
**et au moins 1 salarié** doivent avoir fait chaque geste eux-mêmes.

Ordre de la formation :

1. Se connecter (`/admin/login`) — montrer sur quel appareil la session reste ouverte.
2. Passer une commande sur `/staff` (client sans smartphone) et retrouver son numéro.
3. Dans `/kitchen` : faire avancer une commande (`En préparation` → `Prête` →
   `Servie / retirée`) et imprimer un ticket cuisine.
4. Dans `/display` : montrer le numéro qui s'affiche quand c'est prêt.
5. Côté client : scanner un QR, commander, montrer la confirmation et le suivi.
6. Mode secours : quand et comment utiliser `/staff` (QR indisponible, client sans
   smartphone ou illectronique, file au comptoir).
7. Marquer un plat épuisé puis le remettre en vente dans `/admin/menu`.
8. Qui contacter, comment et à quelles heures (canal pilote + email support).

Laisser sur place **la feuille récap gérant** (1 page, [feuille-recap-gerant.md](./feuille-recap-gerant.md)) :
URLs, connexion, `/staff`, `/kitchen`, `/display`, mode secours, contact support. La faire
relire par le gérant et noter les noms des personnes formées sur la checklist.

### Étape 8 — KPI de départ notés

Avant de partir, relever **avec le gérant** (chiffres « avant Bipcarte », estimés de
bonne foi, le plus souvent depuis la caisse / le comptoir) :

- **commandes/jour au comptoir** (moyenne sur une semaine type ; préciser le nombre de
  jours d'ouverture et la méthode : ticket de caisse, comptage, estimation gérant) ;
- **panier moyen** en euros TTC ;
- si disponibles : répartition sur place / à emporter, temps de service, nombre de tables
  actives, nombre de salariés.

Note ces chiffres sur la checklist J0 et dans [suivi-pilotes.md](./suivi-pilotes.md). Ils
servent de point zéro pour le suivi J+1 / J+7 / J+14 / J+30 et sont transmis à Nadia
(tracker COM-136).

## 5. Après l'installation

| Échéance | Action |
|---|---|
| **J0 (le soir)** | Checklist J0 signée scannée dans le dossier du pilote ; ligne du pilote créée dans le suivi ; incident éventuel consigné. |
| **J+1** | Appel court (5 min) : la première journée s'est-elle bien passée ? Noter commandes/jour, part QR vs `/staff`, panier moyen, incidents, NPS 0–10 et verbatim. |
| **J+7** | Point KPI complet (7 jours) : commandes/jour, part QR vs `/staff`, panier moyen, temps de préparation médian, incidents, adoption salle (tables scannées / actives), NPS et verbatims. |
| **J+14** | Point KPI + évaluation du critère de conversion. |
| **J+30** | Bilan du pilote ; passer en revue le critère de conversion. |
| **Chaque lundi** | Transmettre les chiffres du pilote à Nadia pour `pilotage/kpi-pilotes.csv` et le rapport hebdomadaire. |
| **Continu** | Support de premier niveau pendant les heures de service ; chaque contact est noté dans [suivi-pilotes.md](./suivi-pilotes.md). |

### Critère de conversion en client payant

Un pilote est prêt à convertir (à signaler à **Camille**) quand, sur les données
transmises à Nadia :

- **≥ 20 commandes/semaine pendant 2 semaines consécutives**, **et**
- **NPS gérant ≥ 8**, **et**
- **aucun incident bloquant non résolu**.

Sinon : **plan de redressement et prolongation du pilote, sans facturation**, et alerte à
Camille.

## 6. Règles et garde-fous

- Aucune dépense sans accord de Camille / du board.
- Aucun secret (mot de passe, jeton, URL secrète) dans un ticket, un commentaire, un
  message ou un fichier du dépôt.
- Ne pas modifier le produit ni promettre une fonctionnalité hors périmètre MVP (pas de
  paiement en ligne, pas d'app client, pas de SMS, pas de statistiques avancées).
- Vérifier l'état réel d'un ticket / d'une signature avant de s'engager sur une date.
- Tout bug bloquant est escaladé à **Théo** (CTO) et **Camille** est prévenue.
