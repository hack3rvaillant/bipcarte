# Base de réponses — support de premier niveau pilotes

> Pour Manon (Onboarding & Support). Objectif : répondre vite pendant les heures de
> service, restaurer la prise de commande (au besoin via le mode secours **`/staff`**),
> documenter chaque réponse et **escalader à Théo (CTO) tout bug bloquant** en prévenant
> Camille.
>
> Tant qu'un pilote n'a pas son canal dédié, utiliser le canal convenu à l'installation
> (téléphone / messagerie du pilote + email support). Les heures de service types sont
> **11 h 30 – 14 h 30** et **18 h 30 – 22 h 30**, à ajuster par restaurant (notées dans
> [suivi-pilotes.md](./suivi-pilotes.md)).

## 1. Principes

1. **Sécuriser le service d'abord, diagnostiquer ensuite.** Si la prise de commande est
   impossible ou peu fiable : basculer immédiatement sur `/staff` (ou papier), puis chercher.
2. **Objectif de première réponse** : < 15 minutes pendant les heures de service, < 4 h
   ouvrées en dehors. Répondre même si on n'a pas encore la solution (« je suis sur le
   sujet, utilisez /staff en attendant »).
3. **Documenter systématiquement** : une ligne par incident dans le journal (voir § 5),
   avec l'heure, le symptôme, le contournement et l'issue. Chaque contact pilote va aussi
   dans [suivi-pilotes.md](./suivi-pilotes.md).
4. **Ne jamais demander ni écrire un mot de passe** dans un ticket/commentaire.
5. **Escalader sans attendre** tout ce qui est bloquant pour un pilote en service : Théo
   (correctif) + Camille (information), le jour même.
6. Aucune modification du produit par Manon : on documente, on contourne, on escalade.
7. Aucune promesse hors périmètre MVP (pas de paiement en ligne, pas d'app client, pas de
   SMS, pas de statistiques avancées).

## 2. Triage en 30 secondes : bloquant ou non ?

| Niveau | Définition | Exemples | Traitement |
|---|---|---|---|
| **Bloquant** | Le restaurant ne peut plus prendre ou suivre ses commandes, ou risque de perdre/dupliquer des commandes ; panne générale ; problème de sécurité. | Site inaccessible ou 500 ; commande envoyée jamais visible dans `/kitchen` ; `/staff` inutilisable ; impression impossible après vérifs ; commandes dupliquées ; `/display` figé sur tout le service ; mot de passe gérant inaccessible en plein service. | **Contournement immédiat** (`/staff` ou papier) + **escalade Théo** + **prévenir Camille** + suivi jusqu'à clôture. |
| **Majeur** | Une partie du service est dégradée mais le restaurant peut continuer. | Sonnerie absente ; ticket d'un poste qui n'imprime pas ; `/display` qui n'affiche pas un numéro ; carte non à jour. | Réponse dans la cible, correctif ou contournement documenté ; escalade Théo si non résolu sous 24 h ou récurrent. |
| **Mineur / question** | Pas d'impact sur la prise de commande. | Comment marquer un plat épuisé, ajouter une table, modifier un prix. | Réponse directe + renvoi vers la feuille récap. |

## 3. Incidents fréquents — réponses de premier niveau

### A. Un client n'arrive pas à scanner ou la page ne s'ouvre pas

**Vérifier (30 s)**
- Le client utilise-t-il l'**appareil photo** (pas une app de scan) et a-t-il une
  connexion (4G/Wi-Fi) ?
- L'URL complète sur la barre du navigateur est-elle `https://bipcarte.fr/r/<slug>/t/<token>` ?
  (Si le domain est différent à l'installation, utiliser celui de la feuille récap.)
- Le QR est-il posé sur une table **active** et non supprimée dans `/admin/tables` ?
- Le même QR fonctionne-t-il sur un autre téléphone ? (Tester 1 iPhone + 1 Android.)
- Le site répond-il ? `https://bipcarte.fr/up` → 200.

**Réponse au gérant**
> « Faites scanner le QR par l'appareil photo du téléphone. Si la page ne s'ouvre pas,
> essayez sur un autre téléphone ; en attendant, prenez la commande sur
> `https://bipcarte.fr/staff` — elle partira exactement comme les autres. »

**Escalade** : si plusieurs téléphones échouent sur le même QR → Théo (bloquant si c'est
toute la salle). Si un seul téléphone → ce n'est pas un bug produit (mode avion, cache,
app de scan), proposer `/staff`.

