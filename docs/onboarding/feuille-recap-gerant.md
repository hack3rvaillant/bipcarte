# Bipcarte — Votre mémo de démarrage

> **1 page à garder près de l'écran cuisine.** Adresse de service : **https://bipcarte.fr**
> (si cette adresse n'est pas la bonne, écrivez ici celle communiquée à l'installation :
> ______________________________________).

## Se connecter (gérant)

1. Ouvrir **`https://bipcarte.fr/admin/login`**.
2. Entrer votre **email** et votre **mot de passe**.
3. Votre session reste ouverte sur cet appareil : c'est le même compte pour **`/admin`**,
   **`/kitchen`** et **`/staff`**.
   - Sur chaque nouvel appareil (écran cuisine, téléphone du personnel), se connecter une
     fois avec le même compte.
   - En cas d'oubli ou de blocage : ne pas multiplier les essais (après 10 essais en 3 min
     l'accès est bloqué temporairement), contactez-nous.

## Votre espace gérant — `/admin`

- **Carte** : `https://bipcarte.fr/admin/menu` — modifier les plats, les prix, les options,
  les allergènes, le poste (cuisine / bar), **marquer un plat épuisé** ou le remettre en vente.
- **Importer une carte** : `https://bipcarte.fr/admin/menu/imports/new` — photo ou PDF
  (**JPEG, PNG ou PDF, 10 Mo max, PDF 5 pages max** ; les photos HEIC sont refusées,
  convertir en JPEG). Rien n'est publié sans votre validation.
- **Tables et QR** : `https://bipcarte.fr/admin/tables` — créer/activer les tables et
  **imprimer la planche QR A4** (imprimer à 100 %). Un QR déjà posé reste valable.
- **Mode épuisé** : sur `/admin/menu`, bouton **« Marquer épuisé »** — le plat disparaît
  de la carte client en quelques secondes ; les commandes déjà passées ne changent pas.
  Bouton **« Remettre en vente »** pour l'inverse.

## Écran cuisine — `/kitchen`

`https://bipcarte.fr/kitchen` (connexion gérant requise)

- **Toucher l'écran une fois** à l'ouverture pour autoriser la **sonnerie** de nouvelle
  commande, et monter le volume. Laisser en plein écran, veille désactivée.
- Les commandes du jour arrivent automatiquement, la plus récente en tête.
- Faire avancer chaque commande : **« En préparation »** puis **« Prête »** (le client est
  prévenu et le numéro s'affiche sur `/display`), puis **« Servie / retirée »**.
- Sur chaque tour : lien **« Ticket Cuisine »** (ou **« Ticket Bar »**) → onglet
  **« Imprimer »** → imprimante 80 mm. L'impression est manuelle : un ticket par poste ne
  contient que ses lignes. Options recommandées : papier 80 mm, marges minimum,
  en-têtes/pieds de page désactivés.

## Écran d'appel — `/display`

`https://bipcarte.fr/display` — **aucune connexion nécessaire**, sur la 2e TV / tablette,
en plein écran. Affiche en grand les **numéros prêts** (`Prête`) et les fait disparaître
quand la commande est passée en « Servie / retirée ».

## Prendre une commande en mode secours — `/staff`

`https://bipcarte.fr/staff` (connexion gérant requise) — **pour un client sans smartphone,
illectronique, ou si le QR est indisponible** :

1. Choisir la **table** en bas du récapitulatif.
2. Toucher un plat, choisir ses options, ajouter une note si besoin, régler la quantité,
   **« Ajouter au panier »**.
3. Quand la commande est complète : **« Envoyer la commande »**.
4. La commande sort comme les autres : **même numéro de ticket**, visible dans `/kitchen`,
   imprimable en 80 mm. Le client règle **au comptoir**.

Le client sans téléphone n'a pas de page de suivi : **annoncez-lui son numéro** et le
ticket papier fait foi.

## Les règles à connaître

- **Tout se règle au comptoir** : Bipcarte n'encaisse pas de paiement en ligne.
- Le client scanne le QR de sa table → commande → voit son **numéro** en grand → suit
  l'état (`Reçue`, `En préparation`, `Prête`). Pour ajouter un **tour 2** sur la même
  table, il rescane le QR → « Vos commandes en cours » (numéro cliquable) → **« ＋ Ajouter
  un plat »** → **« Ajouter au tour »** : il apparaît dans `/kitchen` au même numéro.
  (Un nouveau scan seul crée un nouveau ticket.)
- Un plat épuisé ne peut plus être commandé ; les commandes déjà passées sont intactes.
- Votre mot de passe est **provisoire** : ne le communiquez jamais. Il n'y a pas de
  changement en ligne — pour le modifier ou en cas d'oubli, passez par Théo via le canal
  de support.

## Besoin d'aide ?

- **Pendant les heures de service** : ______________________________ (canal pilote)
- **Autrement** : ______________________________ (email support)
- **Urgence bloquante** (plus aucune commande ne peut être prise ou imprimée) :
  1. Passez en **mode secours** avec `/staff` ou prenez les commandes sur papier ;
  2. Contactez-nous immédiatement au canal ci-dessus ;
  3. Notez l'heure, ce qui s'est passé et les numéros de ticket concernés.

**Commandez, on vous appelle.**