### B. Un client a envoyé sa commande mais elle n'apparaît pas dans `/kitchen`

**Vérifier (30 s)**
- `/kitchen` est-il bien sur le **bon restaurant** et bien rafraîchi ? Regarder le bandeau
  éventuel « Reconnexion… » ; recharger la page.
- Le client a-t-il bien vu l'écran **« Commandez, on vous appelle »** avec un numéro ?
- Le numéro de commande est-il noté ? Le chercher dans la colonne la plus récente (trier
  par heure / ticket).
- La commande a-t-elle été envoyée il y a moins de 3 s (attente normale) ?

**Réponse au gérant**
> « Vérifiez le numéro sur l'écran du client et rechargez `/kitchen`. Si elle n'est toujours
> pas là, notez la commande sur papier, prévenez le client et communiquez-moi le numéro
> et l'heure exacte : je vérifie immédiatement. »

**Escalade** : toute commande réellement **perdue** ou **dupliquée** → **Théo (bloquant)**,
prévenir Camille. Fournir : restaurant, heure, numéro(s) de ticket, table, captures d'écran
client + `/kitchen`, navigateur/téléphone.

### C. La sonnerie n'est pas audible dans `/kitchen`

- Le navigateur n'autorise le son qu'après **un premier geste** sur la page : toucher ou
  cliquer une fois l'écran, puis vérifier le volume de l'appareil.
- Vérifier que l'onglet n'est pas en sourdine (règle système / onglet muet) et que
  l'appareil n'est pas en veille silencieuse.
- En attendant : la nouvelle commande arrive quand même visuellement en tête de colonne.

**Escalade** : seulement si aucun son ne sort après ces vérifications (majeur, pas bloquant).

### D. Un ticket 80 mm ne s'imprime pas

**Vérifier (30 s)**
- Dans `/kitchen`, cliquer le lien **« Ticket Cuisine »** (ou **« Ticket Bar »**) du tour —
  il s'ouvre dans un nouvel onglet. Autoriser les fenêtres surgissantes pour le site si
  l'onglet ne s'ouvre pas.
- Dans l'onglet du ticket, cliquer **« Imprimer »** (ou Ctrl/Cmd + P).
- Dans la fenêtre d'impression : bonne imprimante sélectionnée, format **80 mm**, marges
  minimum, échelle 100 %, en-têtes/pieds de page désactivés.
- Vérifier imprimante allumée, papier, connexion (USB/Bluetooth/réseau).
- Le ticket est-il vide ? C'est normal s'il n'y a aucune ligne du poste demandé : utiliser
  l'autre lien de poste si besoin.

**Réponse au gérant**
> « Ouvrez le lien « Ticket Cuisine » du tour, puis cliquez « Imprimer ». Vérifiez que
> l'imprimante 80 mm est bien sélectionnée, au format 80 mm, marges minimum et pas
> d'en-tête/pied de page. Si l'aperçu est correct mais que rien ne sort, regardez
> l'imprimante ; sinon dites-moi le message affiché. »

**Escalade** : impression impossible sur **tous** les tours après ces vérifs → Théo
(bloquant si le restaurant travaille au ticket papier). Si l'aperçu est bon mais le papier
non → problème matériel restaurant, pas Bipcarte.

### E. Le ticket est coupé, décalé ou trop large

- Régler l'impression : format papier **80 mm** (largeur personnalisée), **marges : aucune
  ou minimum**, **échelle 100 %** (ou « ajuster à la largeur imprimable »), en-têtes et
  pieds de page **désactivés**.
- Réimprimer depuis le lien du ticket.

**Escalade** : si le rendu reste inutilisable quel que soit le réglage → Théo (majeur) avec
photo du ticket et nom du navigateur/appareil.

### F. Le mauvais poste (cuisine / bar) apparaît sur le ticket

- Le plat est rattaché au poste `cuisine` ou `bar` dans `/admin/menu`, champ **« Poste »**.
- Corriger le plat dans `/admin/menu` : la correction s'applique aux **nouvelles**
  commandes ; un tour déjà envoyé garde son poste d'origine sur les tickets déjà générés.
- Pour un tour en cours : imprimer le ticket de l'autre poste ou avertir la cuisine.

**Escalade** : inutile sauf si la correction ne s'applique pas aux nouvelles commandes
(bug → Théo).

### G. Un plat doit être marqué épuisé (ou remis en vente)

- `/admin/menu` → bouton **« Marquer épuisé »** sur le plat (ou **« Remettre en vente »**).
- Le plat disparaît de la carte client en quelques secondes et ne peut plus être commandé ;
  les commandes déjà passées ne changent pas.
- Vérifier sur la carte client (rafraîchir la page).

### H. `/display` n'affiche pas un numéro prêt (ou ne se met pas à jour)

- Vérifier que la commande est bien passée en **« Prête »** dans `/kitchen` (bouton
  « Prête » après « En préparation »).
- Recharger `/display` ; l'écran se met à jour automatiquement (WebSocket, repli polling).
- `/display` affiche les commandes `Prête` du jour ; dès qu'elles passent en
  « Servie / retirée », elles disparaissent — c'est normal.
- Vérifier l'écran allumé, en plein écran, connecté au Wi-Fi/4G.

**Escalade** : toute la salle n'apparaît pas alors que `/kitchen` est OK → Théo (majeur ;
bloquant si le restaurant ne peut plus appeler les clients).

### I. `/staff` ou `/kitchen` renvoie vers la page de connexion

- Il faut se connecter sur `/admin/login` **dans le même navigateur** ; la session est
  partagée entre `/admin`, `/kitchen` et `/staff`.
- Après 10 tentatives de connexion en 3 minutes, l'accès est bloqué temporairement (429) :
  attendre **3 minutes** avant de réessayer, ne pas faire d'essais en série.
- Vérifier l'email saisi (et la casse des lettres du mot de passe).
- Mot de passe perdu / oublié : **aucune route de changement ni de réinitialisation au
  MVP** → escalade **Théo** (vérifier l'identité du demandeur : le gérant du restaurant) ;
  Théo régénère un mot de passe provisoire, remis en main propre. Prévenir le gérant
  d'éviter les essais en série.

### J. Une commande `/staff` n'apparaît pas dans `/kitchen`

- Vérifier que le message de **confirmation avec numéro** s'est bien affiché après
  « Envoyer la commande » (si le panier était vide, le bouton est désactivé).
- Recharger `/kitchen` ; vérifier la bonne table et le bon numéro.
- Si le numéro de confirmation a été vu mais la commande est absente → **escalade Théo
  (bloquant)** avec numéro, heure, table.

### K. Un plat a été envoyé sur la mauvaise table / commande en double

- Ne pas supprimer ni modifier dans l'interface (pas de suppression au MVP).
- Prévenir la cuisine/caisse pour servir la bonne table.
- Noter le numéro de ticket et l'heure ; **escalade Théo** (non bloquant sauf si récurrent)
  pour traiter/corriger l'historique.

### L. Le restaurant n'a plus d'internet / le site semble inaccessible

- Tester `https://bipcarte.fr/up` depuis un autre appareil (4G).
- Si le site répond depuis la 4G mais pas depuis le Wi-Fi du restaurant → problème de
  connexion locale du restaurant (redémarrer la box / router sur la 4G).
- Si le site ne répond pas du tout → **escalade immédiate Théo (bloquant)** + prévenir
  Camille. En attendant : prise de commande **papier**, puis ressaisie dans `/staff` dès
  rétablissement si possible (attention aux doublons, vérifier dans `/kitchen`).

### M. La carte n'affiche pas une modification (prix, plat, photo)

- Vérifier que la modification est enregistrée dans `/admin/menu` (et que le brouillon
  d'import a bien été **publié** si l'on part d'un import).
- Rafraîchir la carte client (ou rescanner le QR).
- Un plat marqué épuisé met jusqu'à ~5 s à disparaître.

### N. Un client a oublié son numéro de commande

- Reprendre le téléphone du client ou l'aider : rescanner le QR de sa table affiche
  « Vos commandes en cours » (numéro cliquable) ; sinon retrouver le numéro dans
  `/kitchen` par table et heure. Le ticket papier et `/display` font foi.
- **Tour suivant** : un nouveau scan de la même table crée un **nouveau ticket**, pas un
  Tour 2. Pour ajouter un plat à la commande en cours : rescanner le QR → « Vos commandes
  en cours » (numéro cliquable) → page de suivi → **« ＋ Ajouter un plat »** → choisir le
  plat → **« Ajouter au tour »**. Le tour 2 s'affiche dans `/kitchen` sur le **même**
  numéro de ticket.
- Si un client a scanné la table sans passer par « Vos commandes en cours », deux tickets
  distincts existent : c'est le comportement attendu au MVP, ne pas fusionner dans
  l'interface ; servir selon les numéros affichés.

## 4. Escalade à Théo (CTO) — bug bloquant

**Escalader immédiatement (sans attendre la fin du service)** dès que :

- le site renvoie une erreur 5xx ou est inaccessible ;
- une commande est **perdue** ou **dupliquée** ;
- `/staff` ou `/kitchen` est inutilisable sur tous les appareils ;
- l'impression est impossible sur tous les tours malgré les vérifications ;
- `/display` est figé sur tout le service ;
- le compte gérant est inaccessible en plein service (impossible de se reconnecter) ;
- tout problème de sécurité ou de données ;
- un bug reproductible bloque une action-clé (impossible de publier une carte, de créer
  une table…).

**Ne pas escalader** : question d'usage, problème matériel du restaurant (imprimante
hors service, box internet), téléphone mal configuré → répondre directement et noter.

**Informations à fournir à Théo (copier-coller) :**

```
[PILOTE {{id}} — {{restaurant}}] {{BLOQUANT / MAJEUR}} — {{titre court}}
Heure de début : {{HH:MM}} ({{date}})
Symptôme : {{ce que voit l'utilisateur, message d'erreur exact}}
Reproduction : {{étapes}} — reproductible : oui/non
Appareil / navigateur : {{ex. iPad Safari, Chrome Android, PC Firefox}}
Écran/URL concerné : {{/kitchen, /staff, /display, /r/...}}
Numéros de ticket / table concernés : {{...}}
Captures : {{lien ou fichier}}
Contournement en place : {{/staff, papier, aucun}}
Impact : {{nb de commandes/client affectés, salle complètement bloquée ?}}
```

Puis :

1. **Prévenir Camille** (CEO) : « Pilote {{id}} — incident bloquant {{titre}}, début
   {{heure}}, contournement {{...}}, escaladé à Théo. » + commentaire sur le ticket.
2. Choisir le niveau : **bloquant** = le restaurant ne peut plus prendre/suivre les
   commandes ; **majeur** = dégradé mais utilisable ; **mineur** = confort.
3. Mettre à jour le pilote dans [suivi-pilotes.md](./suivi-pilotes.md) et le journal
   d'incidents (§ 5), en inscrivant « incident bloquant non résolu » — c'est un critère
   qui **empêche la conversion en client payant**.
4. Suivre jusqu'à clôture ; informer le gérant et Camille à la résolution.

## 5. Journal des incidents (modèle)

Tenir un tableau unique (ou un fichier par pilote) avec a minima :

| Heure ouverture | Pilote | Niveau | Symptôme | Contournement | Escaladé Théo (heure) | Camille prévenue | Résolu (heure) | Cause / réponse type |
|---|---|---|---|---|---|---|---|---|
| | | | | | | ☐ | | |

Les incidents récurrents sont transformés en **entrée de cette base de réponses** après
chaque clôture.
